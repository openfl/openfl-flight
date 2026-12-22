import functools
import http.server
import subprocess
import sys
import threading

directory, runner = sys.argv[1:]
handler = functools.partial(http.server.SimpleHTTPRequestHandler, directory=directory)
with http.server.ThreadingHTTPServer(("127.0.0.1", 0), handler) as server:
    thread = threading.Thread(target=server.serve_forever, daemon=True)
    thread.start()
    url = f"http://127.0.0.1:{server.server_port}/"
    try:
        result = subprocess.run(["node", runner, url, "120"], check=False)
    finally:
        server.shutdown()
        thread.join()
raise SystemExit(result.returncode)
