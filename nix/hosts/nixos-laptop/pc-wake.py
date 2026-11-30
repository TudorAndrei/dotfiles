#!/usr/bin/env python3
"""Show the offline PC cards for Homepage and wake the PC with a magic packet."""

import socket
import sys
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

PORT = int(sys.argv[1])
MAC = bytes.fromhex(sys.argv[2].replace(":", "").replace("-", ""))
TARGETS = sys.argv[3:]

HEAD = """<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta http-equiv="refresh" content="30">
<title>PC</title>
<style>
  body { margin: 0; padding: 8px; background: transparent; color: #9ca3af;
         font: 15px system-ui, sans-serif; }
  .row { display: flex; align-items: center; gap: 12px; padding: 10px 12px;
         border-radius: 6px; background: rgba(255, 255, 255, 0.06); }
  .dot { width: 12px; height: 12px; border-radius: 50%; background: #6b7280; flex: none; }
  .name { flex: 1; }
  button { min-width: 84px; padding: 8px 12px; border: 0; border-radius: 6px;
           background: #374151; color: #e5e7eb; font: inherit; cursor: pointer; }
  button:hover { background: #4b5563; }
  button:disabled { opacity: 0.5; cursor: wait; }
</style>
</head>
<body>
"""

OFFLINE_PAGE = (HEAD + """<div class="row">
  <span class="dot"></span>
  <span class="name">The PC is offline.</span>
</div>
</body>
</html>
""").encode()

PAGE = (HEAD + """<div class="row">
  <span class="dot"></span>
  <span class="name" id="text">The PC is offline.</span>
  <button id="wake">Wake</button>
</div>
<script>
const button = document.getElementById("wake");
const text = document.getElementById("text");
button.onclick = async () => {
  button.disabled = true;
  try {
    const response = await fetch("/wake", { method: "POST", headers: { "X-Switch": "1" } });
    if (!response.ok) throw new Error(await response.text());
    text.textContent = "Magic packet sent. The PC starts in a few seconds.";
    setTimeout(() => location.reload(), 15000);
  } catch (problem) {
    text.textContent = String(problem.message || problem).trim();
    button.disabled = false;
  }
};
</script>
</body>
</html>
""").encode()


def wake():
    packet = b"\xff" * 6 + MAC * 16
    with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as sock:
        sock.setsockopt(socket.SOL_SOCKET, socket.SO_BROADCAST, 1)
        for target in TARGETS:
            for port in (7, 9):
                sock.sendto(packet, (target, port))


class Handler(BaseHTTPRequestHandler):
    def reply(self, code, body, content_type):
        self.send_response(code)
        self.send_header("Content-Type", content_type)
        self.send_header("Cache-Control", "no-store")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        page = PAGE if self.path == "/pc" else OFFLINE_PAGE
        self.reply(200, page, "text/html; charset=utf-8")

    def do_POST(self):
        if self.path != "/wake":
            self.send_error(404)
            return
        if self.headers.get("X-Switch") != "1":
            self.send_error(403, "The X-Switch header is necessary")
            return
        try:
            wake()
        except OSError as problem:
            self.reply(500, str(problem).encode(), "text/plain; charset=utf-8")
            return
        self.reply(204, b"", "text/plain")

    def log_message(self, *args):
        pass


if __name__ == "__main__":
    ThreadingHTTPServer(("127.0.0.1", PORT), Handler).serve_forever()
