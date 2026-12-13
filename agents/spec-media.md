# `openfl.media` behavioral specification

Reference: the non-Flash branch of `src/openfl/media/` in the OpenFL 9.5.2
distribution. On the Flash target these types are aliases to the corresponding
`flash.media` types, so Flash Player or AIR behavior supersedes the portable
behavior below.

Status describes the current `src/openfl/media/` implementation:

- `[x]` implements the OpenFL 9.5.2 observable contract.
- `[ ]` An open adapter task with an assigned owner.

The 9.5.2 source, rather than the broader Flash API documentation embedded in
that source, is normative here. In particular, declarations inside `#if false`
are not part of the portable API.

## `Sound`

- `[x]` `new(stream = null, context = null)` initializes `bytesLoaded` and
  `bytesTotal` to `0`, `isBuffering` to `false`, and `url` to `null`. A non-null
  request immediately calls `load(stream, context)`; a null request remains an
  empty sound that may be populated later.
- `[x]` `load(stream, context = null)` records `stream.url` literally (9.5.2
  does not normalize it to an absolute/final redirect URL) and marks a URL load
  in progress. `context.bufferTime` and `context.checkPolicyFile` are retained
  API inputs but are not consulted by the 9.5.2 portable loader.
- `[x]` `Sound.load` dispatches `Event.OPEN` synchronously before the
  backend transfer. The Flight browser and desktop targets both start a
  load without Lime. The headless `media/sound-lifecycle` fixture records
  the opening event and immediate-close sequence.
- `[x]` A successful URL load dispatches any backend progress notifications,
  then a final `ProgressEvent.PROGRESS` whose loaded and total byte counts are
  equal, then `Event.COMPLETE`. A decode/load failure dispatches
  `IOErrorEvent.IO_ERROR`. Despite the class documentation, the portable 9.5.2
  implementation never populates ID3 data and never dispatches `Event.ID3`.
  Thus its actual success lifecycle is `open -> progress* -> complete`, not
  `open -> progress -> id3 -> complete`.
- `[x]` A missing browser audio provider or failed desktop transfer or
  decode produces `IOErrorEvent.IO_ERROR`. Native loading uses URLLoader's
  file and HTTP paths, then decodes using Flight's native audio codecs.
- `[x]` `bytesLoaded` and `bytesTotal` stay at zero, as in 9.5.2.
  Progress events carry the byte counts. `isBuffering` remains false.
- `[x]` `id3` returns a newly constructed, empty `ID3Info` on every access.
  Mutating one returned object does not persist to the next access.
- `[x]` `length` is the decoded duration in milliseconds, or `0` without a
  decoded resource. 9.5.2 derives it from PCM/sample metadata (or an encoded
  Vorbis/Howler duration); the Flight adapter reads resource duration.
- `[x]` `url` is null before loading and otherwise the request string assigned
  by `load`. `isURLInaccessible` is only a commented Flash declaration and is
  not available on the non-Flash 9.5.2 surface.
- `[x]` In the Flight browser build, `sampleRate` reports the active
  Web Audio context rate and falls back to `44100` when the context is
  unavailable. A Web Audio probe uses a 48 kHz context.
- `[x]` Desktop `Sound.close` stops channels using the decoded resource
  and disposes it. `NativeSoundPlaybackProbe` closes a sound with an active
  channel and checks that its position resets without a completion event.
- `[x]` Browser close aborts the in-flight request. Native close aborts the
  URLLoader transport and invalidates its callbacks. `NativeSoundLoadingProbe`
  cancels a partial HTTP body and loads a replacement with the same Sound.
- `[x]` `fromFile(path)` uses the packaged desktop Flight WAV and Ogg
  Vorbis codecs synchronously. A missing or undecodable file throws
  `IOError`. Synchronous loading returns null where unavailable.
- `[x]` `fromAudioBuffer(buffer)` retains the exact Lime buffer. Playback
  uses its PCM, lazy decoded clip, or seekable native Vorbis source. Closing
  the sound stops active OpenFL channels that share the buffer.
- `[x]` `loadFromFile(path)` and `loadFromFiles(paths)` return asynchronous
  Futures in the browser and on desktop. The native probe checks fallback
  after a missing file and verifies that the returned Sound is decoded.
- `[x]` `loadCompressedDataFromByteArray` decodes the requested slice
  without advancing its position. A successful decode dispatches
  `open → progress → complete`. Invalid input dispatches `ioError`.
  Desktop decoding requires no playback device. The native probe checks
  the exact byte counts and position with prefix and suffix bytes.
- `[x]` `loadPCMFromByteArray` reads the requested frame slice without
  advancing the caller's position or interpreting its `ByteArray.endian`
  flag. `"float"` selects 32-bit samples. Other formats select signed 16-bit
  samples. Success reports the slice size in the synchronous progress event
  between `open` and `complete`. The paired browser probe and all four
  desktop PCM captures verify a short sample slice with prefix and suffix
  data. Null input dispatches `ioError`.
- `[x]` `play(startTime = 0, loops = 0, sndTransform = null)` returns `null`
  after 32 active channels. Otherwise it returns a registered `SoundChannel`,
  clones/defaults the transform, seeks in milliseconds, applies global times
  local volume, and starts now or after a pending URL load.
- `[x]` The executable 9.5.2 path repeats `loops - 1` times for values
  greater than one. Values `0` and `1` both play once, and `2` plays twice.
  The native PCM capture includes a clip that starts at the truncated
  20 ms offset on both passes, together with a clip that plays once.
- `[x]` During a URL load, only the most recent pending channel starts.
  The PCM capture gives the two pending channels opposite pans and checks
  that only the last channel is audible.
- `[x]` Native playback uses Flight's SDL audio service for both SDL and
  Winit. The HashLink and hxcpp probes recorded the same output on both
  hosts with the SDL disk driver. Each 44.1 kHz stereo capture contained
  1,764 frames mixing both clips, 14,112 frames from the repeating clip
  including the overlap, and 3,528 frames from the last pending channel.
- `[x]` On desktop, an empty `Sound` can supply
  interleaved 44.1 kHz stereo through `SampleDataEvent.SAMPLE_DATA`. The
  channel requests blocks on the application thread and signals completion
  after consuming the last queued frame or when the first request is empty.
  All four desktop captures contained 12,288 consecutive generated frames.
- `[x]` Browser generated audio uses the Flight Web Audio context. The same
  stereo, exhaustion and stop probe passed on Flight and OpenFL 9.5.2 (`b9df4e8d`).
- `[x]` `extract` is available through the Flash typedef. Portable 9.5.2
  compiles out the declaration. `media/surface` checks its absence.

## `SoundChannel`

- `[x]` Channels are created only by `Sound.play`; construction initializes
  `leftPeak` and `rightPeak` to the literal value `1`, installs a cloned/default
  transform, registers with `SoundMixer`, and starts a supplied source.
- `[x]` `position` is milliseconds. While valid, the getter reports source
  current time plus its initial offset and the setter seeks relative to that
  offset; after stop/completion both getter and setter return `0`. The Flight
  adapter exposes the channel's absolute current time and seeks directly, which
  yields the same public playhead for ordinary playback.
- `[x]` `soundTransform` getters return a clone, so callers must assign the
  modified value back. A non-null setter copies the supplied volume and pan;
  null is ignored. Volume updates immediately and is multiplied by the global
  mixer volume.
- `[x]` Channel pan updates reach Flight on desktop and in the browser
  build. `leftPeak` and `rightPeak` retain the portable 9.5.2 values of `1`.
- `[x]` `stop()` is idempotent, unregisters and disposes/stops the channel, and
  does not dispatch `Event.SOUND_COMPLETE`.
- `[x]` Natural exhaustion unregisters the channel and dispatches one
  `Event.SOUND_COMPLETE` from the channel. Explicit stop and failed load do not.

## `SoundMixer`

- `[x]` `bufferTime` is a mutable static integer whose portable default is `0`;
  the 9.5.2 implementation stores no relationship between it and playback.
- `[x]` `soundTransform` is global. It begins as `(volume=1, pan=0)` or volume
  zero under `mute`/`mute_sound`; assignment clones the value and immediately
  refreshes every registered channel. The getter exposes the stored object
  itself rather than a clone. Assigning null faults when the setter attempts to
  clone it.
- `[x]` Global volume composes multiplicatively with channel volume.
- `[x]` Global pan adds to channel pan and clamps to `[-1, 1]`.
  Assigning the mixer transform refreshes live native and browser channels.
- `[x]` `stopAll()` walks the live channel list backwards and calls `stop()` on
  every channel. It does not dispatch completion events.
- `[x]` `areSoundsInaccessible()` always returns `false` in portable 9.5.2 and
  in the current adapter.
- `[x]` Portable 9.5.2 compiles out `computeSpectrum` and reserves
  `audioPlaybackMode` for the AIR surface. The portable surface fixture
  checks both declarations are absent.

## `SoundTransform`

- `[x]` `new(vol = 1, panning = 0)` assigns those values verbatim and sets
  `leftToLeft`, `leftToRight`, `rightToLeft`, and `rightToRight` all to `0`.
- `[x]` `volume`, `pan`, and all four matrix fields are ordinary mutable
  `Float`s. Despite the documented ranges (`volume` 0..1, `pan` -1..1), this
  class performs no clamping. Sound playback clamps the sum of mixer and
  channel pan, but does not clamp volume.
- `[x]` The private compatibility `clone()` used by the media classes constructs
  `new SoundTransform(volume, pan)` and therefore does not preserve custom
  matrix fields. Portable 9.5.2 does not use the four matrix fields in audio
  routing; the adapter matches that behavior.

## `Video`

- `[x]` `new(width = 320, height = 240)` creates a non-interactive display
  object with logical bounds `(0,0,width,height)`, `smoothing = false`, and
  `deblocking = 0`. Although the prose says zero dimensions fall back to the
  defaults, the 9.5.2 code stores zero verbatim; the adapter does likewise.
- `[x]` Setting inherited `width` or `height` resets the corresponding scale to
  `1` and changes the logical video surface dimension. Reading returns logical
  size times scale. These changes do not dispatch `Event.RESIZE`; 9.5.2 has no
  Video-specific resize event path.
- `[x]` `deblocking` is a mutable integer (documented values 0 through 5) and
  `smoothing` is a mutable boolean. Portable 9.5.2 stores both; its HTML texture
  renderer uses the display smoothing state but does not implement codec
  deblocking.
- `[x]` Desktop Flight GL and WGPU providers apply `smoothing` to each attached
  Video texture. The [decoded frame probe](../test/display-smoke/src/NativeVideoSamplingProbe.hx)
  checks nearest and linear pixels before and after swapping the filters on two
  views of the same paused Y4M stream on HashLink and hxcpp.
- `[x]` A two-color Y4M playback control advanced both views, paused, sought
  while paused, and resumed on SDL GLX, SDL EGL, and Winit with HashLink and
  hxcpp. Detaching the first view preserved the second view's texture and
  playback controls. Detaching the remaining view restored the Stage background.
- `[x]` The Y4M providers retain `deblocking` as public state without
  modifying the raw frames. AIR's filters act on artifacts from Sorenson
  and On2 VP6 compression. Those filters require their respective decoders.
  [AIR Video.deblocking](https://airsdk.dev/reference/actionscript/3.0/flash/media/Video.html#deblocking)
- `[x]` `attachNetStream(stream)` replaces the association; passing null
  detaches it. HTML5 starts an attached open stream. Flight borrows the
  video element, so detaching leaves the stream and its playback intact.
- `[x]` Browser intrinsic dimensions are readable inside the
  `onMetaData` callback before a frame is ready. The paired attachment
  probe checks metadata, fixed display size, clear, detach and reattach.
  `NativeVideoSurfaceSmoke` covers native surface creation. The decoded frame
  probe also checks intrinsic dimensions, clear, and detach on both native renderers.
- `[x]` Video.clear matches 9.5.2 by preserving the attached stream and dimensions. Evidence —
  OpenFL 9.5.2 npm runtime `lib/_gen/openfl/media/Video.js`.
- `[x]` `NetStream.play` owns the native Y4M session and reports dimensions
  and duration through `onMetaData` even before a Video is attached.
  `NetStream.Play.Start` follows metadata. The desktop provider emits one
  stop and an `onPlayStatus` completion at end of stream. A decoder failure
  reports `NetStream.Play.Failed` and clears the metadata and playhead.
  Closing or replacing the stream cancels its pending load and polling.
  Closing resets the playhead while retaining the displayed Y4M texture.
  Disposal or detachment releases that texture. The lifecycle probe passed
  with a data URL and with loopback HTTP, and pixel captures verified the
  displayed frame after close and after disposal on SDL GLX, SDL EGL and Winit
  with HashLink and hxcpp. [AIR NetStream.dispose](https://airsdk.dev/reference/actionscript/3.0/flash/net/NetStream.html#dispose())
  [Native lifecycle probe](../test/display-smoke/src/NativeVideoLifecycleProbe.hx)
- `[x]` Native seeks preserve the portable `SeekStart.Notify` and
  `Seek.Complete` event sequence. An out-of-range seek with known duration
  emits `Seek.InvalidTime` with the last valid time in `details`. A paused
  seek updates `NetStream.time` while the same stream remains attached.
  Browser `play()` reopens a closed stream so a subsequent attachment can
  start its playback again.
  [AIR NetStatusEvent](https://airsdk.dev/reference/actionscript/3.0/flash/events/NetStatusEvent.html#info)
- `[x]` Bounds and hit tests use the logical rectangular surface, transformations,
  and visibility. Because Video is not an `InteractiveObject`, it is not itself
  an interactive event target.
- `[x]` Absent non-Flash Video.attachCamera matches 9.5.2 portable Video. Evidence — OpenFL 9.5.2
  npm runtime `lib/_gen/openfl/media/Video.js`.

## Value and context types

- `[x]` `SoundLoaderContext.new(bufferTime = 1000, checkPolicyFile = false)`
  stores both values verbatim. `bufferTime` is milliseconds. Portable Sound
  ignores both settings, so no policy-file event or delayed buffering behavior
  follows from them.
- `[x]` `ID3Info.new()` leaves its mutable string fields `album`, `artist`,
  `comment`, `genre`, `songName`, `track`, and `year` null. Additional dynamic
  tag names are not declared on the Haxe class.
- `[x]` `AudioPlaybackMode` has string values `AMBIENT = "ambient"`, `MEDIA =
  "media"`, and `VOICE = "voice"` (integer-backed 0, 1, 2 on legacy targets).
  It is only a value type here; no portable mixer property consumes it.
- `[x]` `CameraPosition` has `BACK = "back"`, `FRONT = "front"`, and `UNKNOWN
  = "unknown"` (integer-backed 0, 1, 2 on legacy targets). The media package in
  this source snapshot contains no portable Camera class using it.
