#!/usr/bin/env python3
"""Lightweight stdlib helper for the Quickshell Toolbox sidebar."""

import base64
import hashlib
import json
import secrets
import string
import sys
import urllib.parse
import uuid


def make_password(length: int, flags: str) -> str:
    length = max(4, min(128, length))
    groups = []
    if "u" in flags:
        groups.append(string.ascii_uppercase)
    if "l" in flags:
        groups.append(string.ascii_lowercase)
    if "d" in flags:
        groups.append(string.digits)
    if "s" in flags:
        groups.append("!@#$%^&*()-_=+[]{};:,.?")
    if not groups:
        groups = [string.ascii_lowercase, string.digits]

    alphabet = "".join(groups)
    chars = [secrets.choice(g) for g in groups[:length]]
    chars += [secrets.choice(alphabet) for _ in range(max(0, length - len(chars)))]
    secrets.SystemRandom().shuffle(chars)
    return "".join(chars)


def main() -> None:
    if len(sys.argv) < 2:
        print(json.dumps({"error": "missing command"}))
        return

    cmd = sys.argv[1]

    if cmd == "uuid":
        print(json.dumps({"value": str(uuid.uuid4())}))
        return

    if cmd == "password":
        length = int(sys.argv[2]) if len(sys.argv) > 2 else 20
        flags = sys.argv[3] if len(sys.argv) > 3 else "ulds"
        print(json.dumps({"value": make_password(length, flags)}))
        return

    if cmd == "hex":
        nbytes = max(4, min(128, int(sys.argv[2]) if len(sys.argv) > 2 else 32))
        print(json.dumps({"value": secrets.token_hex(nbytes)}))
        return

    if cmd == "gen_all":
        length = int(sys.argv[2]) if len(sys.argv) > 2 else 20
        flags = sys.argv[3] if len(sys.argv) > 3 else "ulds"
        nbytes = max(4, min(128, int(sys.argv[4]) if len(sys.argv) > 4 else 32))
        print(json.dumps({
            "uuid": str(uuid.uuid4()),
            "password": make_password(length, flags),
            "hex": secrets.token_hex(nbytes),
        }))
        return

    text = sys.stdin.read()

    if cmd == "b64enc":
        encoded = base64.b64encode(text.encode("utf-8")).decode("ascii")
        print(json.dumps({"value": encoded, "error": ""}))
        return

    if cmd == "b64dec":
        try:
            compact = "".join(text.split())
            pad = (-len(compact)) % 4
            raw = base64.b64decode(compact + ("=" * pad), validate=False)
            print(json.dumps({"value": raw.decode("utf-8", errors="replace"), "error": ""}))
        except Exception as exc:
            print(json.dumps({"value": "", "error": f"Invalid Base64: {exc}"}))
        return

    if cmd == "urlenc":
        print(json.dumps({"value": urllib.parse.quote(text, safe=""), "error": ""}))
        return

    if cmd == "urldec":
        print(json.dumps({"value": urllib.parse.unquote(text), "error": ""}))
        return

    if cmd == "hash":
        raw = text.encode("utf-8")
        print(json.dumps({
            "sha256": hashlib.sha256(raw).hexdigest(),
            "sha1": hashlib.sha1(raw).hexdigest(),
            "md5": hashlib.md5(raw).hexdigest(),
        }))
        return

    print(json.dumps({"error": f"unknown command: {cmd}"}))


if __name__ == "__main__":
    main()
