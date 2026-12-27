# hashlink

The HashLink runtime that HashLink applications run on, built from source by `lime/tools/flight/hashlink-runtime.mjs`
into lime-flight's native cache and copied beside each application, as stock Lime 8.4 builds HashLink from its `hashlink`
submodule (`project/BuildHashlink.xml`) and ships it beside the application: `hl` (run as the application, which
loads the `hlboot.dat` beside it), `libhl.so`, and the `ssl`, `uv`, `ui` and `mysql` libraries. `lime rebuild hl` builds
it again; Lime's config value `HL_PATH` names a HashLink build to use
instead, as in stock Lime. Flight's HashLink adapter and every HashLink library lime-flight's tools build compile against the
headers in `src/`.

- `src/`: HashLink c3f2a1563cf7aa9f4076b0808a7eaf40e18e8f14 (the commit Lime 8.4.0-rc.1 and Lime develop dad134fb
  pin as `project/lib/hashlink`), unchanged: the files of `src/` that Lime's `hl` and `libhl` targets build or
  include on Linux (not `jit.c` and `std/sys.c`, which Lime replaces, nor the Android, iOS and HLC files). MIT,
  `LICENSE`.
- `custom/jit.c`, `custom/std/sys.c`: Lime 8.4.0-rc.1's `project/lib/custom/hashlink/src`, unchanged (identical at
  dad134fb). MIT.
- `pcre/`: HashLink's `include/pcre` (PCRE2) at the same commit, unchanged: the files Lime builds into `libhl`, the
  two JIT files `pcre2_jit_compile.c` includes (stubs, as HashLink's `config.h` leaves `SUPPORT_JIT` undefined), and
  the headers. BSD 3-clause with the PCRE2 exception, `pcre/LICENCE`.
- `libs/ssl` (`ssl.c` and the two headers it includes), `libs/uv/uv.c`, `libs/ui/ui_stub.c`, `libs/mysql`: HashLink's
  `libs` at the same commit, unchanged. `ssl` links Mbed TLS from `../thirdparty/mbedtls` with Lime's configuration
  (`mbedtls-files.xml`, `custom/mbedtls`), as Lime's `ssl` target does.
- `libuv/`: libuv 1.52.0 (the version HashLink's `include/libuv` holds, whose copy has only the Windows sources; Lime
  links the system's libuv on Linux), from https://github.com/libuv/libuv/archive/refs/tags/v1.52.0.tar.gz (SHA-256
  eee139c05f7c868f5ae7a54b1e155fd5b6ed13a22329958d2ba711faad016353), unchanged: `include/` without the other
  platforms' headers, the common sources of `src/` and the sources libuv's CMake build lists for Linux and for macOS
  (`APPLE`) in `src/unix/`. MIT with the parts in `LICENSE-extra`.

lime-flight leaves HashLink's `fmt` out of the runtime; `lime._internal.flight.HashLinkFormat` builds it (`../fmt`) beside an
application that binds it.
