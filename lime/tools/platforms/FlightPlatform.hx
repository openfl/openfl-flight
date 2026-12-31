import haxe.Json;
import haxe.Template;
import hxp.Haxelib;
import hxp.Log;
import hxp.Path;
import hxp.System;
import lime.tools.AssetHelper;
import lime.tools.AssetType;
import lime.utils.AssetManifest;
import lime.tools.ConfigHelper;
import lime.tools.HTML5Helper;
import lime.tools.HashlinkHelper;
import lime.tools.HXProject;
import lime.tools.Icon;
import lime.tools.IconHelper;
import lime.tools.Platform;
import lime.tools.PlatformTarget;
import sys.FileSystem;
import sys.io.File;

class FlightPlatform extends PlatformTarget
{
	static final replacedDefines = [
		"lime-canvas", "lime-dom", "lime-webgl", "lime-howlerjs", "howlerjs", "lime-cffi", "lime-opengl",
		"lime-openal", "lime-openalsoft", "lime-vorbis", "lime-curl", "lime-cairo", "lime-harfbuzz", "lime-webview",
		"lime-vulkan"
	];

	final root:String;
	final haxeDirectory:String;
	// Where assets go (contentDirectory) and where the executable and its libraries go (executableDirectory): the same
	// folder on Linux and Windows, and a bundle's Contents/Resources and Contents/MacOS on macOS, as Lime's MacPlatform
	final bin:String;
	final contentDirectory:String;
	final executableDirectory:String;
	// Flight's library under the name flight-hx gives it on the target (its include.xml)
	final nativeLibrary:String;
	var resolvedSdk:Null<String>;
	// Whether this update wrote a favicon for the page
	var favicon = false;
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
		// lime/native/hashlink is)
		if (runtime == "hl" && project.haxedefs.get("hl-ver") == null && project.defines.get("HL_PATH") == null)
			project.haxedefs.set("hl-ver", HashlinkHelper.BUNDLED_HL_VER);
		applyWindowDefaults(runtime == "web");
		// Flight's desktop package is built for the machine the tools run on, so a native build targets that machine
		if (runtime != "web" && project.target != System.hostPlatform)
			Log.error('lime-flight builds ${Std.string(project.target).toLowerCase()} applications on a ${Std.string(project.target).toLowerCase()} machine: Flight\'s library is built for the machine the tools run on');
		// The output folders Lime's LinuxPlatform, WindowsPlatform and MacPlatform use
		final outputTarget = runtime == "web" ? "html5" : runtime == "hl" ? "hl" : switch (project.target)
		{
			case WINDOWS: "windows";
			case MAC: "macos";
			default: "linux";
		};
		targetDirectory = Path.combine(FileSystem.absolutePath(project.app.path ?? "bin"), outputTarget);
		haxeDirectory = Path.combine(targetDirectory, "haxe");
		bin = Path.combine(targetDirectory, "bin");
		if (runtime != "web" && project.target == MAC)
		{
			final bundle = Path.combine(bin, project.app.file + ".app");
			contentDirectory = Path.combine(bundle, "Contents/Resources");
			executableDirectory = Path.combine(bundle, "Contents/MacOS");
		}
		else
		{
			contentDirectory = bin;
			executableDirectory = bin;
		}
		nativeLibrary = switch (project.target)
		{
			case WINDOWS: "flight_ffi.dll";
			case MAC: "libflight_ffi.dylib";
			default: "libflight_ffi.so";
		};
		executable = outputPath(executableDirectory, project.app.file + (runtime != "web" && project.target == WINDOWS ? ".exe" : ""));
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
		System.mkdir(contentDirectory);
		System.mkdir(executableDirectory);
		if (runtime != "web" && project.target == MAC) writeInfoPlist();
		writeIcons();
		final assetPaths:Map<String, Map<String, String>> = new Map();
		// Assets embedded on a native build, as Lime's ManifestResources embeds them: a class each, compiled into the
		// application, and no file beside it (Lime's desktop and cpp targets)
		final embedded:Array<Dynamic> = [];
		for (asset in project.assets)
		{
			if (asset.type == AssetType.TEMPLATE)
			{
				// As Lime's platforms (copyProjectAssets): a <template path> file is written into the output with the
				// template values filled in, never embedded or listed in a manifest
				if (asset.targetPath == null) continue;
				final target = outputPath(contentDirectory, asset.targetPath, bin);
				System.mkdir(Path.directory(target));
				AssetHelper.copyAsset(asset, target, project.templateContext);
				continue;
			}
			if (runtime != "web" && asset.embed == true)
			{
				final source = StringTools.replace(FileSystem.fullPath(asset.sourcePath), "\\", "/");
				embedded.push({flatName: asset.flatName, sourcePath: StringTools.replace(source, '"', '\\"'), type: Std.string(asset.type).toLowerCase()});
				continue;
			}
			// Within the output folder: flight-hx places Flight's dylib from a macOS bundle's Resources into ../MacOS
			final target = outputPath(contentDirectory, asset.targetPath, bin);
			System.mkdir(Path.directory(target));
			if (runtime != "web" && target == Path.combine(executableDirectory, nativeLibrary))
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
			final manifest = withoutRuntimeFiles(AssetHelper.createManifest(project, name));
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
		// As Lime's AssetHelper.processLibraries on a native target: each library with an asset that is not embedded also
		// has its manifest beside the application, in manifest/<library>.json, read from the content folder ("../"),
		// which AssetLibrary.fromFile can load
		if (runtime != "web")
		{
			for (name in names)
			{
				final library = [for (library in project.libraries) if (library.name == name) library][0];
				if (library != null && library.type != null) continue;
				final manifest = withoutRuntimeFiles(AssetHelper.createManifest(project, name == "default" ? null : name));
				var embed = manifest.assets.length == 0 || (library != null && library.embed == true);
				if (!embed)
				{
					embed = true;
					for (entry in manifest.assets)
					{
						if (!Reflect.hasField(entry, "className") || entry.className == null)
						{
							embed = false;
							break;
						}
					}
				}
				if (embed) continue;
				manifest.rootPath = "../";
				final target = outputPath(contentDirectory, "manifest/" + name + ".json", bin);
				System.mkdir(Path.directory(target));
				File.saveContent(target, manifest.serialize());
			}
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
			stockOpenFL: stockOpenFL,
			preloaderName: project.app.preloader ?? ""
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
		// Lime's HTML5 template links the favicon its platform writes
		final icon = favicon ? '<link rel="shortcut icon" type="image/png" href="./favicon.png">\n' : "";
		return '<!doctype html>\n<meta charset="utf-8">\n<title>$title</title>\n$icon'
			+ '<style>html, body { margin: 0; padding: 0; height: 100%; overflow: hidden; } canvas { display: block;$backing }</style>\n'
			+ '<body><script type="module" src="./app.mjs"></script></body>\n';
	}

	/**
		The Flight package the application compiles against. The browser takes the registered flight haxelib (the flight
		0.8.0 release or a flight-hx clone at its tag). A native build takes Flight's desktop package from lime-flight's tools
		(lime/tools/flight/flight-native.mjs), which builds it once from flight-hx (flight-producer.mjs) and caches it: -Dflight_native=<dir>
		names a prebuilt package instead, as does a flight haxelib registered to a desktop package.
	**/
	function sdk():String
	{
		if (resolvedSdk != null) return resolvedSdk;
		final library = Haxelib.getPath(new Haxelib("flight"), true);
		final flight = FileSystem.exists(Path.combine(library, "haxelib.json")) ? library : Path.directory(library);
		if (runtime == "web") return resolvedSdk = flight;
		final prebuilt = project.haxedefs.get("flight_native") ?? project.defines.get("flight_native");
		final arguments = [flightScript("flight-native.mjs")];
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
			Log.error("Flight's desktop package is not available (lime/tools/flight/flight-native.mjs)");
		final directory = StringTools.trim(File.getContent(answer));
		FileSystem.deleteFile(answer);
		return resolvedSdk = directory;
	}

	/**
		Before a native Linux project is read: resolves Flight's desktop package through lime-flight's tools (building it the first
		time) and passes it as -Dflight_native=<dir>, which flight-hx's include.xml reads for the binaries while the registered
		flight haxelib keeps supplying the externs and header (identical to the package's own from flight-hx 0.8.0).
		A -Dflight_native=<dir> the user passes names a prebuilt package. Commands that build nothing (display, clean) use the
		package only when one is already built.
	**/
	public static function prepareNativeFlight(command:String, target:Platform, targetFlags:Map<String, String>, defines:Map<String, Dynamic>):Void
	{
		if (!(target == Platform.LINUX || target == Platform.WINDOWS || target == Platform.MAC) || targetFlags.exists("neko")) return;
		final library = Haxelib.getPath(new Haxelib("flight"), false);
		if (library == null || library == "") return;
		final flight = FileSystem.exists(Path.combine(library, "haxelib.json")) ? library : Path.directory(library);
		if (isDesktopPackage(flight)) return;
		final arguments = [flightScript("flight-native.mjs")];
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
		if (directory != "") defines.set("flight_native", directory);
		else if (code != 0 && command != "display" && command != "clean")
			Log.error("Flight's desktop package is not available (lime/tools/flight/flight-native.mjs)");
	}

	/**
		lime rebuild linux (and lime rebuild hl): builds Flight's desktop package again from flight-hx (the registered
		clone, or lime-flight's copy for the flight release), as Lime's rebuilds its native library, with the HashLink adapter where HashLink's headers are found
	**/
	public static function rebuildNativeFlight(hashLink:Bool):Void
	{
		final library = Haxelib.getPath(new Haxelib("flight"), false);
		if (library == null || library == "") Log.error("Install Flight's bindings with haxelib install flight 0.8.0 (or register a flight-hx clone at its 0.8.0 tag with haxelib dev flight <clone>)");
		final flight = FileSystem.exists(Path.combine(library, "haxelib.json")) ? library : Path.directory(library);
		if (isDesktopPackage(flight))
		{
			Log.info("The registered flight is a prebuilt Flight desktop package; there is nothing to rebuild.");
			return;
		}
		final arguments = [flightScript("flight-native.mjs"), "--rebuild", "--flight", flight];
		if (hashLink) arguments.push("--hashlink");
		final answer = Path.combine(Sys.getEnv("TMPDIR") ?? "/tmp", "lime-flight-native-" + Std.random(0x3FFFFFFF) + ".txt");
		arguments.push("--answer");
		arguments.push(answer);
		final code = Sys.command("node", arguments);
		if (FileSystem.exists(answer)) FileSystem.deleteFile(answer);
		if (code != 0) Log.error("Rebuilding Flight's desktop package failed (lime/tools/flight/flight-native.mjs)");
	}

	// A script of lime-flight's tools for Flight's package, HashLink and app builds (lime/tools/flight)
	static function flightScript(name:String):String
	{
		final limeRoot = Sys.getEnv("LIME_FLIGHT_ROOT") ?? Haxelib.getPath(new Haxelib("lime"), true);
		return Path.combine(Path.combine(limeRoot, "tools/flight"), name);
	}

	static function isDesktopPackage(directory:String):Bool
	{
		final provenance = Path.combine(directory, "generated/externs/provenance.json");
		// From flight-hx 0.8.0 the clone's own provenance lists the full desktop feature set too; only lime-flight's
		// composed package records the openfl-desktop patch it is built with.
		return FileSystem.exists(provenance) && File.getContent(provenance).indexOf("patches/flight/openfl-desktop.patch") >= 0;
	}

	override function display():Void
	{
		Sys.println(flags());
	}

	override function build():Void
	{
		final script = flightScript("build-flight-app.mjs");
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

		stageRuntimeFile(Path.combine(output, nativeLibrary), Path.combine(executableDirectory, nativeLibrary));
		// StageWebView's engine, which lime._internal.flight.WebViewEngine puts beside the output when web views are compiled in,
		// goes beside the application, as Lime 8.4's include.xml ships it; the client opens it from there
		final webViewEngine = Path.combine(output, "stagewebview-gtk.so");
		if (FileSystem.exists(webViewEngine)) File.copy(webViewEngine, Path.combine(executableDirectory, "stagewebview-gtk.so"));
		if (runtime == "hl")
		{
			for (name in FileSystem.readDirectory(output))
			{
				if (name == "flight.hdll") stageRuntimeFile(Path.combine(output, name), Path.combine(executableDirectory, name));
				else if (StringTools.endsWith(name, ".hdll")) File.copy(Path.combine(output, name), Path.combine(executableDirectory, name));
			}
			// As Lime's HashlinkHelper.copyHashlink: HashLink's runtime beside the application, its hl as the
			// executable, which runs hlboot.dat from the folder it starts in, and its libraries but sdl and openal
			copyHashLinkRuntime();
			File.copy(Path.combine(output, "app.hl"), Path.combine(executableDirectory, "hlboot.dat"));
		}
		else if (project.target == WINDOWS)
		{
			// Windows finds Flight's DLL beside the executable, so hxcpp's executable is the application itself
			File.copy(Path.combine(output, "ApplicationMain" + (project.debug ? "-debug" : "") + ".exe"), executable);
		}
		else
		{
			final binary = executable + ".bin";
			// hxcpp names a Haxe -debug executable ApplicationMain-debug.
			File.copy(Path.combine(output, "ApplicationMain" + (project.debug ? "-debug" : "")), binary);
			final chmod = Sys.command("chmod", ["+x", binary]);
			if (chmod != 0) Sys.exit(chmod);
			// The launcher puts the executable's folder on the library path (LD_LIBRARY_PATH, or DYLD_LIBRARY_PATH in a
			// macOS bundle's Contents/MacOS), where Flight's library is
			File.copy(Path.combine(root, "tools/templates/" + (project.target == MAC ? "launch-hxcpp-mac.sh" : "launch-hxcpp.sh")), executable);
		}
		if (project.target != WINDOWS)
		{
			final chmod = Sys.command("chmod", ["+x", executable]);
			if (chmod != 0) Sys.exit(chmod);
		}
	}

	// A macOS bundle's Info.plist with the fields Lime's MacPlatform template fills from the project
	/**
		The icons Lime's platforms write, from the project's icons or Lime's default (templates/default/icon.svg): the
		HTML5 favicon (192), Linux's icon.png beside the application (256), the Windows icon (obj/ApplicationMain.ico,
		which stock Lime embeds in the executable) and the macOS bundle's icon.icns. lime-flight's tools make them
		without a native library: PNG icons and Lime's default in pure Haxe, a custom SVG with lime-flight's image tool.
		An html5 build never starts a native build for an icon: with no Flight desktop package cached yet, a custom
		SVG gives no favicon and a notice.
	**/
	function writeIcons():Void
	{
		var icons = project.icons;
		if (!IconHelper.hasIcons(icons)) icons = [new Icon(System.findTemplate(project.templatePaths, "default/icon.svg"))];
		if (runtime == "web")
		{
			Sys.putEnv("LIME_FLIGHT_IMAGE_TOOL_CACHED_ONLY", "1");
			favicon = IconHelper.createIcon(icons, 192, 192, Path.combine(bin, "favicon.png"));
			Sys.putEnv("LIME_FLIGHT_IMAGE_TOOL_CACHED_ONLY", "0");
			return;
		}
		switch (project.target)
		{
			case LINUX:
				IconHelper.createIcon(icons, 256, 256, Path.combine(executableDirectory, "icon.png"));
			case WINDOWS:
				System.mkdir(Path.combine(targetDirectory, "obj"));
				IconHelper.createWindowsIcon(icons, Path.combine(targetDirectory, "obj/ApplicationMain.ico"));
			case MAC:
				IconHelper.createMacIcon(icons, Path.combine(contentDirectory, "icon.icns"));
			default:
		}
	}

	function writeInfoPlist():Void
	{
		final escape = (value:String) -> StringTools.htmlEscape(value ?? "", true);
		final identifier = project.meta.packageName != null && project.meta.packageName != "" ? project.meta.packageName : "com.example." + project.app.file;
		final plist = '<?xml version="1.0" encoding="UTF-8"?>\n'
			+ '<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">\n'
			+ '<plist version="1.0">\n<dict>\n'
			+ '\t<key>CFBundleExecutable</key>\n\t<string>${escape(project.app.file)}</string>\n'
			+ '\t<key>CFBundleIconFile</key>\n\t<string>icon.icns</string>\n'
			+ '\t<key>CFBundleIdentifier</key>\n\t<string>${escape(identifier)}</string>\n'
			+ '\t<key>CFBundleName</key>\n\t<string>${escape(project.meta.title ?? project.app.file)}</string>\n'
			+ '\t<key>CFBundlePackageType</key>\n\t<string>APPL</string>\n'
			+ '\t<key>CFBundleShortVersionString</key>\n\t<string>${escape(project.meta.version ?? "1.0.0")}</string>\n'
			+ '\t<key>CFBundleVersion</key>\n\t<string>${escape(project.meta.buildNumber ?? "1")}</string>\n'
			+ '\t<key>NSHighResolutionCapable</key>\n\t<${project.window.allowHighDPI != false ? "true" : "false"}/>\n'
			+ '</dict>\n</plist>\n';
		File.saveContent(Path.combine(Path.directory(contentDirectory), "Info.plist"), plist);
	}

	/**
		HashLink's runtime: Lime's config value HL_PATH, a HashLink build, as in stock Lime, otherwise the one lime-flight's tools
		builds from lime/native/hashlink once and caches (lime/tools/flight/hashlink-runtime.mjs), as stock Lime ships the one
		it builds from its hashlink submodule
	**/
	function copyHashLinkRuntime():Void
	{
		var runtimeDirectory = ConfigHelper.getConfigValue("HL_PATH");
		if (runtimeDirectory == null)
		{
			final answer = Path.combine(targetDirectory, "hashlink-runtime.txt");
			final result = Sys.command("node", [flightScript("hashlink-runtime.mjs"), "--answer", answer]);
			if (result != 0 || !FileSystem.exists(answer)) Log.error("HashLink's runtime is not available (lime/tools/flight/hashlink-runtime.mjs)");
			runtimeDirectory = StringTools.trim(File.getContent(answer));
			FileSystem.deleteFile(answer);
		}
		// hl and libhl under the target's names, as HashLink's own builds name them
		final windows = project.target == WINDOWS;
		final libhl = windows ? "libhl.dll" : project.target == MAC ? "libhl.dylib" : "libhl.so";
		System.copyFile(Path.combine(runtimeDirectory, windows ? "hl.exe" : "hl"), executable);
		System.copyFile(Path.combine(runtimeDirectory, libhl), Path.combine(executableDirectory, libhl));
		for (name in FileSystem.readDirectory(runtimeDirectory))
			if (Path.extension(name) == "hdll" && name != "sdl.hdll" && name != "openal.hdll")
				System.copyFile(Path.combine(runtimeDirectory, name), Path.combine(executableDirectory, name));
	}

	function stageRuntimeFile(source:String, destination:String):Void
	{
		final staging = flightScript("stage-flight-runtime-file.mjs");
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
			System.runCommand(executableDirectory, (project.target == WINDOWS ? "" : "./") + Path.withoutDirectory(executable),
				arguments.concat(["-livereload"]));
		}
	}

	function flags(build:Bool = false):String
	{
		final context = project.templateContext;
		final lines:Array<String> = context.HAXE_FLAGS.split("\n");
		final compileCpp = build && runtime == "cpp";
		// As real Lime's include.xml, native builds define native (which stock OpenFL's native paths test), lime-cffi
		// and lime-opengl; lime-flight serves the
		// CFFI-guarded paths from Flight. FlightPlatform builds Linux, Windows, macOS and HTML5 (CommandLineTools), so a
		// native build here is always a desktop one; mobile and wasm would take lime-opengles, as FlightDefines does. A native
		// C-library define is turned on in the change that vendors its library, and only then (review ruling, 2026-12-19):
		// lime-curl (curl, Mbed TLS and zlib-ng in lime/native/thirdparty), and lime-cairo and lime-harfbuzz (Cairo,
		// pixman, FreeType and HarfBuzz there, linked as Lime links them with LIME_FREETYPE), and lime-vorbis (libvorbis
		// and libogg at Lime's pins in lime/native/vorbis, behind lime.media.vorbis.VorbisFile) where the Flight package
		// builds desktop audio, which that binding is part of. lime-openal stays out (review ruling, 2026-12-22).
		final kept = runtime == "web" ? ["lime-html5", "lime-threads"]
			: ["native", "lime-native", "lime-threads", "lime-threads-deque", "lime-cffi", "lime-opengl", "lime-curl", "lime-cairo",
				"lime-harfbuzz"];
		// lime-webview, as Lime 8.4's include.xml defines it for native builds unless no-webview or lime-no-webview is
		// set: StageWebView's client is vendored in lime/native/thirdparty/stagewebview, with its pinned engine
		if (runtime != "web" && !project.defines.exists("no-webview") && !project.defines.exists("lime-no-webview")
			&& !project.haxedefs.exists("no-webview") && !project.haxedefs.exists("lime-no-webview"))
			kept.push("lime-webview");
		// lime-openalsoft, as Lime 8.4's include.xml defines it for Windows, Linux, macOS and Android unless static_link,
		// lime-mojoal or winrt is set: Lime's OpenAL here presents and behaves as OpenAL Soft (lime.media.openal). Stock
		// defines lime-openal with it; lime-flight leaves that out, as playback stays on Flight's mixer (12-19 ruling)
		final definedHere = name -> project.defines.exists(name) || project.haxedefs.exists(name);
		final platformTarget = project.target;
		if (runtime != "web" && (platformTarget == LINUX || platformTarget == WINDOWS || platformTarget == MAC || platformTarget == ANDROID) && !definedHere("static_link")
			&& !definedHere("lime-mojoal") && !definedHere("winrt"))
			kept.push("lime-openalsoft");
		// lime-vulkan, as Lime 8.4's include.xml defines it: for hxcpp on Linux, and for any native build with the
		// vulkan define, unless no-vulkan or lime-no-vulkan is set. Lime's Vulkan code is carried in lime/native/vulkan
		// (lime._internal.flight.VulkanNatives), over the Vulkan loader the system has, which it opens at run time as SDL does
		final defined = name -> project.defines.exists(name) || project.haxedefs.exists(name);
		if (runtime != "web" && ((runtime == "cpp" && project.target == LINUX) || defined("vulkan")) && !defined("no-vulkan") && !defined("lime-no-vulkan"))
			kept.push("lime-vulkan");
		// Every Flight desktop package lime-flight's tools build carries the Vorbis binding (openfl_desktop_audio)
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

	/**
		flight-hx's include.xml declares Flight's native library and its HashLink binding as binary assets, so they are
		copied beside the application. They are runtime files, as Lime's ndlls, which no asset manifest lists.
	**/
	static function withoutRuntimeFiles(manifest:AssetManifest):AssetManifest
	{
		final runtimeFiles = ["libflight_ffi.so", "libflight_ffi.dylib", "flight_ffi.dll", "flight.hdll"];
		manifest.assets = manifest.assets.filter(entry -> runtimeFiles.indexOf(Path.withoutDirectory(entry.id)) < 0);
		return manifest;
	}

	static function outputPath(directory:String, relative:String, ?within:String):String
	{
		final target = Path.normalize(Path.combine(directory, relative));
		final root = Path.normalize(within ?? directory);
		if (!StringTools.startsWith(target, root + "/"))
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
