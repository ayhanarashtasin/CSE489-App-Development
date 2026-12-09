"""Serves web/ locally with the same /f/<slug> rewrite as Vercel.

    python tool/serve_web.py [port]     (default 8787)
"""
import functools
import http.server
import os
import re
import sys

root = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "web")


class Handler(http.server.SimpleHTTPRequestHandler):
    def do_GET(self):
        if re.match(r"^/f/[^/]+/?(\?.*)?$", self.path):
            self.path = "/index.html"
        super().do_GET()

    def end_headers(self):
        self.send_header("Cache-Control", "no-cache")
        super().end_headers()

    def log_message(self, *args):
        pass


def serve(port=8787):
    server = http.server.ThreadingHTTPServer(("127.0.0.1", port), functools.partial(Handler, directory=root))
    return server


if __name__ == "__main__":
    port = int(sys.argv[1]) if len(sys.argv) > 1 else 8787
    print(f"Serving {root} on http://127.0.0.1:{port}")
    serve(port).serve_forever()
