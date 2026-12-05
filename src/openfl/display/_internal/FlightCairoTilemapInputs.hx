package openfl.display._internal;

#if (openfl_flight_native_host && openfl_flight_desktop_bitmap_version && !openfl_always_render && (hl || cpp))
import haxe.ds.ObjectMap;
import openfl.display.BitmapData;
import openfl.display.Tile;
import openfl.display.TileContainer;
import openfl.display.Tilemap;
import openfl.display.Tileset;
import openfl.geom.ColorTransform;
import openfl.geom.Matrix;
import openfl.geom.Rectangle;

private typedef CairoTileRevision =
{
	final tile:Tile;
	final revision:Int;
	final matrix:Matrix;
	final rect:Rectangle;
	final color:ColorTransform;
}

private typedef CairoTilesetRevision =
{
	final bitmap:BitmapData;
	final numRects:Int;
}

/** Records the mutable tile and atlas state used to paint a Cairo Tilemap. **/
@:noCompletion
@:access(openfl.display.Tile)
@:access(openfl.display.TileContainer)
@:access(openfl.display.Tilemap)
@:access(openfl.geom.ColorTransform)
class FlightCairoTilemapInputs
{
	private final tiles = new Array<CairoTileRevision>();
	private final tilesets = new ObjectMap<Tileset, CairoTilesetRevision>();
	private final tileset:Tileset;
	private final smooth:Bool;
	private final alphaEnabled:Bool;
	private final blendEnabled:Bool;
	private final colorEnabled:Bool;

	public function new(tilemap:Tilemap, recordBitmap:BitmapData->Void)
	{
		tileset = tilemap.tileset;
		smooth = tilemap.smoothing;
		alphaEnabled = tilemap.tileAlphaEnabled;
		blendEnabled = tilemap.tileBlendModeEnabled;
		colorEnabled = tilemap.tileColorTransformEnabled;
		recordTile(tilemap.__group, recordBitmap);
	}

	public function hasChanged(tilemap:Tilemap):Bool
	{
		if (tilemap.tileset != tileset || tilemap.smoothing != smooth || tilemap.tileAlphaEnabled != alphaEnabled
			|| tilemap.tileBlendModeEnabled != blendEnabled || tilemap.tileColorTransformEnabled != colorEnabled)
			return true;
		for (entry in tiles)
		{
			final tile = entry.tile;
			if (tile.__cairoRevision != entry.revision || !sameMatrix(tile.__matrix, entry.matrix)) return true;
			if (!sameRectangle(tile.__rect, entry.rect)) return true;
			if (colorEnabled && (tile.__colorTransform == null ? entry.color != null
				: entry.color == null || !tile.__colorTransform.__equals(entry.color, false))) return true;
		}
		for (atlas => entry in tilesets)
			if (atlas.bitmapData != entry.bitmap || atlas.numRects != entry.numRects) return true;
		return false;
	}

	private static inline function sameMatrix(a:Matrix, b:Matrix):Bool
		return a.a == b.a && a.b == b.b && a.c == b.c && a.d == b.d && a.tx == b.tx && a.ty == b.ty;

	private static inline function sameRectangle(a:Rectangle, b:Rectangle):Bool
		return a == null ? b == null : b != null && a.x == b.x && a.y == b.y && a.width == b.width && a.height == b.height;

	private function recordTile(tile:Tile, recordBitmap:BitmapData->Void):Void
	{
		tiles.push({
			tile: tile, revision: tile.__cairoRevision, matrix: tile.__matrix.clone(), rect: tile.__rect?.clone(),
			color: colorEnabled ? tile.__colorTransform?.__clone() : null
		});
		final atlas = tile.tileset;
		if (atlas != null && !tilesets.exists(atlas))
		{
			tilesets.set(atlas, {bitmap: atlas.bitmapData, numRects: atlas.numRects});
			recordBitmap(atlas.bitmapData);
		}
		if (tile.__length > 0)
			for (child in (cast tile : TileContainer).__tiles) recordTile(child, recordBitmap);
	}
}
#end
