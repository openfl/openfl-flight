package flighthost;

#if macro
import haxe.crypto.Sha256;
import haxe.io.Path;
import haxe.macro.Compiler;
import haxe.macro.Context;
import haxe.macro.Expr;
import haxe.macro.Type;
import sys.FileSystem;
import sys.io.File;

/**
	HashLink's fmt library (native/fmt) for a HashLink application that calls it: `haxe.crypto.Md5` and `Sha1`,
	`haxe.zip.Compress` and `Uncompress`, and `hl.Format` all bind it. Stock Lime ships fmt.hdll beside the HashLink
	runtime it bundles, linked against the system's libpng, libturbojpeg, libvorbisfile and zlib. The runtime flighthost
	builds from native/hashlink leaves fmt out, so an application that uses it carries its own: HashLink's
	fmt sources at the commit Lime 8.4.0-rc.1 pins, linked with the vendored libpng, libjpeg-turbo, zlib-ng, libogg and
	libvorbis, and no system libraries.

	It is built once into the native cache (NativeToolkit.cacheDirectory) and copied beside each application that needs it,
	that is, one whose generated types still hold an `@:hlNative("fmt")` after dead code elimination: HashLink resolves
	every native a module holds when it loads it.
**/
class HashLinkFormat
{
	private static inline var DEFINE = "flighthost_hashlink_fmt";

	public static function configure():Void
	{
		if (!Context.defined("hl") || Context.defined(DEFINE)) return;
		Compiler.define(DEFINE);
		var used = false;
		Context.onGenerate(types -> used = Lambda.exists(types, bindsFormat), false);
		final position = Context.currentPos();
		Context.onAfterGenerate(() -> if (used) copy(position));
	}

	private static function bindsFormat(type:Type):Bool
	{
		return switch (type)
		{
			case TInst(reference, _):
				final type = reference.get();
				isFormat(type.meta) || Lambda.exists(type.statics.get(), field -> isFormat(field.meta))
					|| Lambda.exists(type.fields.get(), field -> isFormat(field.meta));
			default: false;
		}
	}

	private static function isFormat(meta:MetaAccess):Bool
	{
		return Lambda.exists(meta.extract(":hlNative"), entry -> entry.params != null && entry.params.length > 0 && switch (entry.params[0].expr)
		{
			case EConst(CString("fmt", _)): true;
			default: false;
		});
	}

	private static function copy(position:Position):Void
	{
		final source = Context.resolvePath("flighthost/HashLinkFormat.hx");
		final root = Path.directory(Path.directory(Path.directory(source)));
		final directory = FileSystem.absolutePath(Path.join([root, "native", "fmt"]));
		final vorbis = FileSystem.absolutePath(Path.join([root, "native", "vorbis"]));
		final sources = [];
		for (sub in [Path.join([directory, "hashlink"]), Path.join([directory, "mikktspace"]), Path.join([directory, "turbojpeg"]),
			Path.join([vorbis, "ogg"]), Path.join([vorbis, "vorbis"])])
			for (file in FileSystem.readDirectory(sub))
				if (Path.extension(file) == "c") sources.push(Path.join([sub, file]));
		sources.sort(Reflect.compare);

		final cached = Path.join([NativeToolkit.cacheDirectory(), "fmt-" + cacheKey(directory, sources), "fmt.hdll"]);
		if (!FileSystem.exists(cached))
		{
			final cacheFolder = Path.directory(cached);
			if (!FileSystem.exists(cacheFolder)) FileSystem.createDirectory(cacheFolder);
			final staged = cached + ".partial-" + Std.random(0x7FFFFFFF);
			// TurboJPEG's image loading and saving reads and writes BMP and PPM, as libjpeg-turbo builds it
			NativeBindingBuild.buildHashLink(directory, "fmt", null, sources, position, root, ["png", "jpeg", "zlib"], [vorbis],
				["-O2", "-DBMP_SUPPORTED", "-DPPM_SUPPORTED"], staged);
			// Another build may have made it meanwhile; either copy is the same
			FileSystem.rename(staged, cached);
		}
		File.copy(cached, Path.join([Path.directory(Compiler.getOutput()), "fmt.hdll"]));
	}

	/** The sources are fixed by their pins, so their names and sizes, with the compiler and the vendored hl.h, key the cache **/
	private static function cacheKey(directory:String, sources:Array<String>):String
	{
		final hl = Path.join([Path.directory(directory), "hashlink", "src", "hl.h"]);
		final parts = ["flighthost-fmt-2", Sys.getEnv("CC") ?? "cc", Sha256.make(File.getBytes(hl)).toHex(),
			Sha256.make(File.getBytes(Path.join([directory, "fmt.c"]))).toHex()];
		for (file in sources) parts.push(Path.withoutDirectory(Path.directory(file)) + "/" + Path.withoutDirectory(file) + ":"
			+ FileSystem.stat(file).size);
		return Sha256.encode(parts.join("\n")).substr(0, 24);
	}
}
#end
