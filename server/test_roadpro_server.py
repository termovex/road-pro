import base64
import json
import tempfile
import time
import unittest
from pathlib import Path
from roadpro_server import Broker


class BrokerTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.changes = []
        self.b = Broker("wss://example.invalid", "key", "secret", {"roadpro-123": "very-long-secret"},
                        str(Path(self.tmp.name) / "lease.db"), lambda *args: self.changes.append(args))

    def tearDown(self):
        self.b.db.close()
        self.tmp.cleanup()

    def connect(self):
        return self.b.connect({"room_name": "roadpro-123", "passphrase": "very-long-secret"})

    def test_denied_and_join_grants(self):
        with self.assertRaises(PermissionError):
            self.b.connect({"room_name": "roadpro-123", "passphrase": "wrong"})
        token = self.connect()["participantToken"]
        claims = json.loads(base64.urlsafe_b64decode(token.split(".")[1] + "=="))
        self.assertFalse(claims["video"]["canPublish"])
        self.assertTrue(claims["video"]["canPublishData"])

    def test_exclusive_floor_and_expiration(self):
        one, two = self.connect()["session"], self.connect()["session"]
        self.assertTrue(self.b.acquire(one)["granted"])
        self.assertFalse(self.b.acquire(two)["granted"])
        self.b.release(two)
        self.assertFalse(self.b.acquire(two)["granted"])
        self.b.release(one)
        self.assertTrue(self.b.acquire(two)["granted"])
        self.b.db.execute("UPDATE floor SET expires=?", (time.time() - 1,))
        self.b.db.commit()
        self.b.expire()
        self.assertTrue(self.b.acquire(one)["granted"])
        self.assertEqual([c[2] for c in self.changes], [True, False, True, False, True])

    def test_revoke_failure_does_not_grant_second(self):
        one, two = self.connect()["session"], self.connect()["session"]
        self.b.acquire(one)
        self.b.update = lambda *_: (_ for _ in ()).throw(RuntimeError("offline"))
        with self.assertRaises(RuntimeError):
            self.b.release(one)
        self.assertFalse(self.b.acquire(two)["granted"])


if __name__ == "__main__":
    unittest.main()
