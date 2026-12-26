# Copyright 2026 Raghavendra Rao, https://raghavt.blog
# SPDX-License-Identifier: Apache-2.0
# Demo script, not for production. Use at your own risk.
#
"""Connects an MCP client outside the container to AIDB's MCP server, which listens only inside it.
The client starts this with `docker exec -i` and speaks MCP over stdin and stdout; each message goes on over HTTP.
Usage: mcp.py <Postgres login> <password>"""
import base64
import json
import sys
import urllib.error
import urllib.request

URL = "http://127.0.0.1:8765/mcp"
headers = {
    "Content-Type": "application/json",
    "Accept": "application/json, text/event-stream",
    "Authorization": "Basic " + base64.b64encode(":".join(sys.argv[1:3]).encode()).decode(),
}


def send(line):
    """Returns the messages that the server answers with."""
    with urllib.request.urlopen(urllib.request.Request(URL, line.encode(), headers), timeout=930) as answer:
        if answer.headers.get("mcp-session-id"):
            headers["mcp-session-id"] = answer.headers["mcp-session-id"]
        text = answer.read().decode()
        if "event-stream" in (answer.headers.get("Content-Type") or ""):
            return [part[5:].strip() for part in text.splitlines() if part.startswith("data:") and part[5:].strip()]
        return [text] if text.strip() else []


for line in sys.stdin:
    if not line.strip():
        continue
    call = json.loads(line)
    try:
        answers = send(line)
    except (urllib.error.URLError, TimeoutError) as error:
        answers = []
        if "id" in call:
            answers = [json.dumps({"jsonrpc": "2.0", "id": call["id"], "error": {"code": -32000, "message": str(error)}})]
    for answer in answers:
        print(answer, flush=True)
