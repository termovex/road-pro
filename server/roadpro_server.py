"""ROAD PRO private-room token broker and server-enforced microphone lease.

Run behind an HTTPS reverse proxy, as a single instance with a persistent
SQLite volume. Use a dedicated LiveKit project, not the old public sandbox.
"""
import base64
import hashlib
import hmac
import json
import os
import re
import secrets
import sqlite3
import threading
import time
import urllib.error
import urllib.request
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer


def b64(data):
    return base64.urlsafe_b64encode(data).rstrip(b"=").decode()


def jwt(key, secret, subject, grants, ttl, name=None):
    now = int(time.time())
    claims = {"iss": key, "sub": subject, "nbf": now - 5, "exp": now + ttl, "video": grants}
    if name:
        claims["name"] = name
    body = b64(b'{"alg":"HS256","typ":"JWT"}') + "." + b64(json.dumps(claims, separators=(",", ":")).encode())
    return body + "." + b64(hmac.new(secret.encode(), body.encode(), hashlib.sha256).digest())


class Broker:
    def __init__(self, url, key, secret, groups, database, update=None):
        if not url.startswith("wss://") or not key or not secret:
            raise ValueError("Secure LiveKit wss:// URL, key and secret required")
        if not groups or any(not re.fullmatch(r"roadpro-[a-z0-9-]{1,80}", k)
                             or not isinstance(v, str) or len(v) < 12
                             for k, v in groups.items()):
            raise ValueError("Configure group room names and passphrases of at least 12 characters")
        self.url, self.key, self.secret, self.groups = url, key, secret, groups
        self.lock = threading.RLock()
        self.db = sqlite3.connect(database, check_same_thread=False)
        self.db.execute("CREATE TABLE IF NOT EXISTS floor(room TEXT PRIMARY KEY, identity TEXT NOT NULL, expires REAL NOT NULL)")
        self.db.commit()
        self.sessions = {}
        self.update = update or self._update_livekit

    def _update_livekit(self, room, identity, publish):
        token = jwt(self.key, self.secret, "roadpro-broker", {"room": room, "roomAdmin": True}, 60)
        body = {"room": room, "identity": identity, "permission": {
            "canPublish": publish, "canSubscribe": True, "canPublishData": True,
            "canPublishSources": ["MICROPHONE"], "canUpdateMetadata": False}}
        req = urllib.request.Request("https://" + self.url[6:].rstrip("/") + "/twirp/livekit.RoomService/UpdateParticipant",
                                     data=json.dumps(body).encode(), headers={"Authorization": "Bearer " + token, "Content-Type": "application/json"})
        try:
            with urllib.request.urlopen(req, timeout=6) as response:
                response.read()
        except urllib.error.HTTPError as err:
            # A participant no longer in the room cannot publish; safe to release.
            try:
                code = json.loads(err.read()).get("code")
            except Exception:
                code = None
            if not publish and code == "not_found":
                return
            raise RuntimeError("LiveKit permission update failed") from None

    def connect(self, data):
        requested = str(data.get("room_name", ""))
        phrase = str(data.get("passphrase", ""))
        expected = self.groups.get(requested)
        # Same comparison and generic error for unknown rooms.
        matches = hmac.compare_digest(phrase.encode(), (expected or "invalid-passphrase").encode())
        if expected is None or not matches:
            raise PermissionError("Invalid group credentials")
        name = str(data.get("participant_name", "ROAD PRO"))[:48]
        identity = "driver-" + secrets.token_hex(16)
        room = "roadpro-secure-" + hashlib.sha256(requested.encode()).hexdigest()[:32]
        session = secrets.token_urlsafe(32)
        digest = hashlib.sha256(session.encode()).hexdigest()
        with self.lock:
            self.sessions = {k: v for k, v in self.sessions.items() if v[2] > time.time()}
            if len(self.sessions) >= 2000:
                raise RuntimeError("Session capacity reached")
            self.sessions[digest] = (room, identity, time.time() + 8 * 3600)
        token = jwt(self.key, self.secret, identity, {"roomJoin": True, "room": room,
                    "canPublish": False, "canSubscribe": True, "canPublishData": True,
                    "canPublishSources": ["microphone"]}, 900, name)
        return {"serverUrl": self.url, "participantToken": token, "participantIdentity": identity, "session": session}

    def authorize(self, session):
        digest = hashlib.sha256(session.encode()).hexdigest()
        with self.lock:
            found = self.sessions.get(digest)
        if found is None or found[2] <= time.time():
            raise PermissionError("Session expired")
        return found[:2]

    def _revoke(self, room, identity):
        # Keep the lease in the database if revocation fails. This is fail-closed:
        # another driver cannot be granted microphone access until it succeeds.
        self.update(room, identity, False)
        self.db.execute("DELETE FROM floor WHERE room=? AND identity=?", (room, identity))
        self.db.commit()

    def acquire(self, session):
        room, identity = self.authorize(session)
        with self.lock:
            row = self.db.execute("SELECT identity, expires FROM floor WHERE room=?", (room,)).fetchone()
            if row:
                if row[1] > time.time():
                    return {"granted": False}
                self._revoke(room, row[0])
            # Persist before granting: a process crash still leaves a lease to revoke.
            self.db.execute("INSERT INTO floor VALUES(?,?,?)", (room, identity, time.time() + 50))
            self.db.commit()
            try:
                self.update(room, identity, True)
            except Exception:
                try:
                    self._revoke(room, identity)
                except Exception:
                    pass
                raise
            return {"granted": True, "leaseSeconds": 50}

    def release(self, session):
        room, identity = self.authorize(session)
        with self.lock:
            row = self.db.execute("SELECT identity FROM floor WHERE room=?", (room,)).fetchone()
            if row and row[0] == identity:
                self._revoke(room, identity)
        return {"released": True}

    def expire(self):
        with self.lock:
            rows = self.db.execute("SELECT room, identity FROM floor WHERE expires<=?", (time.time(),)).fetchall()
            for room, identity in rows:
                try:
                    self._revoke(room, identity)
                except Exception:
                    # Keep lease and retry; never grant a second microphone.
                    pass


def make_handler(broker):
    class Handler(BaseHTTPRequestHandler):
        def log_message(self, *_):
            pass  # No session secrets or passphrases in request logs.

        def respond(self, status, payload):
            data = json.dumps(payload).encode()
            self.send_response(status)
            self.send_header("Content-Type", "application/json")
            self.send_header("Cache-Control", "no-store")
            self.send_header("Content-Length", str(len(data)))
            self.end_headers()
            self.wfile.write(data)

        def do_GET(self):
            if self.path == "/health":
                self.respond(200, {"ok": True})
            else:
                self.respond(404, {"error": "Not found"})

        def do_POST(self):
            try:
                size = int(self.headers.get("Content-Length", "0"))
                if not 0 <= size <= 8192:
                    self.respond(413, {"error": "Request too large"})
                    return
                body = json.loads(self.rfile.read(size) or b"{}")
                if not isinstance(body, dict):
                    raise ValueError("Invalid body")
                if self.path == "/connection-details":
                    result = broker.connect(body)
                elif self.path in ("/floor/acquire", "/floor/release"):
                    auth = self.headers.get("Authorization", "")
                    if not auth.startswith("Bearer "):
                        raise PermissionError("Missing session")
                    action = broker.acquire if self.path.endswith("acquire") else broker.release
                    result = action(auth[7:])
                else:
                    self.respond(404, {"error": "Not found"})
                    return
                self.respond(200, result)
            except PermissionError:
                self.respond(403, {"error": "Unauthorized"})
            except (ValueError, TypeError):
                self.respond(400, {"error": "Invalid request"})
            except Exception:
                self.respond(503, {"error": "Service unavailable"})

    return Handler


def main():
    broker = Broker(os.environ["LIVEKIT_URL"], os.environ["LIVEKIT_API_KEY"],
                    os.environ["LIVEKIT_API_SECRET"], json.loads(os.environ["ROADPRO_GROUPS_JSON"]),
                    os.environ.get("ROADPRO_DB", "roadpro_floor.sqlite3"))

    def cleanup():
        while True:
            time.sleep(2)
            broker.expire()

    threading.Thread(target=cleanup, daemon=True).start()
    server = ThreadingHTTPServer((os.environ.get("ROADPRO_BIND", "127.0.0.1"),
                                  int(os.environ.get("PORT", "8080"))), make_handler(broker))
    server.serve_forever()


if __name__ == "__main__":
    main()
