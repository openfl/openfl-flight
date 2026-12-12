# Remaining package behavior specification

Reference: OpenFL 9.5.2 under `../haxelib/openfl/9,5,2/src/openfl/`.
Adapter: `src/openfl/`. This specification covers the non-Flash public behavior
of `openfl.errors`, `openfl.sensors`, `openfl.printing`, `openfl.external`,
`openfl.filesystem`, `openfl.security`, `openfl.globalization`,
`openfl.profiler`, and `openfl.permissions`.

Legend:

- [x] The adapter preserves the observable OpenFL 9.5.2 behavior.
- [ ] An open adapter task with an assigned owner.

## `openfl.errors`

The nine adapter files in this package are byte-for-byte identical to the
OpenFL 9.5.2 sources.

- [x] `Error` extends `haxe.Exception` on Haxe 4.1 and later. Its constructor
  accepts `message = ""` and `id = 0`, supplies the message to the superclass,
  stores the read-only `errorID`, and sets the mutable `name` to `"Error"`.
  On older Haxe it is a standalone class with the same three public values.
- [x] `Error.toString()` returns `message` whenever it is non-null, including
  when it is empty, and returns `"Error"` only for a null message.
  `getStackTrace()` returns `CallStack.toString(CallStack.exceptionStack())`;
  it does not preserve a construction-time stack snapshot.
- [x] `ArgumentError`, `IOError`, `IllegalOperationError`, `RangeError`,
  `SecurityError`, and `TypeError` accept `message = ""`, force `errorID = 0`,
  and replace `name` with their class name.
- [x] `PermissionError(message = "", id = 0)` preserves both arguments and
  sets `name = "PermissionError"`.
- [x] `EOFError(message = null, id = 0)` ignores both supplied arguments,
  forces message `"End of file was encountered"`, `name = "EOFError"`, and
  `errorID = 2030`.

## `openfl.sensors`

### `Accelerometer`

- [x] `isSupported` performs lazy one-time discovery. The reference selects
  the first Lime accelerometer and installs one static update callback; the
  adapter asks Flight once, creates and attaches one Flight sensor set, and
  connects its accelerometer signal. Subsequent reads reuse the cached result.
- [x] Browser builds share one motion subscription between OpenFL and
  lime-flight. Desktop Flight reports unsupported as Lime 8.3.2 does on
  desktop. Native mobile motion discovery requires a mobile host.
- [x] Shared readings begin at `x = 0`, `y = 1`, `z = 0`. Each native/Flight
  reading replaces all three. A new instance initializes support, starts with
  `muted = false`, and requests the default 34 ms interval.
- [x] Overridden `addEventListener` first registers the listener and then calls
  the update routine for every event type, not only `AccelerometerEvent.UPDATE`.
  That routine immediately dispatches an `UPDATE` event containing
  `Timer.stamp()` in seconds and the current shared axes, even if hardware is
  unsupported.
- [x] `setRequestedUpdateInterval(interval)` stores the supplied integer,
  throws `ArgumentError` for a negative value, converts zero to 34, stops the
  old timer, and, when supported and not muted, creates a repeating timer that
  dispatches current readings. Changing `muted` restarts that timer.

### `DeviceRotation`

- [x] The class is identical to OpenFL 9.5.2, including the plain sys class
  and AIR typedef. The sys implementation reports `isSupported = false`,
  exposes read-only `muted = false`, throws `IllegalOperationError("Not supported")`
  from construction, and has an inert `setRequestedUpdateInterval(Float)`.

### `Geolocation`

- [x] The class is identical to OpenFL 9.5.2. The accuracy constants are
  `"best"`, `"bestForNavigation"`, `"hundredMeters"`, `"kilometer"`,
  `"nearestTenMeters"`, and `"threeKilometers"`. Defaults include best
  accuracy, `locationAlwaysUsePermission = false`,
  `pausesLocationUpdatesAutomatically = true`, `muted = false`, and
  `permissionStatus = UNKNOWN`.
- [x] The plain sys class reports unsupported, throws
  `IllegalOperationError("Not supported")` from construction, and leaves
  permission and interval requests inert. AIR supplies the native class.

## `openfl.printing`

- [x] `PrintJobOptions` is a mutable record with `printAsBitmap`, initialized
  from a constructor argument that defaults to false.
- [x] `PrintJobOrientation` has `LANDSCAPE = "landscape"` and `PORTRAIT =
  "portrait"`; ordinary targets represent them as nullable integers 0 and 1
  with string conversions, while `openfljs` stores the strings directly.
- [x] `PrintJob` exposes mutable `orientation` and read-only `pageHeight`,
  `pageWidth`, `paperHeight`, and `paperWidth`. Construction does not initialize
  them explicitly, so the orientation is null and dimensions are zero.
- [x] `PrintJob.isSupported` is true on HTML5 and false on other portable
  targets.
- [x] On HTML5, `start()` resets the page list and returns true.
  `addPage()` draws into a transparent bitmap sized from the supplied
  rectangle or sprite bounds, rounding width and height up.
- [x] After a successful start, `send()` opens a 500 by 500 browser window,
  appends PNG images with print-only page breaks, and focuses and prints
  the window after 500 ms. A paired browser probe exercised the window
  and page lifecycle against OpenFL 9.5.2.

## `openfl.external.ExternalInterface`

- [x] `available` is true only for HTML5, and mutable
  `marshallExceptions` starts false. The adapter preserves these flags.
- [x] On HTML5, `objectID` returns the window element's ID, with null before
  a window exists. The Flight window uses its configured element or canvas.
- [x] HTML5 `addCallback` assigns the closure to the window element. The
  public browser Stage probe checks registration, invocation, and the
  native JavaScript receiver for `call()`.
- [x] `call(functionName, p1 ... p5)` returns null outside HTML5. On HTML5 it
  evaluates the requested JavaScript expression; unless the name matches a
  parenthesized expression, it rewrites the expression to bind the resolved
  function to its owner object. Evaluation errors and non-functions return
  null.
- [x] Invocation stops at the first null optional argument: null cannot be
  passed and followed by later arguments. It returns the JavaScript result,
  and invocation exceptions propagate regardless of `marshallExceptions`.

## `openfl.filesystem`

### `FileMode`

- [x] This enum contains `APPEND = "append"`, `READ = "read"`, `UPDATE =
  "update"`, and `WRITE = "write"`. Ordinary targets use nullable integer
  values 0 through 3 with string conversion; `openfljs` uses strings directly.

### `File`: identity, paths, and metadata

- [x] `File` extends `FileReference`. A null constructor path leaves an empty
  reference; a non-null path is assigned through `nativePath`. The inherited
  `creationDate`, `modificationDate`, `name`, `size`, `type`, and `extension`
  are refreshed lazily from filesystem metadata, while `icon` is always null.
- [x] On an inherited upload without a file worker, `File.cancel()` retains
  the 9.5.2 missing-worker error. Starting another upload through the same
  `File` delivers completion for the replacement. Linux loopback probes
  exercised both on HashLink and hxcpp.
- [x] `lineEnding` is CRLF on Windows and LF elsewhere; `separator` is
  backslash on Windows and slash elsewhere. `workingDirectory` is `Sys.getCwd()`
  with trailing separators removed.
- [ ] The Windows known-folder and macOS Foundation lookups are wired
  through SDL's user-folder APIs. Native checks on those platforms are pending.
- [x] On Linux, File and lime-flight preserve the guarded home-relative
  desktop and documents paths. File also resolves application and user paths.
  Application storage uses the platform data root and OpenFL's company and
  file metadata, with the reference defaults when metadata is absent.
- [x] `exists` and `isDirectory` query Haxe `FileSystem`. `isHidden` uses the
  Windows attribute or a leading dot on other targets. The `File` declaration
  matches 9.5.2 for filesystem metadata.
- [x] `nativePath` resolves `app:` and `app-storage:`, applies native separators,
  and refreshes stats. The URL setter strips the first five characters of
  either scheme, matching 9.5.2 behavior.
- [x] `url` uses the resolved native path and returns a `file://` URL with escaped
  path characters. `parent` matches the reference separator handling and returns
  null for the Unix filesystem root.
- [x] Native byte/text helpers pass filesystem errors through and write the
  requested ByteArray range or text using Haxe system file operations.

### `File`: dialogs and path operations

- [x] Only one browse operation may be pending per `File`; another throws
  `IllegalOperationError("File Dialog is already open.")`. Directory, open,
  multiple-open, and save operations produce `SELECT`, `SELECT_MULTIPLE`, or
  `CANCEL`; a single selection replaces this object's path, while multiple
  selection leaves it unchanged and supplies newly constructed files.
- [x] `browse(typeFilter)` calls `browseForOpen("Open", typeFilter)` and always
  returns false, rather than reporting whether a dialog was shown.
- [x] Native File dialogs pass the 9.5.2 title, starting path, and file filters
  through SDL. The Linux dialog probe checks folder, save, and multi-file
  selection on SDL and Winit with HashLink and hxcpp.
- [x] Native `cancel()` dispatches `CANCEL` for a file worker and suppresses its result.
  Canceling without a worker throws, as in 9.5.2. File dialogs have their own lifecycle.
  Cancel listeners can start a new worker on the same `File`.
- [x] `canonicalize()` removes `.` and paired `..` segments and walks existing
  directory listings to recover filesystem casing. It rewrites this object's
  path and does not guarantee symlink resolution.
- [x] `clone()` creates an empty `File`, reflectively copies all accessible
  instance fields/properties while swallowing individual failures, and does not
  copy event registrations or filesystem content.
- [x] `resolvePath(path)` strips trailing separators from the base and appends
  a native separator and the supplied path. It preserves literal `..` segments.
- [x] `getRelativePath(ref, useDotDot = false)` normalizes separators and
  returns the shared-tail relative path. It returns null when no common prefix
  exists or walking upward would be required while `useDotDot` is false.
- [x] `createTempFile()` and `createTempDirectory()` choose random nonexistent
  names under the system temporary directory but do not create either object.
  `getRootDirectories()` probes the hard-coded A-through-Z drive list; on
  non-Windows that is `A:/` through `Z:/`, not the Unix `/` root.

### `File`: filesystem mutation and events

- [x] Synchronous copy validates overwrite, recursively copies directories,
  creates missing destination parents, and maps failure to `IOError` 3003.
  Delete-directory optionally recurses; delete-file removes a file;
  create-directory recursively creates; directory listing throws `IOError`
  3007 for a non-directory and returns child `File` objects.
- [x] `moveTo()` copies then deletes the original and checks whether overwrite
  is allowed before copying.
- [x] `openWithDefaultApplication()` delegates to Lime or invokes the platform's
  default file launcher. A Linux probe recorded the path as a single argument.
- [x] Native `copyToAsync`, both delete variants, listing, and `moveToAsync` use a
  worker and publish results on the caller's event loop. The guarded reference
  HashLink probe observed deferred completion and an empty `IO_ERROR` for a
  missing file delete.
- [x] Flight desktop uses Haxe system calls for synchronous file operations
  and native workers for asynchronous ones. The legacy Flight facade requires
  its host to settle synchronous operations immediately.

### `FileStream`

- [x] A new stream starts closed with big endian byte order,
  `objectEncoding = HXSF`, `position = 0`, `readAhead = POSITIVE_INFINITY`,
  `isWriting = false`, and `bytesAvailable = 0`. Closed or wrong-direction
  reads/writes throw `Error` with ID 2092.
- [x] `open(file, mode)` is synchronous. `READ` opens an existing input,
  `WRITE` creates parents and truncates, `APPEND` writes at the end, and
  `UPDATE` opens read/write at position zero. Invalid opens become `IOError`.
  `close()` closes without an event; reopening first closes the prior handle.
- [x] Flight desktop `FileStream` opens native seekable file handles.
  The legacy Flight path uses a `ByteArray` backing buffer.
- [x] `position` controls the byte cursor and `bytesAvailable` is remaining
  bytes. `endian` affects numeric methods. Boolean, signed/unsigned byte,
  short, int, float, double, UTF, UTF-bytes, byte-array, and multi-byte methods
  otherwise follow `IDataInput`/`IDataOutput` and `ByteArray` semantics;
  `length = 0` in byte-array methods means all remaining bytes.
- [x] Flight desktop `openAsync(READ)` reads 4,096,000-byte pages as
  `readAhead` allows. Each page updates `bytesAvailable` and emits progress
  on the caller's event loop, followed by completion at EOF.
- [x] Flight desktop asynchronous writes drain queued byte ranges in order
  and report real pending and total byte counts. Close drains writes before
  `CLOSE`. Reopening drains the previous file and suppresses its callbacks.
- [x] The portable `readMultiByte` and `writeMultiByte` paths use UTF-8 as
  in 9.5.2. Native `truncate()` preserves the requested prefix and reopens
  the file at the resulting position.
- [x] Synchronous AMF0 and AMF3 reads consume through EOF. HXSF and JSON
  consume one 16-bit length-prefixed frame. The large encodings are inert on
  a synchronous stream. Asynchronous streams use the ByteArray encoding and
  endian defaults from open time, including the 32-bit length variants.

## `openfl.security`

These three adapter files are byte-for-byte identical to OpenFL 9.5.2.

- [x] `CertificateStatus` contains `expired`, `invalid`, `invalidChain`,
  `notYetValid`, `principalMismatch`, `revoked`, `trusted`, `unknown`, and
  `untrustedSigners`. Ordinary targets use nullable integers 0 through 8 with
  string conversions; `openfljs` stores strings.
- [x] `X500DistinguishedName` has a private constructor and read-only common,
  country, locality, organizational-unit, organization, and state/province
  strings. `toString()` omits null fields and concatenates the rest in exactly
  `/CN=`, `/C=`, `/L=`, `/OU=`, `/O=`, `/S=` order, returning `""` when all
  are null.
- [x] `X509Certificate` has a private constructor and no methods. It is only a
  read-only record for encoded bytes, issuer/subject names and unique IDs,
  serial number, signature algorithm/parameters, subject key/algorithm,
  validity dates, and unsigned version; unpopulated fields retain null or zero
  target defaults.

## `openfl.globalization`

All six adapter files in this package are byte-for-byte identical to OpenFL
9.5.2.

### Enumeration values

- [x] `DateTimeNameContext`: `FORMAT = "format"` (0) and `STANDALONE =
  "standalone"` (1). `DateTimeNameStyle`: `FULL = "full"` (0),
  `LONG_ABBREVIATION = "longAbbreviation"` (1), and `SHORT_ABBREVIATION =
  "shortAbbreviation"` (2).
- [x] `DateTimeStyle`: `CUSTOM`, `LONG`, `MEDIUM`, `NONE`, and `SHORT` map to
  the lowercase strings and integers 0 through 4 in that order.
- [x] `LastOperationStatus` maps integers 0 through 16 respectively to
  `bufferOverflowError`, `errorCodeUnknown`, `illegalArgumentError`,
  `indexOutOfBoundsError`, `invalidAttrValue`, `invalidCharFound`,
  `memoryAllocationError`, `noError`, `numberOverflowError`, `parseError`,
  `patternSyntaxError`, `platformAPIFailed`, `truncatedCharFound`,
  `unexpectedToken`, `unsupportedError`, `usingDefaultWarning`, and
  `usingFallbackWarning`. Unknown string conversions return null. `openfljs`
  stores the strings directly for all these abstracts.

### `LocaleID`

- [x] `DEFAULT` is `"i-default"`. Constructing that literal keeps it as both
  `name` and language, uses empty region/script, sets RTL false, and reports
  `NO_ERROR`; it does not resolve the user's locale in the constructor.
- [x] Non-HTML normalization changes underscores to hyphens, lowercases the
  language, converts `root` to `und`, title-cases a four-letter script,
  uppercases a two/three-character region, and drops remaining variants.
  HTML5 instead constructs and maximizes `Intl.Locale`, retaining its base
  name, language, region, and script. Successful parsing reports `NO_ERROR`;
  exceptions report `ERROR_CODE_UNKNOWN`.
- [x] `getLanguage`, `getRegion`, `getScript`, `getVariant`, and
  `isRightToLeft` return cached values without changing status. Variant is
  always empty. RTL recognizes the fixed Avestan, Arabic, Aramaic, Southern
  Balochi, Bakhtiari, Sorani, Dhivehi, Persian, Gilaki, Hebrew, Kurdish,
  Mazanderani, N'Ko, Western Punjabi, Pashto, Sindhi, Uyghur, Urdu, and Yiddish
  language-code list.

### `DateTimeFormatter`

- [x] Non-HTML `getAvailableLocaleIDNames()` returns a fixed one-element
  `Vector("en-US")`; construction retains the requested locale but always sets
  actual locale `en-US` and `NO_ERROR`. HTML5 returns an empty available list
  and obtains its actual locale from `Intl.DateTimeFormat.resolvedOptions()`.
- [x] `getDateStyle`, `getTimeStyle`, and `getDateTimePattern` return stored
  values and set `NO_ERROR`. `getFirstWeekday()` returns zero with `NO_ERROR`
  natively; HTML5 returns zero with `PLATFORM_API_FAILED`.
- [x] `setDateTimeStyles` rejects `CUSTOM` in either argument with
  `ILLEGAL_ARGUMENT_ERROR` and otherwise stores both styles. Native patterns
  are English combinations of `EEEE, MMMM d, yyyy`, `MMMM d, yyyy`, or
  `M/d/yyyy` and `h:mm:ss a` or `h:mm a`; `NONE` omits its side. HTML5 resolves
  a pattern from `Intl` parts.
- [x] Native style formatting is English: long dates include full weekday and
  month, medium dates still use the full month, short dates are M/d/yyyy,
  short times omit seconds, and other time styles include them. The source's
  exact 12-hour quirk is preserved: only hours greater than 12 become PM, so
  noon is labeled AM and midnight prints hour 0.
- [x] `setDateTimePattern` rejects null or more than 255 characters with
  `PATTERN_SYNTAX_ERROR`, otherwise sets both styles to `CUSTOM` before
  tokenizing. Unknown letters are syntax errors. Native unsupported tokens are
  quarter, week/year, day/year, weekday occurrence, week/month, milliseconds,
  and all timezone forms; HTML5 supports `z` but rejects `Q`, `w`, `D`, `F`,
  `W`, `Z`, and `v`. The missing early return after `S` is preserved, so a later
  token may overwrite its `UNSUPPORTED_ERROR` status.
- [x] Native custom formatting supports quoted text and tokens for era, year,
  month, date, weekday, AM/PM, four hour systems, minute, and second. It
  preserves 9.5.2 quirks including adding one to the already one-based date,
  mapping hour-11 through a decremented 12-hour value, and mapping hour-24 as
  the actual hour plus one. Unsupported tokens contribute empty text.
- [x] Native month names are the 12 fixed English full names or their first
  three characters. Native weekdays are Sunday through Saturday, full or
  truncated to three characters for long abbreviation and two for short;
  context is ignored. HTML5 obtains localized arrays from `Intl`.
- [x] `format()` uses the custom pattern when either style is `CUSTOM` and
  otherwise uses styles. Native `formatUTC()` uses the stored pattern whenever
  it is non-null—even one generated by a style setter—while HTML5 delegates
  style dates to `Intl`. Successful formatting sets `NO_ERROR`.

## `openfl.profiler.Telemetry`

- [x] `connected` is true only for C++ or Neko builds with `hxtelemetry` and
  outside macro context. `spanMarker` is the read-only constant `0.0` rather
  than a clock sample.
- [x] `registerCommandHandler` and `unregisterCommandHandler` always return
  false. `sendMetric` and `sendSpanMetric` are no-ops. Hidden
  `TelemetryCommandName` values are `.event` and `.render`.
- [x] When telemetry is enabled, Stage initializes `HxTelemetry` from application
  metadata. The frame marker precedes `ENTER_FRAME`. Render timing covers the
  display update and drawing after the Stage `RENDER` event, and restores the
  profiler stack when drawing exits. `NativeStageTelemetryProbe` compares the
  calls and metadata against guarded OpenFL 9.5.2 with a test-only profiler recorder.

## `openfl.permissions.PermissionStatus`

- [x] The adapter file is identical to OpenFL 9.5.2. `DENIED`, `GRANTED`,
  `ONLY_WHEN_IN_USE`, and `UNKNOWN` have strings `denied`, `granted`,
  `onlyWhenInUse`, and `unknown`; ordinary targets use nullable integers 0
  through 3 with string conversion and unknown strings map to null, while
  `openfljs` stores strings directly.
