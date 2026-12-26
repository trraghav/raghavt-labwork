# Copyright 2026 Raghavendra Rao, https://raghavt.blog
# SPDX-License-Identifier: Apache-2.0
# Demo script, not for production. Use at your own risk.
#
"""The travel desk of the invented bank: a small MCP server (streamable HTTP) with one tool.
Only the Python standard library, so there is nothing to install."""
import json
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

# Customers tell the bank before a trip. Nobody in the story has a notice.
NOTICES = {"customer 3003": "AE, 2026-12-01 to 2027-01-31"}

TOOL = {
    "name": "travel_notice",
    "description": "Ask the travel desk whether the customer announced a trip.",
    "inputSchema": {
        "type": "object",
        "properties": {"customer_name": {"type": "string", "description": "Name of the customer."}},
        "required": ["customer_name"],
    },
}


def answer(method, params):
    if method == "initialize":
        return {"protocolVersion": params.get("protocolVersion", "2025-06-18"), "capabilities": {"tools": {}},
                "serverInfo": {"name": "travel-desk", "version": "1.0.0"}}
    if method == "ping":
        return {}
    if method == "tools/list":
        return {"tools": [TOOL]}
    if method == "tools/call" and params.get("name") == TOOL["name"]:
        customer = str(params["arguments"]["customer_name"])
        notice = NOTICES.get(customer.strip().lower())
        text = f"The travel desk has no travel notice from {customer}."
        if notice:
            text = f"The travel desk has a travel notice from {customer}: {notice}."
        return {"content": [{"type": "text", "text": text}], "isError": False}
    raise ValueError(f"not supported: {method}")


class Handler(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def reply(self, status, body=None):
        data = b"" if body is None else json.dumps(body).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def do_GET(self):
        self.reply(200 if self.path == "/health" else 405)

    def do_POST(self):
        try:
            call = json.loads(self.rfile.read(int(self.headers.get("Content-Length", 0))))
            if "id" not in call:  # a notification gets no answer
                return self.reply(202)
        except (ValueError, TypeError):
            return self.reply(400)
        try:
            self.reply(200, {"jsonrpc": "2.0", "id": call["id"], "result": answer(call["method"], call.get("params") or {})})
        except (ValueError, KeyError, TypeError) as error:
            self.reply(200, {"jsonrpc": "2.0", "id": call["id"], "error": {"code": -32602, "message": str(error)}})

    def log_message(self, text, *args):
        if self.path != "/health":
            print(text % args, flush=True)


ThreadingHTTPServer(("0.0.0.0", 8000), Handler).serve_forever()
