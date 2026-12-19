# Pre-b18 Lime 8.4 HashLink build failures

The baseline at `18cbc0c9` recorded 43 failed class builds across 32 first-error signatures. 33 classes first report a missing type, and 10 first report a missing member.

Groups use the first compiler diagnostic in each saved build log, skipping warnings and macro call-site notes. The [per-class table](build-failures.tsv) preserves the file and line, full message and source log.

| First-error signature | Count | Classes |
| --- | ---: | --- |
| `Class<lime._internal.graphics.ImageDataUtil> has no field gaussianBlur` | 3 | `graphics.ImageBlurNativeTest`, `graphics.ImageBlurTest`, `graphics.ImageDataUtilTest` |
| `Type not found : lime.media.VideoDecoder` | 3 | `media.VideoBytesTest`, `media.VideoInputTest`, `media.VideoNetworkTest` |
| `Type not found : lime.system.ClipboardFormat` | 3 | `system.ClipboardFormatTest`, `ui.DesktopMisuseTest`, `ui.DragDropTest` |
| `Type not found : lime.ui.Menu` | 3 | `ui.InputEventTest`, `ui.MenuOpenCloseTest`, `ui.MenuTest` |
| `Type not found : lime.media.AudioInput` | 2 | `media.AudioInputOptionsTest`, `media.AudioInputTest` |
| `Type not found : lime.media.VideoColorMatrix` | 2 | `media.VideoConversionTest`, `media.VideoDecoderTest` |
| `Type not found : lime.media.VideoFrame` | 2 | `media.VideoFrameTest`, `media.VideoSourceEventTest` |
| `Class<lime.system.Sensor> has no field sensorByID` | 1 | `system.SensorTest` |
| `Class<lime.system.System> has no field __getTimer` | 1 | `system.TimerTest` |
| `Class<lime.system.System> has no field getFreeSpace` | 1 | `system.FileSystemInfoTest` |
| `Class<lime.system.System> has no field moveToTrash` | 1 | `system.TrashTest` |
| `Type not found : lime._internal.backend.native.NativeCFFI` | 1 | `ui.GamepadTest` |
| `Type not found : lime._internal.text.AndroidFontList` | 1 | `text.AndroidFontListTest` |
| `Type not found : lime.app.BusyWaitMode` | 1 | `app.FrameOptionsTest` |
| `Type not found : lime.media.AudioOutputDevice` | 1 | `media.AudioOutputDeviceTest` |
| `Type not found : lime.media.CameraInput` | 1 | `media.CameraInputTest` |
| `Type not found : lime.media.VideoClockMode` | 1 | `media.VideoSourceTest` |
| `Type not found : lime.net.IPVersion` | 1 | `net.NetworkInterfaceTest` |
| `Type not found : lime.net.LocalServer` | 1 | `net.LocalSocketTest` |
| `Type not found : lime.net.WebSocket` | 1 | `net.WebSocketTest` |
| `Type not found : lime.system.Geolocation` | 1 | `system.GeolocationTest` |
| `Type not found : lime.system.SecureStorage` | 1 | `system.SecureStorageTest` |
| `Type not found : lime.system.StorageVolume` | 1 | `system.StorageVolumeTest` |
| `Type not found : lime.ui.DockIcon` | 1 | `ui.PlatformFallbackTest` |
| `Type not found : lime.ui.FocusDirection` | 1 | `ui.WebViewTest` |
| `Type not found : lime.ui.TrayIcon` | 1 | `ui.TrayIconTest` |
| `Type not found : lime.ui.WindowAppearance` | 1 | `ui.WindowTest` |
| `Type not found : lime.ui.WindowEdge` | 1 | `ui.WindowOrderTest` |
| `Type not found : lime.ui.WindowHandleType` | 1 | `ui.WindowCompositorTest` |
| `lime.media.AudioBuffer has no field readSamples` | 1 | `media.AudioBufferReadSamplesTest` |
| `lime.system.BackgroundWorker has no field __update` | 1 | `system.BackgroundWorkerTest` |
| `lime.system.ThreadPool has no field idleTimeout` | 1 | `system.ThreadPoolTest` |
