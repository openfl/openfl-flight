package harness;

@:build(harness.ScenarioRegistration.build())
class Scenarios {
	public static function all():Array<Scenario> {
		return [
			{
				name: "utils/assets",
				run: harness.scenarios.AssetScenario.run
			},
			{
				name: "utils/asset-manifest",
				run: harness.scenarios.AssetManifestScenario.run
			},
			{
				name: "utils/object-pool",
				run: harness.scenarios.ObjectPoolScenario.run
			},
			{
				name: "utils/binary-values",
				run: harness.scenarios.BinaryValueScenario.run
			},
			{
				name: "utils/core",
				run: harness.scenarios.UtilsCoreScenario.run
			},
			{
				name: "utils/surface",
				run: harness.scenarios.UtilsSurfaceScenario.run
			},
			{
				name: "events/redispatch",
				run: harness.scenarios.EventRedispatchScenario.run
			},
			{
				name: "events/propagation",
				run: harness.scenarios.EventPropagationScenario.run
			},
			{
				name: "events/reparented-propagation",
				run: harness.scenarios.EventPropagationScenario.runReparented
			},
			{
				name: "events/reparent-during-dispatch",
				run: harness.scenarios.EventPropagationScenario.runReparentDuringDispatch
			},
			{
				name: "events/advanced",
				run: harness.scenarios.EventAdvancedScenario.run
			},
			{
				name: "events/clone-inventory",
				run: harness.scenarios.EventCloneInventoryScenario.run
			},
			{
				name: "integration/display-events",
				run: harness.scenarios.DisplayEventsIntegrationScenario.run
			},
			{
				name: "integration/display-lifecycle-mutation",
				run: harness.scenarios.DisplayEventsIntegrationScenario.runLifecycleMutation
			},
			{
				name: "integration/display-geom",
				run: harness.scenarios.DisplayGeomIntegrationScenario.run
			},
			{
				name: "integration/filters-display",
				run: harness.scenarios.FiltersDisplayIntegrationScenario.run
			},
			{
				name: "integration/xpkg",
				run: harness.scenarios.XPackageScenario.run
			},
			{
				name: "geom/point",
				run: harness.scenarios.PointScenario.run
			},
			{
				name: "display/bounds",
				run: harness.scenarios.DisplayBoundsScenario.run
			},
			{
				name: "display/graphics-draw",
				run: harness.scenarios.GraphicsDrawScenario.run
			},
			{
				name: "display/graphics-values",
				run: harness.scenarios.GraphicsValuesScenario.run
			},
			{
				name: "display/graphics-data",
				run: harness.scenarios.GraphicsDataScenario.run
			},
			{
				name: "display/graphics",
				run: harness.scenarios.GraphicsScenario.run
			},
			{
				name: "display/value-types",
				run: harness.scenarios.DisplayValueScenario.run
			},
			{
				name: "display/composition",
				run: harness.scenarios.DisplayCompositionScenario.run
			},
			{
				name: "display/rendering-composition",
				run: harness.scenarios.DisplayRenderingCompositionScenario.run
			},
			{
				name: "display/hit-test",
				run: harness.scenarios.DisplayHitTestScenario.run
			},
			{
				name: "display/transform",
				run: harness.scenarios.DisplayTransformScenario.run
			},
			{
				name: "geom/rectangle",
				run: harness.scenarios.RectangleScenario.run
			},
			{
				name: "geom/matrix",
				run: harness.scenarios.MatrixScenario.run
			},
			{
				name: "geom/vector3d",
				run: harness.scenarios.Vector3DScenario.run
			},
			{
				name: "geom/color-transform",
				run: harness.scenarios.ColorTransformScenario.run
			},
			{
				name: "geom/matrix3d",
				run: harness.scenarios.Matrix3DScenario.run
			},
			{
				name: "geom/matrix3d-inversion",
				run: harness.scenarios.Matrix3DScenario.runInversion
			},
			{
				name: "geom/perspective-projection",
				run: harness.scenarios.PerspectiveProjectionScenario.run
			},
			{
				name: "geom/utils3d",
				run: harness.scenarios.Utils3DScenario.run
			},
			{
				name: "display/screen-window",
				run: harness.scenarios.ScreenWindowScenario.run
			},
			{
				name: "display/shader-types",
				run: harness.scenarios.ShaderTypesScenario.run
			},
			{
				name: "display/shape-bitmap",
				run: harness.scenarios.ShapeBitmapScenario.run
			},
			{
				name: "display/loader",
				run: harness.scenarios.LoaderScenario.run
			},
			{
				name: "display/loader-info",
				run: harness.scenarios.LoaderInfoScenario.run
			},
			{
				name: "display/main-loader-info",
				run: harness.scenarios.MainLoaderInfoScenario.run
			},
			{
				name: "display/stage",
				run: harness.scenarios.StageScenario.run
			},
			{
				name: "display/stage-layout",
				run: harness.scenarios.StageScenario.runLayout
			},
			{
				name: "display/focus",
				run: harness.scenarios.StageScenario.runFocus
			},
			{
				name: "display/advanced",
				run: harness.scenarios.DisplayAdvancedScenario.run
			},
			{
				name: "display/render-invalidation",
				run: harness.scenarios.DisplayAdvancedScenario.runInvalidation
			},
			{
				name: "display3d/core",
				run: harness.scenarios.Display3DScenario.run,
				runAsync: harness.scenarios.Display3DScenario.runAsync
			},
			{
				name: "display3d/eager-slots",
				run: harness.scenarios.Display3DScenario.runEagerSlots
			},
			{
				name: "display/movie-clip",
				run: harness.scenarios.MovieClipScenario.run
			},
			{
				name: "display/timeline",
				run: harness.scenarios.TimelineScenario.run
			},
			{
				name: "display/tiles",
				run: harness.scenarios.TilesScenario.run
			},
			{
				name: "media/sound",
				run: harness.scenarios.SoundScenario.run
			},
			{
				name: "media/sound-state",
				run: harness.scenarios.SoundStateScenario.run
			},
			{
				name: "media/sound-lifecycle",
				run: harness.scenarios.SoundLifecycleScenario.run
			},
			{
				name: "media/video",
				run: harness.scenarios.VideoScenario.run
			},
			{
				name: "media/surface",
				run: harness.scenarios.MediaSurfaceScenario.run
			},
			{
				name: "errors/error",
				run: harness.scenarios.ErrorScenario.run
			},
			{
				name: "errors/subclasses",
				run: harness.scenarios.ErrorSubclassesScenario.run
			},
			{
				name: "events/event-basics",
				run: harness.scenarios.EventScenario.run
			},
			{
				name: "events/construction",
				run: harness.scenarios.EventConstructionScenario.run
			},
			{
				name: "events/dispatcher",
				run: harness.scenarios.EventDispatcherScenario.run
			},
			{
				name: "events/dispatcher-recovery",
				run: harness.scenarios.EventDispatcherScenario.runRecovery
			},
			{
				name: "events/dispatcher-capture",
				run: harness.scenarios.EventDispatcherCaptureScenario.run
			},
			{
				name: "events/event-subclass-construction",
				run: harness.scenarios.EventSubclassesScenario.run
			},
			{
				name: "events/public-surface",
				run: harness.scenarios.EventPublicSurfaceScenario.run
			},
			{
				name: "globalization/date-time-formatter",
				run: harness.scenarios.DateTimeFormatterScenario.run
			},
			{
				name: "globalization/locale-id",
				run: harness.scenarios.LocaleIDScenario.run
			},
			{
				name: "external/external-interface",
				run: harness.scenarios.ExternalInterfaceScenario.run
			},
			{
				name: "permissions/permission-status",
				run: harness.scenarios.PermissionStatusScenario.run
			},
			{
				name: "sensors/core",
				run: harness.scenarios.SensorScenario.run
			},
			{
				name: "profiler/telemetry",
				run: harness.scenarios.TelemetryScenario.run
			},
			{
				name: "security/certificate-status",
				run: harness.scenarios.CertificateStatusScenario.run
			},
			{
				name: "net/url-request",
				run: harness.scenarios.URLRequestScenario.run
			},
			{
				name: "net/url-loader-request",
				run: harness.scenarios.URLLoaderScenario.run
			},
			{
				name: "net/url-stream",
				run: harness.scenarios.URLStreamScenario.run
			},
			{
				name: "net/url-types",
				run: harness.scenarios.URLTypesScenario.run
			},
			{
				name: "filesystem/file",
				run: harness.scenarios.FileScenario.run
			},
			{
				name: "filesystem/file-stream",
				run: harness.scenarios.FileStreamScenario.run
			},
			{
				name: "net/file-reference",
				run: harness.scenarios.FileReferenceScenario.run
			},
			{
				name: "net/shared-object",
				run: harness.scenarios.SharedObjectScenario.run
			},
			{
				name: "net/socket-basics",
				run: harness.scenarios.SocketScenario.run
			},
			{
				name: "net/datagram-socket",
				run: harness.scenarios.DatagramSocketScenario.run
			},
			{
				name: "net/xml-socket",
				run: harness.scenarios.XMLSocketScenario.run
			},
			{
				name: "net/surface",
				run: harness.scenarios.NetSurfaceScenario.run
			},
			{
				name: "display/display-object",
				run: harness.scenarios.DisplayObjectScenario.run
			},
			{
				name: "display/interactive-object",
				run: harness.scenarios.InteractiveObjectScenario.run
			},
			{
				name: "display/sprite",
				run: harness.scenarios.SpriteScenario.run
			},
			{
				name: "display/simple-button",
				run: harness.scenarios.SimpleButtonScenario.run
			},
			{
				name: "display/property-edges",
				run: harness.scenarios.DisplayObjectPropertyEdgesScenario.run
			},
			{
				name: "display/container",
				run: harness.scenarios.DisplayContainerScenario.run
			},
			{
				name: "display/bitmap-data",
				run: harness.scenarios.BitmapDataScenario.run
			},
			{
				name: "filters/values",
				run: harness.scenarios.FilterValuesScenario.run
			},
			{
				name: "filters/properties",
				run: harness.scenarios.FilterScenario.run
			},
			{
				name: "filters/strength",
				run: harness.scenarios.FilterStrengthScenario.run
			},
			{
				name: "text/text-field",
				run: harness.scenarios.TextFieldScenario.run
			},
			{
				name: "text/text-field-focus",
				run: harness.scenarios.TextFieldScenario.runFocus
			},
			{
				name: "text/stage-text",
				run: harness.scenarios.StageTextScenario.run
			},
			{
				name: "text/static-text",
				run: harness.scenarios.StaticTextScenario.run
			},
			{
				name: "text/style-sheet",
				run: harness.scenarios.StyleSheetScenario.run
			},
			{
				name: "text/text-field-behavior",
				run: harness.scenarios.TextFieldBehaviorScenario.run
			},
			{
				name: "text/value-types",
				run: harness.scenarios.TextValuesScenario.run
			},
			{
				name: "text/text-format",
				run: harness.scenarios.TextFormatScenario.run
			},
			{
				name: "text/surface",
				run: harness.scenarios.TextSurfaceScenario.run
			},
			{
				name: "text/html",
				run: harness.scenarios.TextHTMLScenario.run
			},
			{
				name: "text/font-fallback",
				run: harness.scenarios.TextFontFallbackScenario.run
			},
			{
				name: "text/unmapped",
				run: harness.scenarios.TextUnmappedScenario.run
			},
			{
				name: "text/font-metadata",
				run: harness.scenarios.FontMetadataScenario.run
			},
			{
				name: "text/font-and-style",
				run: harness.scenarios.FontAndStyleScenario.run
			},
			{
				name: "geom/transform",
				run: harness.scenarios.TransformScenario.run
			},
			{
				name: "system/capability-defaults",
				run: harness.scenarios.CapabilitiesDefaultsScenario.run
			},
			{
				name: "system/capabilities",
				run: harness.scenarios.SystemScenario.run
			},
			{
				name: "desktop/native-window",
				run: harness.scenarios.DesktopScenario.run
			},
			{
				name: "desktop/native-application",
				run: harness.scenarios.NativeApplicationScenario.run
			},
			{
				name: "desktop/application-identity",
				run: harness.scenarios.NativeApplicationScenario.runIdentity
			},
			{
				name: "desktop/native-process",
				run: harness.scenarios.NativeProcessScenario.run
			},
			{
				name: "desktop/clipboard",
				run: harness.scenarios.ClipboardScenario.run
			},
			{
				name: "printing/print-job",
				run: harness.scenarios.PrintJobScenario.run
			},
			{
				name: "ui/defaults",
				run: harness.scenarios.UiDefaultsScenario.run
			},
			{
				name: "ui/keyboard",
				run: harness.scenarios.KeyboardScenario.run
			},
			{
				name: "ui/mouse",
				run: harness.scenarios.MouseScenario.run
			},
			{
				name: "ui/game-input",
				run: harness.scenarios.GameInputScenario.run
			},
			{
				name: "ui/multitouch",
				run: harness.scenarios.MultitouchScenario.run
			},
			{
				name: "utils/byte-array",
				run: harness.scenarios.ByteArrayScenario.run
			},
			#if !(harness_capture && eval)
			{
				name: "utils/byte-array-amf",
				run: harness.scenarios.ByteArrayScenario.runAMF
			},
			#end
			{
				name: "utils/byte-array-compression",
				run: harness.scenarios.ByteArrayScenario.runCompression
			},
			#if (flight >= "0.6.0" || (lime && (lime_cffi || html5)))
			{
				name: "utils/byte-array-lzma",
				run: harness.scenarios.ByteArrayScenario.runLzma
			},
			#end
			{
				name: "utils/dictionary",
				run: harness.scenarios.DictionaryScenario.run
			},
			{
				name: "utils/timer",
				run: harness.scenarios.TimerScenario.run,
				runAsync: harness.scenarios.TimerScenario.runAsync
			}
		];
	}
}
