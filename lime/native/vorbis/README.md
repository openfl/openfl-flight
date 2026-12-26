# Native Vorbis decoder

The `ogg/` and `vorbis/` directories contain the C sources of Xiph libogg 1.3.6 and libvorbis 1.3.7 at the commits Lime 8.4 pins (`xiph/ogg` `be05b13e98b048f0b5a0f5fa8ce514d56db5f822`, `xiph/vorbis` `0657aee69dec8508a0011f47f3b69d7538e9d262`), recorded in `lime/native/thirdparty/pins.json`. Headers sit beside the sources. One change from the pin is kept: libvorbis' later bounds fix in `vorbis/psy.c` (the `inthalfoc` clamp), which keeps the encoder's noise interpolation inside its array; the decoder `VorbisFile` uses does not reach it. Each directory retains its Xiph license in `COPYING`.

HashLink and hxcpp compile these sources with the `VorbisFile` adapter. The previously carried Ogg `config_types.h` defines the fixed-width types used by these sources on platforms that include it.
