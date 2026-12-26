# Audio system headers for OpenAL Soft

OpenAL Soft's PulseAudio and ALSA backends compile against these headers and load
`libpulse` and `libasound` at run time, as Lime 8.4 builds them on Linux. They are
here so a build needs no `libpulse-dev` or `libasound2-dev` package. No PulseAudio
or ALSA code is compiled or linked from this directory.

- `pulse/`: the 27 headers `pulse/pulseaudio.h` includes, from PulseAudio 17.0
  (`https://gitlab.freedesktop.org/pulseaudio/pulseaudio`, tag `v17.0`,
  commit `1f020889c9aa44ea0f63d7222e8c2b62c3f45f68`), `src/pulse/`. They are
  unchanged except `version.h`, which the build generates from `version.h.in`
  with the 17.0 values (`PA_MAJOR` 17, `PA_MINOR` 0, `PA_API_VERSION` 12,
  `PA_PROTOCOL_VERSION` 35). LGPL-2.1-or-later; see `pulse/LICENSE` and `pulse/LGPL`.
- `alsa/`: the 20 headers `alsa/asoundlib.h` includes, from alsa-lib 1.2.14
  (`https://github.com/alsa-project/alsa-lib`, tag `v1.2.14`,
  commit `81d70a27136840fa8fb1bec6eb8e04fc1475a380`), `include/`. They are
  unchanged except `asoundlib.h` and `version.h`, which configure generates: the
  first from `asoundlib-head.h` and `asoundlib-tail.h` with the Linux options, the
  second with the 1.2.14 version numbers. LGPL-2.1-or-later; see `alsa/COPYING`.

The OSS backend uses `linux/soundcard.h` from the C library's kernel headers.
