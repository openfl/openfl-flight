package openfl._internal;

#if macro
import haxe.io.Path;
import haxe.macro.Compiler;
import haxe.macro.Context;
import sys.FileSystem;
import sys.io.File;

/** Runs inside Lime's Haxe build so bundler errors fail the build. */
class Html5Esm {
	public static function configureConsumer():Void {
		FlightEsmGenerator.configure();
		Context.onAfterGenerate(() -> {
			final output = FileSystem.fullPath(Compiler.getOutput());
			if (Path.extension(output) != "mjs")
				Context.fatalError("Use -js with a .mjs filename for OpenFL's Flight ESM build", Context.currentPos());
			bundle(output, output);
		});
	}

	public static function configure():Void {
		FlightEsmGenerator.configure();
		Context.onAfterGenerate(() -> {
			final output = FileSystem.fullPath(Compiler.getOutput());
			// Flight's pinned generator uses flat bindings and does not implement Lime's @:expose.
			File.saveContent(output, File.getContent(output) + "\nexport const embed = (...args) => $lime_system_System.embed(...args);\n");
			final module = Path.withoutExtension(output) + ".flight.mjs";
			bundle(output, module);
			// Lime appends embedded dependencies to the classic script. Keep them out of ESM strict mode.
			File.saveContent(output, "// OpenFL startup is in the Flight module.\n");
		});
	}

	private static function bundle(input:String, output:String):Void {
		// The bundler ships with the flighthost library, in its scripts/ directory.
		final script = FileSystem.fullPath(Path.join([Path.directory(Context.resolvePath("flighthost/NativeBindingBuild.hx")),
			"../../scripts/bundle-flight-html5.mjs"]));
		if (Sys.command("node", [script, input, output]) != 0)
			Context.fatalError("Flight HTML5 bundling failed", Context.currentPos());
	}
}
#end
