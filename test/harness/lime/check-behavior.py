#!/usr/bin/env python3
"""Capture or compare the public Lime behavior probe on the selected target."""

import argparse
from contextlib import contextmanager
from difflib import unified_diff
from functools import partial
from html import escape, unescape
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
import json
import os
from pathlib import Path
import re
import signal
import subprocess
from tempfile import TemporaryDirectory
from threading import Thread


class ProbeHost(SimpleHTTPRequestHandler):
    def __init__(self, *args, bundle=None, **kwargs):
        self.bundle = bundle
        super().__init__(*args, directory=bundle.parent if bundle else None, **kwargs)

    def do_GET(self):
        if self.path == "/text":
            self.response(202, "lime ✓".encode("utf-8"))
        elif self.path == "/missing":
            self.response(404, b"missing")
        elif self.bundle and self.path == "/probe":
            bundle = escape(self.bundle.name, quote=True)
            page = f'<meta charset="utf-8"><body><script type="module" src="{bundle}"></script></body>'
            self.response(200, page.encode("utf-8"), "text/html; charset=utf-8")
        elif self.bundle and self.path == "/" + self.bundle.name:
            super().do_GET()
        else:
            self.send_error(404)

    def response(self, status, content, content_type="text/plain; charset=utf-8"):
        self.send_response(status)
        self.send_header("Content-Type", content_type)
        self.send_header("Content-Length", str(len(content)))
        self.send_header("X-Fixture", "local")
        self.end_headers()
        self.wfile.write(content)

    def log_message(self, *_):
        pass


@contextmanager
def loopback(bundle=None):
    with ThreadingHTTPServer(("127.0.0.1", 0), partial(ProbeHost, bundle=bundle)) as server:
        thread = Thread(target=server.serve_forever, daemon=True)
        thread.start()
        try:
            yield f"http://127.0.0.1:{server.server_port}"
        finally:
            server.shutdown()
            thread.join()


def run_probe(target, command):
    if target == "chromium":
        executable, bundle = command
        bundle = Path(bundle).resolve()
        with TemporaryDirectory(prefix="lime-chromium-") as profile, loopback(bundle) as url:
            chrome = [
                executable, "--headless", "--no-first-run", "--disable-background-networking",
                "--virtual-time-budget=6000", "--dump-dom", f"--user-data-dir={profile}",
                url + "/probe",
            ]
            output = run(chrome)
        match = re.search(r'<pre id="lime-behavior">(.*?)</pre>', output, re.DOTALL)
        if match:
            return json.loads(unescape(match.group(1)))
    elif target == "eval":
        output = run(command)
    else:
        with loopback() as url:
            output = run([*command, url])

    for line in output.splitlines():
        if line.startswith("{"):
            return json.loads(line)
    raise SystemExit(f"No behavior result from {target}\n{output}")


def run(command, timeout=40):
    with subprocess.Popen(command, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, start_new_session=True) as probe:
        try:
            stdout, stderr = probe.communicate(timeout=timeout)
        except subprocess.TimeoutExpired:
            try:
                os.killpg(probe.pid, signal.SIGKILL)
            except ProcessLookupError:
                pass
            stdout, stderr = probe.communicate()
            raise SystemExit(f"Probe timed out after {timeout} seconds.\n{stdout}{stderr}") from None
        if probe.returncode:
            raise SystemExit(stdout + stderr)
        return stdout


def formatted(value):
    return json.dumps(value, ensure_ascii=False, indent=2, sort_keys=True) + "\n"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mode", choices=["capture", "compare"])
    parser.add_argument("target", choices=["eval", "hl", "cpp", "chromium"])
    parser.add_argument("command", nargs=argparse.REMAINDER)
    args = parser.parse_args()
    command = args.command[1:] if args.command[:1] == ["--"] else args.command
    if not command or (args.target == "chromium" and len(command) != 2):
        parser.error("Supply a probe command, or the Chromium executable and browser bundle.")
    result = run_probe(args.target, command)
    reference = args.mode == "capture"
    if result.get("reference") is not reference:
        raise SystemExit(f"{args.mode} received the wrong probe build. Only a guarded Lime build may capture.")
    if result.get("target") != args.target:
        raise SystemExit(f"Expected {args.target} observations, got {result.get('target')}.")
    snapshot = formatted(result["observations"])
    fixture = Path(__file__).resolve().parents[2] / "fixtures" / "lime-behavior" / f"{args.target}.json"
    if reference:
        fixture.parent.mkdir(parents=True, exist_ok=True)
        fixture.write_text(snapshot, encoding="utf-8")
    else:
        if not fixture.is_file():
            raise SystemExit(f"Missing reference fixture {fixture}")
        expected = fixture.read_text(encoding="utf-8")
        if expected != snapshot:
            diff = unified_diff(expected.splitlines(True), snapshot.splitlines(True), fromfile=str(fixture), tofile="candidate")
            raise SystemExit("".join(diff))
    print(f"PASS Lime behavior {args.mode} {args.target}")


if __name__ == "__main__":
    main()
