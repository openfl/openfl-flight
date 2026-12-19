import os
from pathlib import Path
import subprocess
import sys
import time

p=Path(sys.argv[1])
for name in ("FLIGHTHOST_NATIVE_CACHE", "HXCPP_COMPILE_CACHE"):
    assert not any(Path(os.environ[name]).iterdir()), f"{name} already populated"
print("Target\tElapsed seconds\tExit")
for target in ("cpp", "hl"):
    out=p/"cold"/target
    assert not out.exists()
    args=["node","host/scripts/build-flight-app.mjs",target,os.environ["FLIGHT_DESKTOP_PACKAGE"],
          "test/harness/probes","NativeURLLoaderLoopback",str(out)]
    with (p/f"logs/cold-{target}-build.log").open("w") as log:
        start=time.perf_counter()
        code=subprocess.run(args,stdout=log,stderr=subprocess.STDOUT).returncode
        elapsed=time.perf_counter()-start
    print(f"{target}\t{elapsed:.3f}\t{code}",flush=True)
    if code:
        raise SystemExit(code)
    binary=out/("NativeURLLoaderLoopback" if target=="cpp" else "flighthost_curl.hdll")
    assert binary.is_file(), binary
    env=dict(os.environ, LD_LIBRARY_PATH=str(out)+":"+os.environ.get("LD_LIBRARY_PATH",""))
    for tool,command in (("ldd",["ldd"]),("dynamic",["readelf","-d"])):
        output=subprocess.check_output(command+[str(binary)], env=env, text=True)
        (p/f"logs/cold-{target}-{tool}.log").write_text(output)
        if "libcurl.so" in output or "not found" in output:
            raise SystemExit(f"{binary} has an unexpected dynamic dependency")
