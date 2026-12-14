#!/usr/bin/env python3
"""A fake staging or prod on this computer, to try the environment tests without AWS.

It serves the real frontend/ files (index.html, app.js, style.css, ...) but writes config.js
the way OpenTofu does for the chosen environment, plus a /version endpoint. With --break it
violates ONE requirement on purpose, so you can see that the matching test fails:

  wrong-console  config.js points at the other environment's web console   (TZ-U02)
  no-banner      the page has no banner element                            (TZ-U03, staging)
  staging-hint   prod announces itself as staging                          (TZ-U04, prod)
  leak           error pages show a stack trace                            (TZ-U05, prod)
  open-ssh       something listens on the SSH port                         (TZ-U01, prod)

Usage (two terminals):
  python scripts/fake-environment.py --environment prod [--break leak]
  $env:TARGET_ENVIRONMENT="prod"; $env:FRONTEND_URL="http://127.0.0.1:8080"
  $env:VERSION_URL="http://127.0.0.1:8080/version"; $env:CONSOLE_URL="http://127.0.0.1:7681"
  $env:SSH_PORT="2222"; .\\gradlew.bat environmentTest
"""
import argparse
import http.server
import pathlib
import socket
import threading

FRONTEND = pathlib.Path(__file__).resolve().parent.parent / "frontend"
BREAKS = ["wrong-console", "no-banner", "staging-hint", "leak", "open-ssh"]

parser = argparse.ArgumentParser()
parser.add_argument("--environment", choices=["staging", "prod"], required=True)
parser.add_argument("--break", dest="broken", choices=BREAKS)
parser.add_argument("--port", type=int, default=8080)
parser.add_argument("--ssh-port", type=int, default=2222)
args = parser.parse_args()

BASE = f"http://127.0.0.1:{args.port}"
console = "http://127.0.0.1:7681"
if args.broken == "wrong-console":
    console = "http://127.0.0.1:9999"
name = "staging" if args.broken == "staging-hint" else args.environment
CONFIG = (f'window.TICTACTEST_CONFIG = {{\n  environment: "{name}",\n'
          f'  consoleUrl: "{console}",\n  versionUrl: "{BASE}/version"\n}};\n')


class Handler(http.server.SimpleHTTPRequestHandler):
    def __init__(self, *a, **kw):
        super().__init__(*a, directory=str(FRONTEND), **kw)

    def _send(self, body, content_type="text/plain", status=200):
        data = body.encode()
        self.send_response(status)
        self.send_header("Content-Type", content_type)
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def do_GET(self):
        path = self.path.split("?")[0]
        if path == "/config.js":
            self._send(CONFIG, "application/javascript")
        elif path == "/version":
            self._send("0.0.0-fake\n")
        elif path in ("/", "/index.html"):
            html = (FRONTEND / "index.html").read_text(encoding="utf-8")
            if args.broken == "no-banner":
                html = html.replace('id="environment-banner"', 'id="removed"')
            self._send(html, "text/html")
        else:
            file = FRONTEND / path.lstrip("/")
            if file.is_file():
                super().do_GET()
            elif args.broken == "leak":
                self._send("java.lang.NullPointerException\n\tat ch.bbw.m450.Game.play(Game.java:42)\n", status=500)
            else:
                self._send("404 Not Found\n", status=404)

    def log_message(self, fmt, *a):
        print("fake", self.command, self.path)


if args.broken == "open-ssh":
    listener = socket.create_server(("127.0.0.1", args.ssh_port))
    threading.Thread(target=lambda: [listener.accept() for _ in iter(int, 1)], daemon=True).start()
    print(f"something listens on the SSH port {args.ssh_port} (on purpose)")

print(f"fake {args.environment} on {BASE}" + (f", broken: {args.broken}" if args.broken else ""))
http.server.ThreadingHTTPServer(("127.0.0.1", args.port), Handler).serve_forever()
