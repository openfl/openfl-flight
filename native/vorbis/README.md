# Native Vorbis decoder

The `ogg/` and `vorbis/` directories contain the C decoder and container sources from Xiph libogg 1.3.5 and libvorbis 1.3.7, as included in SDL_mixer 3.2.4. Each directory retains its Xiph license in `COPYING`.

HashLink and hxcpp compile these sources with the `VorbisFile` adapter. The previously carried Ogg `config_types.h` defines the fixed-width types used by these sources on platforms that include it.
