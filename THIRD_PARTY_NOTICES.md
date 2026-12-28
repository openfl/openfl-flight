# Third-party notices

## Haxe File Formats

The AMF codecs carried from OpenFL 9.5.2 include code from format. lime-flight's
tools carry the format 3.8.0 modules they use (PNG reading and writing, SWF and WAV
reading, and the bit and deflate tools) in `lime/tools/support/format`.

```text
format - Haxe File Formats

Copyright (c) 2008, The Haxe Project Contributors
All rights reserved.
Redistribution and use in source and binary forms, with or without
modification, are permitted provided that the following conditions are met:

  - Redistributions of source code must retain the above copyright
    notice, this list of conditions and the following disclaimer.
  - Redistributions in binary form must reproduce the above copyright
    notice, this list of conditions and the following disclaimer in the
    documentation and/or other materials provided with the distribution.

THIS SOFTWARE IS PROVIDED BY THE HAXE PROJECT CONTRIBUTORS "AS IS" AND ANY
EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE IMPLIED
WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE
DISCLAIMED. IN NO EVENT SHALL THE HAXE PROJECT CONTRIBUTORS BE LIABLE FOR
ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL
DAMAGES (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR
SERVICES; LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER
CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT
LIABILITY, OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY
OUT OF THE USE OF THIS SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH
DAMAGE.

```

## HXP

lime-flight's tools carry the HXP 1.3.1 modules they use in
`lime/tools/support/hxp`.

```text
MIT License

Copyright (c) 2011-2025 Joshua Granick and other HXP contributors

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

## SVG (openfl/svg)

lime-flight's tools carry the `svg` haxelib 1.2.0 (https://github.com/openfl/svg, `format/svg`, `format/gfx` and
`format/SVG.hx`, unchanged) in `lime/tools/vendor/svg`, as Lime's release builds its `svg.n` from it: the helper that
draws SVG icons (`lime/tools/flight/image-tool`) renders them through it. MIT, Copyright (c) 2013-2026 Joshua
Granick and other SVG contributors; the license is in `lime/tools/vendor/svg/LICENSE.md`.

## CrossByte

lime-flight's tools carry the CrossByte 1.0.1 modules that serve `lime test html5`
(its HTTP server and what that server uses) in `lime/tools/vendor/crossbyte`, as
Lime 8.4's release builds CrossByte into its tools. One change: its pure Haxe
Brotli codec (`crossbyte/_internal/brotli`) is replaced by a stub that reports no
codec, as the development server does not use it. CrossByte is licensed under
the Apache License, Version 2.0; the full text is in
[lime/tools/vendor/crossbyte/LICENSE](lime/tools/vendor/crossbyte/LICENSE).

```text
Copyright 2024 Dimensionscape LLC

Licensed under the Apache License, Version 2.0 (the "License");
you may not use this file except in compliance with the License.
You may obtain a copy of the License at

    http://www.apache.org/licenses/LICENSE-2.0

Unless required by applicable law or agreed to in writing, software
distributed under the License is distributed on an "AS IS" BASIS,
WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
See the License for the specific language governing permissions and
limitations under the License.
```

## emitter

CrossByte's dependency emitter 2.0.0, in `lime/tools/vendor/emitter`.

```text
MIT License

Copyright (c) 2024 Dimensionscape LLC, Christopher Speciale and contributors

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

## Lime

The asset manifest support, typed events, byte buffers, typed
arrays, window and render-context attribute declarations, image pixel operations
and BMP encoding, WebGL declarations and forwarding methods, OpenGL extension
value types and browser interfaces, Cairo value types and disabled-backend
behavior on HTML5, and the packed color and math types listed in
[Flight Gaps](agents/flight-gaps.md) come from Lime
8.3.2 (commit `d78d5be`). The HTTP request type selector, header class, method
enum, controller axis and button values, joystick hat position, browser
haptic timing, standard browser controller mapping, Howler and Web Audio
declarations, and the media context selection, HTML5 and Flash audio wrappers,
and OpenAL lifecycle, source, listener, filter and effect declarations also come from that release.
Lime locale parsing, locale equality, endianness detection, logging and the
ThreadPool, WorkOutput and HTML5Thread sources follow the same release.
The asset bundle, cache, asset type and compression algorithm declarations
are based on that release.
The asset library, packed library, registry, preloader and URI parser are
adapted from the same release.
The Lime glyph value type and glyph method declarations follow that release.
The OAuth token and client declarations, the CFFI extension build macro,
the HarfBuzz declarations, `DataView`, and the cURL value types also come from
Lime 8.3.2. The browser stack blur follows Lime's `StackBlur.hx`, which
its notice attributes to Mario Klingemann and the EaselJS project under MIT.

The vendored unit, tools, and smoke tests come from Lime 8.4.0-rc.1.
The command-line tools in `lime/tools` and the `lime.tools` package come from Lime 8.4.0-rc.1 (commit
`982bb21`, MIT); `CommandLineTools` routes two targets to lime-flight's own `FlightPlatform`.
`lime.system.Geolocation` and its option, position, accuracy and error types, with
the native and HTML5 backends, come from Lime 8.4.0-rc.1 unchanged; the location
calls in lime-flight's `NativeCFFI` follow its `GeolocationStub.cpp` and the
event queue of its `Geolocation.cpp`.
Lime's default icon, `lime/templates/default/icon.svg`, comes from Lime 8.4.0 unchanged, and
`lime/tools/flight/default-icon` holds the PNGs Lime 8.4.0's own `svg.n` draws of it at each size Lime's
tools write (16 to 1024), so lime-flight's tools write the same default icons without drawing the SVG.
The pure Haxe image code lime-flight's tools make icons with (`lime/tools/ToolImage.hx`) follows Lime 8.4.0's
`ImageDataUtil.resize` and `Image` methods.
The 8.4 compatibility captures use the source and native libraries in the
pinned release package.
[Vendored Lime tests and MIT license](test/harness/lime/vendor/lime-8.4.0)

The browser compression levels use the pinned release's
[pako 1.0.2](lime/src/lime/_internal/format/pako.min.js) under MIT.
Its SHA-256 is `7c86ec919f12342cd0ede0e0d198312b03d753457c7cd80e9dabe3e21e48ae8d`.
The portable LZMA decoder is Lime's Haxe port of Igor Pavlov's
public-domain reference decoder.

```text
Copyright (c) 2013-2025 Joshua Granick and other Lime contributors

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

## Howler.js

The optional browser provider uses Howler.js 2.2.4, including its spatial
plugin. The [bundled provider](lime/src/lime/media/howlerjs/howler.min.js)
includes the MIT license and copyright notice for James Simpson and GoldFire
Studios.

## OpenFL test projects

The OpenFL suite harness includes the unchanged `tests/` trees of OpenFL
9.5.2 (`b9df4e8d`) and the OpenFL 9.6 development snapshot (`ca023f9`).
Each tree retains its upstream MIT license and notice.
[OpenFL 9.5.3](test/harness/openfl-suite/vendor/openfl-9.5.3/LICENSE.md) ·
[OpenFL 9.6 development snapshot](test/harness/openfl-suite/vendor/openfl-9.6.0-dev-ca023f9/LICENSE.md)

## utest

The vendored release 1.13.2 provides the Lime unit test runner. The published
package declares the MIT license and lists Franco Ponticelli, Roman Mikhailov,
and RealyUniqueName as contributors. Its archive supplies the license metadata
in `haxelib.json`.
[Vendored utest package](test/harness/lime/vendor/utest-1.13.2)

## Lime 8.4 test dependencies

The pinned offline dependencies for the Lime 8.4.0-rc.1 test toolchain are
native-desktop 1.2.2 and Emitter 2.0.0 (MIT), and native-ipc 1.0.0,
StageWebView 1.1.2, wsproto 1.2.0, and CrossByte 1.0.1 (Apache License 2.0).
The archived StageWebView package also includes a NOTICE file.
[Dependency licenses and notices](test/harness/lime/vendor/notices)

## Native libraries built from source

The host's native bindings link these libraries statically. Their sources are
vendored in [lime/native/thirdparty](lime/native/thirdparty) at the commits
Lime 8.4.0-rc.1 pins ([pins.json](lime/native/thirdparty/pins.json)), and each
keeps its upstream license file:

- curl (`3163ec06`), under the curl license (MIT/X derivative).
  [License](lime/native/thirdparty/curl/COPYING)
- Mbed TLS (`82e69999`), under the Apache License 2.0 (dual-licensed
  with GPL-2.0-or-later; used here under Apache 2.0).
  [License](lime/native/thirdparty/mbedtls/LICENSE)
- zlib-ng (`12731092`), under the zlib license.
  [License](lime/native/thirdparty/zlib-ng/LICENSE.md)
- The LZMA SDK, as Lime builds it (`openfl/liblzma` `5748ce6a`), by Igor Pavlov, in the public domain as each
  file's header states. Lime's `LZMA.cpp` encoder settings, carried to `lime/native/lzma`, are Lime's (MIT).
- libpng (`cd952f49`), under the PNG Reference Library License version 2.
  [License](lime/native/thirdparty/png/LICENSE)
- libjpeg-turbo (`8ecba364`), under the IJG License and the Modified (3-clause) BSD License; it is based in part
  on the work of the Independent JPEG Group.
  [License](lime/native/thirdparty/jpeg/LICENSE.md) · [IJG README](lime/native/thirdparty/jpeg/README.ijg)
- Cairo (`018b3424`), under the Mozilla Public License version 1.1 (dual-licensed with LGPL-2.1; used here
  under MPL 1.1, since it is linked statically).
  [License](lime/native/thirdparty/cairo/COPYING) · [LGPL 2.1](lime/native/thirdparty/cairo/COPYING-LGPL-2.1) ·
  [MPL 1.1](lime/native/thirdparty/cairo/COPYING-MPL-1.1)
- pixman (`9cc163c9`), under the MIT license.
  [License](lime/native/thirdparty/pixman/COPYING)
- FreeType (`0a0221a1`), under the FreeType License (FTL) (dual-licensed with GPL-2.0; used here under the
  FTL). Portions of this software are copyright © The FreeType Project
  (www.freetype.org). All rights reserved.
  [License](lime/native/thirdparty/freetype/LICENSE.TXT) · [FTL](lime/native/thirdparty/freetype/docs/FTL.TXT)
- HarfBuzz (`c7a7457b`), under the Old MIT license.
  [License](lime/native/thirdparty/harfbuzz/COPYING)
- OpenAL Soft 1.25.2 (`7f9c6de1`), under the GNU Library General Public License version 2 or (at your
  option) any later version. OpenAL Soft offers no other license. Like stock Lime, which links it the same way,
  lime-flight links it statically, into the host binding that `lime.media.AudioInput` and ALC's capture calls use
  (`lime/native/audio-capture`); applications that use neither do not link it. The LGPL then asks whoever
  distributes such an application to give its recipients OpenAL Soft's source and a way to relink the
  application with a modified OpenAL Soft, for example the application's object files or its own source. Portions
  are under the BSD 3-clause license, and its modified PFFFT under its own BSD-style license; it bundles
  {fmt} 11.2.0 and Microsoft's GSL (MIT) and Steffen Schümann's ghc::filesystem (`common/ghc_filesystem.h`, MIT).
  [License](lime/native/thirdparty/openal/COPYING) · [BSD 3-clause portions](lime/native/thirdparty/openal/BSD-3Clause) ·
  [PFFFT](lime/native/thirdparty/openal/LICENSE-pffft) · [fmt](lime/native/thirdparty/openal/fmt-11.2.0/LICENSE) ·
  [GSL](lime/native/thirdparty/openal/gsl/LICENSE)
- PulseAudio 17.0 client headers (`1f020889`) and alsa-lib 1.2.14 headers (`81d70a27`), under the GNU Lesser
  General Public License version 2.1 or later. They are headers only: OpenAL Soft's PulseAudio and ALSA backends
  compile against them and load `libpulse` and `libasound` at run time, so no PulseAudio or ALSA code is built or
  linked. They are vendored in [lime/native/thirdparty/audio-headers](lime/native/thirdparty/audio-headers), with
  the three headers each project's build generates (`pulse/version.h`, `alsa/asoundlib.h`, `alsa/version.h`)
  written out for those releases.
  [PulseAudio license](lime/native/thirdparty/audio-headers/pulse/LICENSE) ·
  [LGPL](lime/native/thirdparty/audio-headers/pulse/LGPL) · [alsa-lib license](lime/native/thirdparty/audio-headers/alsa/COPYING)
- System headers for SDL 3's Linux backends, headers only: libX11 1.8.12, xorgproto 2024.1, libxcb 1.17.0 (with
  xcb-proto 1.17.0), libXcursor 1.2.3, libXext 1.3.4, libXfixes 6.0.0, libXi 1.8.2, libXrandr 1.5.4,
  libXrender 0.9.12, libXScrnSaver 1.2.3, libXtst 1.2.5 (MIT/X11 licenses), libglvnd 1.7.0's GL, GLES and KHR
  headers (MIT), Wayland 1.23.1 (MIT), libxkbcommon 1.7.0 (MIT), D-Bus 1.16.6 (Academic Free License 2.1 or GNU
  GPL 2.0 or later) and systemd 257.13's `libudev.h` (GNU LGPL 2.1 or later), with the client code wayland-scanner
  1.23.1 generates from SDL's Wayland protocols. SDL compiles against them and loads each library at run time, so
  none of their code is built or linked. They are vendored in
  [lime/native/thirdparty/sdl-headers](lime/native/thirdparty/sdl-headers); its README lists each release archive,
  the files taken from it and the few generated ones.
  [Licenses](lime/native/thirdparty/sdl-headers/licenses)
- libogg 1.3.6 and libvorbis 1.3.7 from Xiph.Org, at the commits Lime 8.4 pins (`xiph/ogg` `be05b13e`,
  `xiph/vorbis` `0657aee6`), under the BSD 3-clause license, with libvorbis' later bounds fix in `psy.c` kept.
  They are vendored in [lime/native/vorbis](lime/native/vorbis).
  [libogg license](lime/native/vorbis/ogg/COPYING) · [libvorbis license](lime/native/vorbis/vorbis/COPYING)

The build lists (`*-files.xml`, `mbedtls-flags.xml`), the configuration
headers under `custom/` (for OpenAL Soft also its almalloc.cpp and SIMD mixer wrappers), and the cURL certificate handling
(`lime/net/curl/CURLCertificates.cpp`) come from Lime 8.4.0-rc.1 (MIT), as do the
PNG and JPEG settings in `lime/native/imagecodec`, carried from Lime's `PNG.cpp`
and `JPEG.cpp`, and its GIF decoder there, carried to C from Lime's `GIF.cpp`. The
bundled certificate authorities in `custom/curl/ca_certificates.h` are
Mozilla's, from curl's `cacert.pem`, under the Mozilla Public License 2.0.

`lime/native/fmt` carries HashLink's `libs/fmt`, `include/mikktspace` and `include/minimp3` at
`c3f2a156`, the commit Lime 8.4.0-rc.1 pins (MIT, [License](lime/native/fmt/LICENSE); mikktspace under
Morten S. Mikkelsen's zlib-style license in its header; minimp3 under CC0,
[License](lime/native/fmt/minimp3.LICENSE)), and the TurboJPEG API and its BMP and PPM image I/O from
libjpeg-turbo `8ecba364` (license above).

`lime/native/hashlink` carries the HashLink runtime lime-flight's tools build and copies beside HashLink applications, as
stock Lime builds and ships it: HashLink `c3f2a156`'s VM (`src`), its PCRE2 10.x copy (`include/pcre`) and its
`ssl`, `uv`, `ui` and `mysql` libraries, under the MIT license ([License](lime/native/hashlink/LICENSE); PCRE2
under the BSD 3-clause license with the PCRE2 exception, [License](lime/native/hashlink/pcre/LICENCE)), with Lime
8.4.0-rc.1's own `jit.c` and `std/sys.c` (MIT) in `custom/`, and libuv 1.52.0's common and Linux sources, which
HashLink's `uv` library is built against (MIT, with parts under the licenses in
[LICENSE-extra](lime/native/hashlink/libuv/LICENSE-extra); [License](lime/native/hashlink/libuv/LICENSE)).

`lime/native/dragdrop` carries native-desktop 1.2.2's X11 drag and drop
(`project/src/DragDropLinux.cpp`, MIT), and `lime/native/system` its Linux
trash (`project/src/Trash.cpp`, MIT) and mounted volumes
(`project/src/StorageVolumes.cpp`, MIT).
[License](test/harness/lime/vendor/notices/native-desktop-1.2.2)

`lime/native/secure-storage` ports Lime 8.4.0-rc.1's Linux Secret Service store
(`project/src/system/SecureStorage.cpp`), and `lime/native/network` its POSIX
network interface listing (`project/src/net/NetworkInterfaceBindings.cpp`), to C
(MIT, [License](test/harness/lime/vendor/lime-8.4.0)).

`lime/native/thirdparty/native-ipc` vendors native-ipc 1.0.0's listeners,
connections and threaded Channel layer (`project/include/native_ipc`,
`project/src/Common.cpp`, `PipePosix.cpp`, `PipeWindows.cpp`, `Channel.cpp`
and `Internal.h`, unchanged) and its `PROTOCOL.md`, under the Apache License
2.0 ([License](lime/native/thirdparty/native-ipc/LICENSE)).
`lime/native/thirdparty/native-ipc-files.xml` adapts its `project/Files.xml`.
`lime/native/local-socket` ports Lime 8.4.0-rc.1's `project/src/net/LocalSocket.cpp`
to C (MIT, [License](test/harness/lime/vendor/lime-8.4.0)).

`lime/src/wsproto` vendors wsproto 1.2.0's `src/wsproto`, unchanged, under the
Apache License 2.0 ([License](test/harness/lime/vendor/notices/wsproto-1.2.0)).
Lime 8.4.0-rc.1 depends on it as a haxelib for `lime.net.WebSocket` and
`WebSocketServer`. `lime/native/system` ports Lime 8.4.0-rc.1's
`project/src/system/SecureRandom.cpp` to C (MIT,
[License](test/harness/lime/vendor/lime-8.4.0)).

`lime/native/modplug/libmodplug` vendors libmodplug as SDL_sound 2 carries it, at `502409fb`, the commit Lime
8.4.0 pins (https://github.com/icculus/SDL_sound). libmodplug, by Olivier Lapicque and others, is in the public domain,
as each file's header states. SDL_sound's changes to it are under the zlib License
([License](lime/native/modplug/LICENSE-SDL_sound.txt)). The header standing in for SDL's (`SDL_sound_internal.h`
there) and the binding are lime-flight's.

`lime/native/thirdparty/efsw` vendors efsw at `62f785c5`, the commit Lime
8.4.0-rc.1 pins (`include` and `src`, unchanged, without its test program),
under the MIT License ([License](lime/native/thirdparty/efsw/LICENSE)), built
with Lime's `project/lib/efsw-files.xml` (MIT).
`lime/native/thirdparty/lime/system/FileWatcher.cpp` carries Lime 8.4.0-rc.1's
`project/src/system/FileWatcher.cpp` and `include/system/FileWatcher.h` (MIT,
[License](test/harness/lime/vendor/lime-8.4.0)).

`lime/native/thirdparty/lime/media/video` carries Lime 8.4.0-rc.1's
`project/include/media/VideoDecoder.h`, `project/src/media/video/VideoDecoder.cpp` and
`project/src/media/video/GStreamerVideoBackend.cpp`, with `project/include/media/CameraCapture.h`,
`project/src/media/CameraCapture.cpp` and `project/src/media/CameraCaptureGStreamer.cpp` (MIT,
[License](test/harness/lime/vendor/lime-8.4.0)), with the header's choice of backend narrowed to GStreamer, and
`VideoDecoder.cpp`'s SDL context calls taking lime-flight's run-time lookup under `LIME_VIDEO_SDL_RUNTIME`.
`lime/native/thirdparty/lime/graphics/opengl/OpenGLShareGroups.h` follows the interface of Lime 8.4.0's header of
that name (MIT, same license); its `OpenGL.h`, `OpenGLBindings.h` and `OpenGLVideoBindings.cpp` are lime-flight's.
GStreamer itself (LGPL-2.1-or-later) is not distributed or linked: the backend loads the system's GStreamer at run
time, where it is installed.

`lime/native/thirdparty/stagewebview` carries StageWebView 1.1.2's Linux client, `project/src/EngineClient.cpp`,
`project/src/WebViewBackendPlatform.cpp`, `project/src/PlatformWebView.h` and `project/include/stagewebview/Engine.h`,
`WebViewBackend.h` and `WindowBackend.h`, and the release's prebuilt engine, `ndll/Linux64/stagewebview-gtk.so` and
`ndll/LinuxArm64/stagewebview-gtk.so`, unchanged (Copyright Dimensionscape, Apache License 2.0,
[License](lime/native/thirdparty/stagewebview/LICENSE), [Notice](lime/native/thirdparty/stagewebview/NOTICE)). The
engine links GTK 3 and WebKitGTK 4.1 (LGPL-2.1-or-later and others), which are not distributed: it loads the system's
where they are installed. `lime/native/thirdparty/lime/ui` carries Lime 8.4.0-rc.1's `project/include/ui/WebView.h` and
`project/src/backend/sdl/SDLWebView.cpp`, as `FlightWebView.cpp`, with its parent window and event delivery changed
for lime-flight's host (MIT, [License](test/harness/lime/vendor/lime-8.4.0)).

`lime/native/vulkan` carries Lime 8.4.0-rc.1's Vulkan bindings: the Vulkan regions of `project/src/ExternalInterface.cpp`
(its shared Vulkan helpers and every `lime_vk_*`, `lime_vulkan_renderer_*` and window Vulkan call, with their HashLink
versions), `project/src/graphics/vulkan/VKRenderer.cpp` and `project/include/graphics/vulkan/VKRenderer.h`, with the
parts of `project/src/system/CFFIPointer.cpp` and `project/src/utils/Bytes.cpp` they use (MIT,
[License](test/harness/lime/vendor/lime-8.4.0)). Each call is built for the one target it serves, the Vulkan
loader is opened where Lime asks SDL for it, and the window they take is lime-flight's. `lime/native/vulkan/include/vulkan`
and `include/vk_video` vendor the Khronos Vulkan headers (`vulkan.h`, `vulkan_core.h`, `vk_platform.h` and the video
codec headers, VK_HEADER_VERSION 275, unchanged), as SDL bundles them at `5d249570`, the SDL commit Lime 8.4.0-rc.1
pins, under the Apache License 2.0 (Copyright The Khronos Group Inc., [License](lime/native/vulkan/include/vulkan/LICENSE)).
The Vulkan loader itself is not distributed or
linked: it is opened at run time, where it is installed.

`lime.media.AudioBuffer` reads AIFF, Sun AU, Creative Voice and Shorten as SDL_sound 2 does at `502409fb`, the commit
Lime 8.4.0-rc.1 pins: its readers are written in Haxe after `SDL_sound_aiff.c`, `SDL_sound_au.c`, `SDL_sound_voc.c`
and `SDL_sound_shn.c` (the SANE sample-rate conversion, the chunk walk, the headerless `.au` rule, the VOC block
reader, and the Shorten bit reader, predictors, mu-law table and mu-law/A-law encoders, which SDL_sound has from
Shorten 2 by Tony Robinson and the CCITT reference code), under the zlib license (Copyright Ryan C. Gordon and the SDL_sound
contributors). No SDL_sound source is vendored.
