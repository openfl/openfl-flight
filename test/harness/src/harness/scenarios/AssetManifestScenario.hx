package harness.scenarios;

import haxe.io.Bytes;
import openfl.utils.AssetManifest;

class AssetManifestScenario {
	public static function run():Dynamic {
		var created = new AssetManifest();
		created.name = "generated";
		created.libraryType = "library.Custom";
		created.libraryArgs = ["option"];
		created.rootPath = "data";
		created.addBytes("data.bin");
		var v2 = AssetManifest.parse(created.serialize(), "base");

		var v3Bytes = Bytes.ofString('{"version":3,"name":"assets","rootPath":"textures","assets":[{"id":"image","path":"image.png","type":"IMAGE"}]}');
		var v3 = AssetManifest.fromBytes(v3Bytes, "web");
		var loaded:AssetManifest = null;
		AssetManifest.loadFromBytes(v3Bytes, "web").onComplete(function(manifest) loaded = manifest);
		return {
			v2: describe(v2),
			v3: describe(v3),
			loaded: describe(loaded),
			emptyReturnsNull: AssetManifest.parse("") == null
		};
	}

	private static function describe(manifest:AssetManifest):Dynamic {
		var asset = manifest.assets[0];
		return {
			version: manifest.version,
			name: manifest.name,
			libraryType: manifest.libraryType,
			libraryArgs: manifest.libraryArgs,
			rootPath: manifest.rootPath,
			id: asset.id,
			path: asset.path,
			type: asset.type
		};
	}
}
