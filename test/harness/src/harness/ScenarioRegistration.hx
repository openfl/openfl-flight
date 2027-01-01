package harness;

#if macro
import haxe.macro.Context;
import haxe.macro.Expr;

/** Select registrations before scenario classes are typed, so unrelated packages stay unloaded. */
class ScenarioRegistration {
	public static function build():Array<Field> {
		var fields = Context.getBuildFields();
		var packages = selection("harness_package");
		var scenarios = selection("harness_scenario");
		for (field in fields) {
			if (field.name != "all") continue;
			switch (field.kind) {
				case FFun(fn):
					fn.expr = select(fn.expr, packages, scenarios);
				default:
					Context.fatalError("Scenario registration must be a function", field.pos);
			}
		}
		return fields;
	}

	private static function selection(define:String):Array<String> {
		var value = Context.definedValue(define);
		return value == null || value == "all" ? [] : value.split(",").map(StringTools.trim);
	}

	private static function group(name:String):String {
		// These geometry fixtures construct a Stage/Sprite and need the display port too.
		return switch (name) {
			case "geom/transform", "geom/perspective-projection": "geom-display";
			default: name.split("/")[0];
		}
	}

	private static function select(expr:Expr, packages:Array<String>, scenarios:Array<String>):Expr {
		return switch (expr.expr) {
			case EBlock(expressions):
				{expr: EBlock(expressions.map(function(item) return select(item, packages, scenarios))), pos: expr.pos};
			case EReturn(values):
				switch (values.expr) {
					case EArrayDecl(entries):
						var names = entries.map(nameOf);
						var groups = names.map(group);
						for (requested in packages) {
							if (groups.indexOf(requested) < 0)
								Context.fatalError('Unknown harness_package "$requested"', expr.pos);
						}
						for (requested in scenarios) {
							if (names.indexOf(requested) < 0)
								Context.fatalError('Unknown harness_scenario "$requested"', expr.pos);
						}
						var selected = entries.filter(function(entry) {
							var name = nameOf(entry);
							return (packages.length == 0 || packages.indexOf(group(name)) >= 0)
								&& (scenarios.length == 0 || scenarios.indexOf(name) >= 0);
						});
						if (selected.length == 0) Context.fatalError("Harness selection contains no scenarios", expr.pos);
						{expr: EReturn({expr: EArrayDecl(selected.map(markBlocked)), pos: values.pos}), pos: expr.pos};
					default:
						Context.fatalError("Scenario registration must return an array literal", expr.pos);
				}
			default:
				Context.fatalError("Unexpected scenario registration expression", expr.pos);
		}
	}

	// Keep blocked cases in the inventory and in the result. Their original
	// implementation is still typed on targets that supply the required API.
	private static function markBlocked(entry:Expr):Expr {
		if (!Context.defined("harness_compare")) return entry;

		var name = nameOf(entry);
		var reason = browserBlocker(name) ?? nativeBlocker(name);
		if (reason == null) return entry;
		return macro @:pos(entry.pos) {
			name: $v{name},
			blockedReason: $v{reason},
			run: function():Dynamic throw $v{reason}
		};
	}

	private static function browserBlocker(name:String):Null<String> {
		if (!(Context.defined("js") && Context.defined("flight_esm"))) return null;
		// Only scenarios built on a type stock OpenFL 9.6.0's HTML5 build does not have; the reasons are
		// test/harness/browser-blocked.json's, which the browser catalog checks
		return switch (name) {
			case "desktop/application-identity":
				"openfl.desktop.NativeApplication is sys-only in stock OpenFL 9.6.0 (desktop/NativeApplication.hx: #if (!flash && sys && (!flash_doc_gen || air_doc_gen))), so stock HTML5 has no application identity";
			case "desktop/native-application":
				"openfl.desktop.NativeApplication is sys-only in stock OpenFL 9.6.0 (desktop/NativeApplication.hx: #if (!flash && sys && (!flash_doc_gen || air_doc_gen)))";
			case "desktop/native-process":
				"openfl.desktop.NativeProcess is sys-only in stock OpenFL 9.6.0 (desktop/NativeProcess.hx: #if (haxe4 && !flash && sys && (!flash_doc_gen || air_doc_gen)))";
			case "desktop/native-window":
				"openfl.display.NativeWindow is sys-only in stock OpenFL 9.6.0 (display/NativeWindow.hx: #if (!flash && sys && (!flash_doc_gen || air_doc_gen)))";
			case "display/screen-window":
				"openfl.display.Screen and NativeApplication are sys-only in stock OpenFL 9.6.0 (display/Screen.hx, desktop/NativeApplication.hx: #if (!flash && sys && (!flash_doc_gen || air_doc_gen)))";
			case "filesystem/file":
				"openfl.filesystem.File is sys-only in stock OpenFL 9.6.0 (filesystem/File.hx: #if (!flash && sys && (!flash_doc_gen || air_doc_gen)))";
			case "filesystem/file-stream":
				"openfl.filesystem.FileStream is sys-only in stock OpenFL 9.6.0 (filesystem/FileStream.hx: #if (haxe4 && !flash && sys && (!flash_doc_gen || air_doc_gen)))";
			case "net/datagram-socket":
				"openfl.net.DatagramSocket is not in stock OpenFL 9.6.0's HTML5 build (net/DatagramSocket.hx: #if (!flash && !html5))";
			case "text/stage-text":
				"openfl.text.StageText is sys-only in stock OpenFL 9.6.0 (text/StageText.hx: #if (!flash && sys && (!flash_doc_gen || air_doc_gen)))";
			default:
				null;
		};
	}

	private static function nativeBlocker(name:String):Null<String> {
		if (!Context.defined("openfl_flight_native_host")) return null;
		return switch (name) {
			case "display/screen-window" if (!Context.defined("openfl_flight_desktop_screens")):
				"Requires the native display enumeration binding";
			case "filters/properties" | "filters/strength" if (!Context.defined("openfl_flight_desktop_filters")):
				"Requires the native desktop filter descriptors";
			case "geom/transform" if (!Context.defined("openfl_flight_desktop_bitmap_version")):
				"Requires native BitmapData cache inputs for the color composition probe";
			case "media/surface" if (!Context.defined("openfl_flight_desktop_video")):
				"Requires a native Video sampler";
			case "text/surface" if (!Context.defined("openfl_flight_desktop_text")):
				"Requires the pinned native text input adapter";
			case "ui/game-input" if (!Context.defined("openfl_flight_desktop_gamepad")):
				"Requires the desktop gamepad bindings";
			default:
				null;
		};
	}

	private static function nameOf(entry:Expr):String {
		switch (entry.expr) {
			case EObjectDecl(fields):
				for (field in fields) {
					if (field.field == "name") {
						switch (field.expr.expr) {
							case EConst(CString(value)): return value;
							default:
						}
					}
				}
			default:
		}
		return Context.fatalError("Scenario registration needs a literal name", entry.pos);
	}
}
#end
