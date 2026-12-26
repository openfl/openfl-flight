# fmt

HashLink's `fmt` library, which `haxe.crypto.Md5` and `Sha1`, `haxe.zip.Compress` and `Uncompress`, and `hl.Format`
bind on HashLink. Stock Lime ships `fmt.hdll` beside the HashLink runtime it bundles, linked against the system's
libpng, libturbojpeg, libvorbisfile and zlib. `lime._internal.flight.HashLinkFormat` builds this copy with no system libraries
and places it beside each HashLink application whose generated code still binds `fmt`.

- `fmt.c`, `sha1.h`, `hashlink/` (`sha1.c`, `dxt.c`, `mikkt.c`): `libs/fmt` from HashLink
  c3f2a1563cf7aa9f4076b0808a7eaf40e18e8f14, the commit Lime 8.4.0-rc.1 pins as `project/lib/hashlink`, unchanged.
  MIT, `LICENSE`.
- `mikktspace.h`, `mikktspace/mikktspace.c`: `include/mikktspace` from the same HashLink commit, unchanged. Morten S.
  Mikkelsen's zlib-style licence is in the header.
- `minimp3.h`: `include/minimp3` from the same HashLink commit, unchanged. CC0, `minimp3.LICENSE`.
- `turbojpeg/`: the TurboJPEG API (`turbojpeg.c`, `transupp.c`, `jdatadst-tj.c`, `jdatasrc-tj.c`) and its BMP and
  PPM image I/O (`rdbmp.c`, `rdppm.c`, `wrbmp.c`, `wrppm.c`) from libjpeg-turbo
  8ecba3647edb6dd940463fedf38ca33a8e2a73d1, the commit `native/thirdparty` pins, unchanged. Its licence is
  `../thirdparty/jpeg/LICENSE.md`.

It links libpng, libjpeg-turbo and zlib-ng from `../thirdparty` and libogg and libvorbis from `../vorbis`. Its 22
HashLink primitives are the ones stock Lime 8.4.0-rc.1's `templates/bin/hl/Linux64/fmt.hdll` exports.
