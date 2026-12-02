import flight.FlightNode;

class NativeBitmapSceneContent
{
	public static function addBitmap(root:FlightNode, x:Int, y:Int, width:Int, height:Int, color:Int):Void
	{
		var bitmap = flight.Bitmap.createBitmap(width, height, haxe.Int64.make(0, (color << 8) | 0xFF));
		var source = BitmapTextureAbi.fromBitmap(bitmap);
		flight.Bitmap.freeBitmapRef(bitmap);

		var texture = flight.Texture.createTexture(null);
		BitmapTextureAbi.setSource(texture, source);
		flight.Texture.freeTextureSourceRef(cast source);

		var sprite = flight.Scene2D.createSprite();
		var assigned = BitmapTextureAbi.setSpriteTexture(sprite, texture);
		flight.Image.freeTextureRef(texture);
		if (!assigned)
		{
			sprite.free();
			throw "Could not attach the bitmap texture.";
		}

		var matrix = flight.Geometry.createMatrix(1, 0, 0, 1, x, y);
		flight.Node.setNodeLocalMatrix(sprite, matrix);
		flight.Geometry.freeMatrix(matrix);
		FlightNode.freeNullable(flight.Node.addNodeChild(root, sprite));
		sprite.free();
	}
}

#if cpp
@:include("flight_ffi.h")
#end
private extern class BitmapTextureAbi
{
	#if hl @:hlNative("flight", "flight_bitmap_as_texture_source") #else @:native("flight_bitmap_as_texture_source") #end
	static function fromBitmap(bitmap:flight.Bitmap):flight.TextureSourceRef;

	#if hl @:hlNative("flight", "flight_set_texture_source__texture") #else @:native("flight_set_texture_source__texture") #end
	static function setSource(texture:flight.Texture, source:flight.TextureSourceRef):Void;

	#if hl @:hlNative("flight", "flight_set_sprite_texture") #else @:native("flight_set_sprite_texture") #end
	static function setSpriteTexture(sprite:FlightNode, texture:flight.Texture):Bool;
}
