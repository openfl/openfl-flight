package openfl._internal;

#if macro
import haxe.io.Path;
import haxe.macro.Compiler;
import haxe.macro.Context;
import sys.FileSystem;
import sys.io.File;

/** Runs inside Lime's Haxe build so bundler errors fail the build. */
class Html5Esm {
	public static function configure():Void {
		EsmGenerator.use();
		final script = FileSystem.fullPath(Path.join([Path.directory(Context.resolvePath("openfl/_internal/Html5Esm.hx")),
			"../../../scripts/bundle-flight-html5.mjs"]));
		Context.onAfterGenerate(() -> {
			final output = FileSystem.fullPath(Compiler.getOutput());
			// Flight's pinned generator uses flat bindings and does not implement Lime's @:expose.
			File.saveContent(output, File.getContent(output) + "\nexport const embed = (...args) => $lime_system_System.embed(...args);\n");
			final module = Path.withoutExtension(output) + ".flight.mjs";
			if (Sys.command("node", [script, output, module]) != 0) {
				Context.fatalError("Flight HTML5 bundling failed", Context.currentPos());
			}
			// Lime appends embedded dependencies to the classic script. Keep them out of ESM strict mode.
			File.saveContent(output, "// OpenFL startup is in the Flight module.\n");
		});
	}
}
#end
