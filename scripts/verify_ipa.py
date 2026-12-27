#!/usr/bin/env python3
"""Verify the unsigned IPA has the standard iOS application package structure."""
import plistlib
import sys
import zipfile
from pathlib import PurePosixPath

def verify(path):
    with zipfile.ZipFile(path) as archive:
        names = set(archive.namelist())
        prefix = "Payload/Runner.app/"
        plist_path = prefix + "Info.plist"
        if plist_path not in names:
            raise ValueError("IPA is missing Payload/Runner.app/Info.plist")
        info = plistlib.loads(archive.read(plist_path))
        executable = info.get("CFBundleExecutable", "")
        if not executable or PurePosixPath(executable).name != executable:
            raise ValueError("IPA has no valid application executable")
        if prefix + executable not in names or archive.getinfo(prefix + executable).file_size == 0:
            raise ValueError("IPA application executable is absent or empty")
        if archive.testzip() is not None:
            raise ValueError("IPA ZIP integrity check failed")
        print("Unsigned IPA structure verified:", info.get("CFBundleIdentifier"), info.get("CFBundleShortVersionString"))
        print("Local signing is required before installing on an iPhone.")

if __name__ == "__main__":
    if len(sys.argv) != 2:
        raise SystemExit("Usage: verify_ipa.py PATH.ipa")
    verify(sys.argv[1])
