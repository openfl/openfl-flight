from pathlib import Path
import os
import shutil
import signal
import time

root = Path(__file__).resolve().parent
marker = root / "logs/flixel-native-complete"
while not marker.exists():
    available = shutil.disk_usage(root).free
    if available < 1400 * 1024 * 1024:
        for proc in Path("/proc").iterdir():
            if not proc.name.isdigit():
                continue
            try:
                args = (proc / "cmdline").read_bytes().split(b"\0")
            except (FileNotFoundError, ProcessLookupError, PermissionError):
                continue
            if len(args) < 3 or args[0] != b"node":
                continue
            if not args[1].endswith(b"/verify-f20c2c7d/product/scripts/check-haxeflixel.mjs"):
                continue
            if not any(b"/flixel-runs/linux-" in arg and b"-cpp" in arg for arg in args):
                continue
            pid = int(proc.name)

            def terminate_tree(node):
                try:
                    children = Path(f"/proc/{node}/task/{node}/children").read_text().split()
                    for child in children:
                        terminate_tree(int(child))
                    os.kill(node, signal.SIGTERM)
                except (FileNotFoundError, ProcessLookupError):
                    pass

            print(f"Stopped an active hxcpp Flixel runner at {available // (1024*1024)} MiB free", flush=True)
            terminate_tree(pid)
        break
    time.sleep(15)
