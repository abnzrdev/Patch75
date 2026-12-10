"""Smoke-test the Linux Docker bridge started by scripts/start-desktop-judge.sh."""

import json
from urllib.error import HTTPError
from urllib.request import Request, urlopen

BASE = "http://127.0.0.1:5376"


def run(label, source, mode="scratch"):
    payload = {
        "problemSlug": "two-sum",
        "language": "python",
        "sourceCode": source,
        "mode": mode,
    }
    request = Request(
        BASE + "/judge",
        json.dumps(payload).encode(),
        {"Content-Type": "application/json"},
    )
    try:
        response = urlopen(request, timeout=15)
    except HTTPError as error:
        response = error
    with response:
        result = json.load(response)
        print(label, response.status, result.get("status", result.get("error")))
        return response.status, result


with urlopen(BASE + "/health", timeout=2) as health:
    assert json.load(health)["capabilities"] == ["scratch"]

status, valid = run("valid code", "print(sum([1, 2, 3]))")
assert status == 200 and valid["status"] == "passed" and valid["stdout"] == "6\n"
_, isolated = run(
    "isolation",
    'import os, socket; print(os.getuid(), bool(os.statvfs("/").f_flag & os.ST_RDONLY), '
    '[name for _, name in socket.if_nameindex()])',
)
assert isolated["stdout"].strip() == "65534 True ['lo']"
for source, message in [("def invalid(", "SyntaxError"), ("1 / 0", "ZeroDivisionError")]:
    _, error = run(message, source)
    assert error["status"] == "error" and message in error["stderr"]

assert run("empty source", "   ")[0] == 400
assert run("unsupported submit", "print(7)", "submit")[0] == 400
status, timeout = run("timeout", "while True: pass")
assert (status, timeout["status"], timeout["executionTimeMs"]) == (200, "timeout", 3000)
_, recovery = run("recovery", 'print("ready")')
assert recovery["status"] == "passed" and recovery["stdout"] == "ready\n"
