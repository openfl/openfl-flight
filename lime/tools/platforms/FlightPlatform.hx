import haxe.Json;
import haxe.Template;
import hxp.Haxelib;
import hxp.Log;
import hxp.Path;
import hxp.System;
import lime.tools.AssetHelper;
import lime.tools.AssetType;
import lime.tools.ConfigHelper;
import lime.tools.HTML5Helper;
import lime.tools.HashlinkHelper;
import lime.tools.HXProject;
import lime.tools.Platform;
import lime.tools.PlatformTarget;
import sys.FileSystem;
import sys.io.File;

class FlightPlatform extends PlatformTarget
{
	static inline final nativeLibrary = "libflight_ffi.so";
	static final replacedDefines = [
		"lime-canvas", "lime-dom", "lime-webgl", "lime-howlerjs", "howlerjs", "lime-cffi", "lime-opengl",
		"lime-openal", "lime-openalsoft", "lime-vorbis", "lime-curl", "lime-cairo", "lime-harfbuzz", "lime-webview",
		"lime-vulkan"
	];

	final root:String;
	final haxeDirectory:String;
	final bin:String;
	var resolvedSdk:Null<String>;
	final runtime:String;
	final executable:String;
	final stockOpenFL:Bool;
	final usesOpenFL:Bool;

	public function new(command:String, project:HXProject, flags:Map<String, String>)
	{
		super(command, project, flags);
		// The launcher names lime-flight's root; started any other way (stock's launcher or --haxelib-lime=), the
		// tools find it as Lime's own platforms find Lime, through the lime haxelib
		final launched = Sys.getEnv("LIME_FLIGHT_ROOT");
		root = FileSystem.fullPath(launched != null && launched != "" ? launched : Haxelib.getPath(new Haxelib("lime"), true));
		runtime = project.target == Platform.HTML5 ? "web" : flags.exists("hl") ? "hl" : "cpp";
		// As Lime's LinuxPlatform: Haxe's default HashLink version may be newer than the HashLink the build ships, so
		// without HL_PATH the application targets that one's version (HashlinkHelper.BUNDLED_HL_VER, which
		// host/native/hashlink is)
		if (runtime == "hl" && project.haxedefs.get("hl-ver") == null && project.defines.get("HL_PATH") == null)
			project.haxedefs.set("hl-ver", HashlinkHelper.BUNDLED_HL_VER);
		applyWindowDefaults(runtime == "web");
		final outputTarget = runtime == "web" ? "html5" : runtime == "hl" ? "hl" : "linux";
		targetDirectory = Path.combine(FileSystem.absolutePath(project.app.path ?? "bin"), outputTarget);
		haxeDirectory = Path.combine(targetDirectory, "haxe");
		bin = Path.combine(targetDirectory, "bin");
		executable = outputPath(bin, project.app.file);
		usesOpenFL = Lambda.exists(project.haxelibs, library -> library.name == "openfl");
		stockOpenFL = usesOpenFL && {
			final library = Haxelib.getPath(new Haxelib("openfl"), true);
			final marker = "openfl/_internal/Html5Esm.hx";
			!FileSystem.exists(Path.combine(library, marker)) && !FileSystem.exists(Path.combine(library, "src/" + marker));
		};
	}

	// Lime 8.3.2 fills unset window fields from these defaults on every platform; HTML5Platform's zero size
	// fills the page. Stock OpenFL's Stage takes its logical size, colour and scale mode from them: a missing
	// size breaks stageWidth, a missing background gives a black stage and a missing `resizable` selects
	// SHOW_ALL. The desktop size keeps its existing fallbacks.
	function applyWindowDefaults(web:Bool):Void
	{
		// The title and parameters keep their existing fallbacks (meta.title, host parameters).
		final defaults:Dynamic = {
			background: 0xFFFFFF, fps: 60, hardware: true, resizable: true, borderless: false,
			vsync: false, fullscreen: false, allowHighDPI: true, alwaysOnTop: false, antialiasing: 0, depthBuffer: true,
			stencilBuffer: true, colorDepth: 32, maximized: false, minimized: false, hidden: false
		};
		if (web)
		{
			defaults.width = 0;
			defaults.height = 0;
		}
		for (window in project.windows)
		{
			for (field in Reflect.fields(defaults))
			{
				if (Reflect.field(window, field) == null) Reflect.setField(window, field, Reflect.field(defaults, field));
			}
		}
	}

	override function update():Void
	{
		System.mkdir(haxeDirectory);
		System.mkdir(bin);
		final assetPaths:Map<String, Map<String, String>> = new Map();
		// Assets embedded on a native build, as Lime's ManifestResources embeds them: a class each, compiled into the
		// application, and no file beside it (Lime's desktop and cpp targets)
		final embedded:Array<Dynamic> = [];
		for (asset in project.assets)
		{
			if (asset.type == AssetType.TEMPLATE) continue;
			if (runtime != "web" && asset.embed == true)
			{
				final source = StringTools.replace(FileSystem.fullPath(asset.sourcePath), "\\", "/");
				embedded.push({flatName: asset.flatName, sourcePath: StringTools.replace(source, '"', '\\"'), type: Std.string(asset.type).toLowerCase()});
				continue;
			}
			final target = outputPath(bin, asset.targetPath);
			System.mkdir(Path.directory(target));
			if (runtime != "web" && target == Path.combine(bin, nativeLibrary))
			{
				// The SDK runtime may already share an inode with this output.
				if (asset.sourcePath != "") stageRuntimeFile(asset.sourcePath, target);
			}
			else
			{
				AssetHelper.copyAssetIfNewer(asset, target);
			}
			if (runtime != "web" || asset.type == AssetType.FONT)
			{
				final library = asset.library ?? "default";
				if (!assetPaths.exists(library)) assetPaths.set(library, new Map());
				assetPaths.get(library).set(asset.id, asset.targetPath);
			}
		}

		final names = ["default"];
		final preload = ["default"];
		for (library in project.libraries)
		{
			if (library.name == "default") continue;
			names.push(library.name);
			if (library.preload == true) preload.push(library.name);
		}

		var hxml = flags(true);
		for (name in names)
		{
			final path = outputPath(haxeDirectory, name + ".json");
			final manifest = AssetHelper.createManifest(project, name);
			final copiedAssets = assetPaths.get(name);
			{
				for (entry in manifest.assets)
				{
					final relative = copiedAssets == null ? null : copiedAssets.get(entry.id);
					// A font not embedded is read from its copied file; an embedded asset keeps its class and no path, as on
					// Lime, so Assets.getPath gives null for it. openfl-flight, which does not build Lime's classes, reads its
					// bytes from the resource the class's embed macro registers.
					if (runtime != "web" && relative == null && entry.className != null && entry.path == null)
						entry.resource = embeddedResource(entry.type, entry.className);
					if (relative != null && entry.type == "FONT")
					{
						entry.path = StringTools.replace(relative, "\\", "/");
						Reflect.deleteField(entry, "className");
					}
				}
			}
			File.saveContent(path, manifest.serialize());
			hxml += '\n-resource "${path}@flight-manifest-${name}"';
		}
		final coupled = usesOpenFL;
		write("ManifestResources.hx", {libraries: Json.stringify(names), preload: Json.stringify(preload), coupled: coupled,
			stockOpenFL: stockOpenFL,
			embedded: embedded.length > 0 ? embedded : null});
		final attributes:Dynamic = if (coupled)
		{
			final window = project.window;
			{
				width: window.width, height: window.height, title: project.meta.title,
				resizable: window.resizable, allowHighDPI: window.allowHighDPI,
				frameRate: window.fps, background: window.background, fullscreen: window.fullscreen,
				context: {background: window.background, hardware: window.hardware, vsync: window.vsync,
					antialiasing: window.antialiasing, colorDepth: window.colorDepth, depth: window.depthBuffer, stencil: window.stencilBuffer}
			};
		}
		else
		{
			[for (window in project.windows) {
				width: window.width, height: window.height, title: window.title ?? project.meta.title,
				x: window.x == null ? null : Std.int(window.x), y: window.y == null ? null : Std.int(window.y),
				resizable: window.resizable, allowHighDPI: window.allowHighDPI, frameRate: window.fps,
				fullscreen: window.fullscreen, borderless: window.borderless, hidden: window.hidden,
				maximized: window.maximized, minimized: window.minimized, alwaysOnTop: window.alwaysOnTop, parameters: window.parameters,
				context: {background: window.background, hardware: window.hardware, vsync: window.vsync,
					antialiasing: window.antialiasing, colorDepth: window.colorDepth, depth: window.depthBuffer, stencil: window.stencilBuffer}
			}];
		};
		final metadata = [
			{key: '"name"', value: Json.stringify(project.meta.title ?? project.app.file)},
			{key: '"file"', value: Json.stringify(project.app.file)},
			{key: '"company"', value: Json.stringify(project.meta.company ?? "")},
			{key: '"packageName"', value: Json.stringify(project.meta.packageName ?? "")},
			{key: '"version"', value: Json.stringify(project.meta.version ?? "")}
		];
		write("ApplicationEntry.hx", {entry: Json.stringify(project.app.main), coupled: coupled});
		write("ApplicationMain.hx", {
			attributes: Json.stringify(Json.stringify(attributes)),
			metadata: metadata,
			coupled: coupled,
			stockOpenFL: stockOpenFL
		});
		File.saveContent(Path.combine(haxeDirectory, buildType + ".hxml"), hxml + "\n");
		// The page is an update file, as Lime's HTML5Platform writes index.html from its template here: it carries the
		// project's title, and a build with -noupdate keeps the one an earlier update wrote
		if (runtime == "web") File.saveContent(Path.combine(bin, "index.html"), page());
	}

	// The Flight web host's page, with the project's title and the layout Lime's HTML5 template gives the stage
	function page():String
	{
		// Lime's HTML5 template puts the stage in a black element when the window has a background colour, so
		// pixels the stage leaves transparent (a SUBTRACT blend, an alpha context) show black, not the page.
		final backing = project.windows.length > 0 && project.windows[0].background != null ? " background: #000000;" : "";
		final title = StringTools.htmlEscape(project.meta.title ?? project.app.file ?? "");
		return '<!doctype html>\n<meta charset="utf-8">\n<title>$title</title>\n'
			+ '<style>html, body { margin: 0; padding: 0; height: 100%; overflow: hidden; } canvas { display: block;$backing }</style>\n'
			+ '<body><script type="module" src="./app.mjs"></script></body>\n';
	}

	/**
		The Flight package the application compiles against. The browser takes the registered flight haxelib, the
		flight-hx clone itself. A native build takes Flight's desktop package from flighthost
		(host/scripts/flight-native.mjs), which builds it once from that clone and caches it: -Dflight_native=<dir>
		names a prebuilt package instead, as does a flight haxelib registered to a desktop package.
	**/
	function sdk():String
	{
		if (resolvedSdk != null) return resolvedSdk;
		final library = Haxelib.getPath(new Haxelib("flight"), true);
		final flight = FileSystem.exists(Path.combine(library, "haxelib.json")) ? library : Path.directory(library);
		if (runtime == "web") return resolvedSdk = flight;
		final prebuilt = project.haxedefs.get("flight_native") ?? project.defines.get("flight_native");
		final arguments = [Path.combine(hostRoot(), "scripts/flight-native.mjs")];
		if (runtime == "hl") arguments.push("--hashlink");
		if (prebuilt != null && prebuilt != "" && prebuilt != "1") { arguments.push("--prebuilt"); arguments.push(FileSystem.absolutePath(prebuilt)); }
		else if (isDesktopPackage(flight)) { arguments.push("--prebuilt"); arguments.push(flight); }
		else { arguments.push("--flight"); arguments.push(flight); }
		if (System.dryRun) return resolvedSdk = flight;
		// The build's progress goes straight to the terminal; the package directory comes back through a file
		final answer = Path.combine(targetDirectory, "flight-native.txt");
		System.mkdir(targetDirectory);
		arguments.push("--answer"); arguments.push(answer);
		if (Sys.command("node", arguments) != 0 || !FileSystem.exists(answer))
			Log.error("Flight's desktop package is not available (host/scripts/flight-native.mjs)");
		final directory = StringTools.trim(File.getContent(answer));
		FileSystem.deleteFile(answer);
		return resolvedSdk = directory;
	}

	/**
		Before a native Linux project is read: resolves Flight's desktop package through flighthost (building it the first
		time) and overrides the flight haxelib's path with it, so the libraries' include.xml files and the build see the
		package with its binaries. -Dflight_native=<dir> names a prebuilt package. Commands that build nothing (display,
		clean) use the package only when one is already built.
	**/
	public static function prepareNativeFlight(command:String, target:Platform, targetFlags:Map<String, String>, defines:Map<String, Dynamic>):Void
	{
		if (target != Platform.LINUX || targetFlags.exists("neko") || Haxelib.pathOverrides.exists("flight")) return;
		final library = Haxelib.getPath(new Haxelib("flight"), false);
		if (library == null || library == "") return;
		final flight = FileSystem.exists(Path.combine(library, "haxelib.json")) ? library : Path.directory(library);
		if (isDesktopPackage(flight)) return;
		final arguments = [Path.combine(flighthostRoot(), "scripts/flight-native.mjs")];
		final prebuilt:Null<String> = defines.exists("flight_native") ? Std.string(defines.get("flight_native")) : null;
		if (prebuilt != null && prebuilt != "" && prebuilt != "1")
		{
			arguments.push("--prebuilt");
			arguments.push(FileSystem.absolutePath(prebuilt));
		}
		else
		{
			arguments.push("--flight");
			arguments.push(flight);
		}
		if (targetFlags.exists("hl")) arguments.push("--hashlink");
		if (command == "display" || command == "clean") arguments.push("--cached-only");
		final answer = Path.combine(Sys.getEnv("TMPDIR") ?? "/tmp", "lime-flight-native-" + Std.random(0x3FFFFFFF) + ".txt");
		arguments.push("--answer");
		arguments.push(answer);
		final code = Sys.command("node", arguments);
		final directory = FileSystem.exists(answer) ? StringTools.trim(File.getContent(answer)) : "";
		if (FileSystem.exists(answer)) FileSystem.deleteFile(answer);
		if (directory != "") Haxelib.pathOverrides.set("flight", directory);
		else if (code != 0 && command != "display" && command != "clean")
			Log.error("Flight's desktop package is not available (host/scripts/flight-native.mjs)");
	}

	/**
		lime rebuild linux (and lime rebuild hl): builds Flight's desktop package again from the registered flight-hx
		clone, as Lime's rebuilds its native library, with the HashLink adapter where HashLink's headers are found
	**/
	public static function rebuildNativeFlight(hashLink:Bool):Void
	{
		final library = Haxelib.getPath(new Haxelib("flight"), false);
		if (library == null || library == "") Log.error("Register the flight-hx clone with haxelib dev flight <flight-hx clone>");
		final flight = FileSystem.exists(Path.combine(library, "haxelib.json")) ? library : Path.directory(library);
		if (isDesktopPackage(flight))
		{
			Log.info("The registered flight is a prebuilt Flight desktop package; there is nothing to rebuild.");
			return;
		}
		final arguments = [Path.combine(flighthostRoot(), "scripts/flight-native.mjs"), "--rebuild", "--flight", flight];
		if (hashLink) arguments.push("--hashlink");
		final answer = Path.combine(Sys.getEnv("TMPDIR") ?? "/tmp", "lime-flight-native-" + Std.random(0x3FFFFFFF) + ".txt");
		arguments.push("--answer");
		arguments.push(answer);
		final code = Sys.command("node", arguments);
		if (FileSystem.exists(answer)) FileSystem.deleteFile(answer);
		if (code != 0) Log.error("Rebuilding Flight's desktop package failed (host/scripts/flight-native.mjs)");
	}

	// flighthost: the host/ library beside lime/ in the openfl-flight repository, otherwise the flighthost haxelib
	static function flighthostRoot():String
	{
		final limeRoot = Sys.getEnv("LIME_FLIGHT_ROOT") ?? Haxelib.getPath(new Haxelib("lime"), true);
		final sibling = Path.combine(Path.directory(limeRoot), "host");
		return FileSystem.exists(Path.combine(sibling, "haxelib.json")) ? sibling : Haxelib.getPath(new Haxelib("flighthost"), true);
	}

	static function isDesktopPackage(directory:String):Bool
	{
		final provenance = Path.combine(directory, "generated/externs/provenance.json");
		return FileSystem.exists(provenance) && File.getContent(provenance).indexOf("FLIGHT_HOST_WINIT") >= 0;
	}

	// The flighthost library holds the app build tooling: the host/ library beside lime/ in the
	// openfl-flight repository, otherwise the installed flighthost haxelib.
	function hostRoot():String
	{
		final sibling = Path.combine(Path.directory(root), "host");
		if (FileSystem.exists(Path.combine(sibling, "haxelib.json"))) return sibling;
		return Haxelib.getPath(new Haxelib("flighthost"), true);
	}

	override function display():Void
	{
		Sys.println(flags());
	}

	override function build():Void
	{
		final script = Path.combine(hostRoot(), "scripts/build-flight-app.mjs");
		final hxml = Path.combine(haxeDirectory, buildType + ".hxml");
		final output = runtime == "web" ? bin : Path.combine(targetDirectory, "obj");
		// Stock OpenFL builds through the lime frontend on every runtime; Lime alone does on the web, and natively still
		// takes the openfl frontend's desktop setup
		final frontend = stockOpenFL || (runtime == "web" && !usesOpenFL) ? "lime" : "openfl";
		// The build script writes a page of its own; the one update wrote (or, with -noupdate, an earlier update) stays
		final index = Path.combine(bin, "index.html");
		final updated = runtime == "web" && FileSystem.exists(index) ? File.getContent(index) : null;
		// Through System.runCommand, as Lime's platforms run their compilers: it logs the command with -verbose,
		// leaves it out with -dryrun and fails the tools on an error
		System.runCommand("", "node", [script, runtime, sdk(), haxeDirectory, "ApplicationMain", output, "", hxml, frontend]);
		if (System.dryRun) return;
		if (runtime == "web")
		{
			File.saveContent(index, updated ?? page());
			return;
		}

		stageRuntimeFile(Path.combine(output, nativeLibrary), Path.combine(bin, nativeLibrary));
		// StageWebView's engine, which flighthost.WebViewEngine puts beside the output when web views are compiled in,
		// goes beside the application, as Lime 8.4's include.xml ships it; the client opens it from there
		final webViewEngine = Path.combine(output, "stagewebview-gtk.so");
		if (FileSystem.exists(webViewEngine)) File.copy(webViewEngine, Path.combine(bin, "stagewebview-gtk.so"));
		if (runtime == "hl")
		{
			for (name in FileSystem.readDirectory(output))
			{
				if (name == "flight.hdll") stageRuntimeFile(Path.combine(output, name), Path.combine(bin, name));
				else if (StringTools.endsWith(name, ".hdll")) File.copy(Path.combine(output, name), Path.combine(bin, name));
			}
			// As Lime's HashlinkHelper.copyHashlink: HashLink's runtime beside the application, its hl as the
			// executable, which runs hlboot.dat from the folder it starts in, and its libraries but sdl and openal
			copyHashLinkRuntime();
			File.copy(Path.combine(output, "app.hl"), Path.combine(bin, "hlboot.dat"));
		}
		else
		{
			final binary = executable + ".bin";
			// hxcpp names a Haxe -debug executable ApplicationMain-debug.
			File.copy(Path.combine(output, "ApplicationMain" + (project.debug ? "-debug" : "")), binary);
			final chmod = Sys.command("chmod", ["+x", binary]);
			if (chmod != 0) Sys.exit(chmod);
			File.copy(Path.combine(root, "tools/templates/launch-hxcpp.sh"), executable);
		}
		final chmod = Sys.command("chmod", ["+x", executable]);
		if (chmod != 0) Sys.exit(chmod);
	}

	/**
		HashLink's runtime: Lime's config value HL_PATH, a HashLink build, as in stock Lime, otherwise the one flighthost
		builds from host/native/hashlink once and caches (host/scripts/hashlink-runtime.mjs), as stock Lime ships the one
		it builds from its hashlink submodule
	**/
	function copyHashLinkRuntime():Void
	{
		var runtimeDirectory = ConfigHelper.getConfigValue("HL_PATH");
		if (runtimeDirectory == null)
		{
			final answer = Path.combine(targetDirectory, "hashlink-runtime.txt");
			final result = Sys.command("node", [Path.combine(hostRoot(), "scripts/hashlink-runtime.mjs"), "--answer", answer]);
			if (result != 0 || !FileSystem.exists(answer)) Log.error("HashLink's runtime is not available (host/scripts/hashlink-runtime.mjs)");
			runtimeDirectory = StringTools.trim(File.getContent(answer));
			FileSystem.deleteFile(answer);
		}
		System.copyFile(Path.combine(runtimeDirectory, "hl"), executable);
		System.copyFile(Path.combine(runtimeDirectory, "libhl.so"), Path.combine(bin, "libhl.so"));
		for (name in FileSystem.readDirectory(runtimeDirectory))
			if (Path.extension(name) == "hdll" && name != "sdl.hdll" && name != "openal.hdll")
				System.copyFile(Path.combine(runtimeDirectory, name), Path.combine(bin, name));
	}

	function stageRuntimeFile(source:String, destination:String):Void
	{
		final staging = Path.combine(hostRoot(), "scripts/stage-flight-runtime-file.mjs");
		final result = Sys.command("node", [staging, source, destination]);
		if (result != 0) Sys.exit(result);
	}

	override function run():Void
	{
		if (runtime == "web")
			HTML5Helper.launch(project, bin);
		else
		{
			// As Lime's LinuxPlatform runs the application: from its folder, with -verbose when the tools are verbose and
			// -livereload, through System.runCommand, which logs the command, keeps to -dryrun and fails on an error
			final arguments = additionalArguments.copy();
			if (Log.verbose) arguments.push("-verbose");
			System.runCommand(bin, "./" + Path.withoutDirectory(executable), arguments.concat(["-livereload"]));
		}
	}

	function flags(build:Bool = false):String
	{
		final context = project.templateContext;
		final lines:Array<String> = context.HAXE_FLAGS.split("\n");
		final compileCpp = build && runtime == "cpp";
		// As real Lime's include.xml, native builds define native (which stock OpenFL's native paths test), lime-cffi
		// and lime-opengl; lime-flight serves the
		// CFFI-guarded paths from Flight. FlightPlatform builds only Linux and HTML5 (CommandLineTools), so a
		// native build here is always a desktop one; mobile and wasm would take lime-opengles, as FlightDefines does. A native
		// C-library define is turned on in the change that vendors its library, and only then (review ruling, 2026-12-19):
		// lime-curl (curl, Mbed TLS and zlib-ng in host/native/thirdparty), and lime-cairo and lime-harfbuzz (Cairo,
		// pixman, FreeType and HarfBuzz there, linked as Lime links them with LIME_FREETYPE), and lime-vorbis (libvorbis
		// and libogg at Lime's pins in host/native/vorbis, behind lime.media.vorbis.VorbisFile) where the Flight package
		// builds desktop audio, which that binding is part of. lime-openal stays out (review ruling, 2026-12-22).
		final kept = runtime == "web" ? ["lime-html5", "lime-threads"]
			: ["native", "lime-native", "lime-threads", "lime-threads-deque", "lime-cffi", "lime-opengl", "lime-curl", "lime-cairo",
				"lime-harfbuzz"];
		// lime-webview, as Lime 8.4's include.xml defines it for native builds unless no-webview or lime-no-webview is
		// set: StageWebView's client is vendored in host/native/thirdparty/stagewebview, with its pinned engine
		if (runtime != "web" && !project.defines.exists("no-webview") && !project.defines.exists("lime-no-webview")
			&& !project.haxedefs.exists("no-webview") && !project.haxedefs.exists("lime-no-webview"))
			kept.push("lime-webview");
		// lime-vulkan, as Lime 8.4's include.xml defines it: for hxcpp on Linux, and for any native build with the
		// vulkan define, unless no-vulkan or lime-no-vulkan is set. Lime's Vulkan code is carried in host/native/vulkan
		// (flighthost.VulkanNatives), over the Vulkan loader the system has, which it opens at run time as SDL does
		final defined = name -> project.defines.exists(name) || project.haxedefs.exists(name);
		if (runtime != "web" && (runtime == "cpp" || defined("vulkan")) && !defined("no-vulkan") && !defined("lime-no-vulkan"))
			kept.push("lime-vulkan");
		// Every Flight desktop package flighthost builds carries the Vorbis binding (openfl_desktop_audio)
		if (runtime != "web") kept.push("lime-vorbis");
		if (stockOpenFL)
		{
			kept.push("lime-stock-openfl");
			if (runtime == "web") kept.push("howlerjs");
		}
		if (!compileCpp) kept.push("no-compilation");
		final result = lines.filter(line -> {
			if (line == "--macro openfl.utils._internal.ExtraParamsMacro.include()"
				|| line == "--macro openfl._internal.Html5EsmConsumer.configure()"
				|| line == "--macro flight_hx.Package.configure()") return false;
			if (!StringTools.startsWith(line, "-D ")) return true;
			final name = line.substr(3).split("=")[0];
			return !(compileCpp && name == "no-compilation") && !replacedDefines.contains(name);
		});
		for (define in kept)
		{
			final flag = "-D " + define;
			if (!result.contains(flag)) result.push(flag);
		}
		// Stock Lime's debug.hxml templates pass -debug; on hxcpp that enables HXCPP_CHECK_POINTER,
		// so a null access throws instead of terminating the process.
		if (build && project.debug && !result.contains("-debug")) result.push("-debug");
		return result.join("\n");
	}

	static function outputPath(directory:String, relative:String):String
	{
		final target = Path.normalize(Path.combine(directory, relative));
		if (!StringTools.startsWith(target, directory + "/"))
			throw 'Output path escapes project directory: ${relative}';
		return target;
	}

	// The Haxe resource lime-flight's embed macros register for a class ManifestResources declares (a module of
	// that name with no package): ImageMacros, FontMacro, and AssetsMacro's @:file embedding
	static function embeddedResource(type:String, className:String):String
	{
		return switch (type)
		{
			case "IMAGE": "lime.image:ManifestResources:" + className;
			case "FONT": "LIME_font_" + className;
			default: "__ASSET__:file_" + className;
		};
	}

	function write(filename:String, context:Dynamic):Void
	{
		final source = File.getContent(Path.combine(root, "tools/templates/" + filename));
		File.saveContent(Path.combine(haxeDirectory, filename), new Template(source).execute(context));
	}
}
