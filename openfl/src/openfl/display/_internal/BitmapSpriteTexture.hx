package openfl.display._internal;

import openfl.display._internal.BitmapStorage.BitmapHandle;
import openfl.geom.Rectangle;

#if (flight >= "0.6.0" && js && flight_esm)
import flight.esm.Node as NodeApi;
import flight.esm.Texture as TextureApi;
private typedef SpriteHandle = flight.esm.types.scene2d_contract.Types.Sprite;
typedef SpriteTextureHandle = flight.esm.types.texture_contract.Types.Texture2D;
#elseif (flight >= "0.6.0" && (hl || cpp))
private typedef SpriteHandle = flight.FlightNode;
#else
import flight.Node as NodeApi;
import flight.Texture as TextureApi;
private typedef SpriteHandle = flight.types.Sprite;
typedef SpriteTextureHandle = flight.types.Texture2D;
#end

/** Attaches a bitmap as the texture source of a Flight Scene2D sprite. **/
@:noCompletion
class BitmapSpriteTexture
{
	public static function assign(sprite:SpriteHandle, bitmap:BitmapHandle, smoothing:Bool,
		?region:Rectangle):#if (flight >= "0.6.0" && (hl || cpp)) Void #else SpriteTextureHandle #end
	{
		#if (flight >= "0.6.0" && (hl || cpp))
		var texture:flight.Texture = null;
		if (bitmap != null)
		{
			texture = flight.Texture.createTexture(null);
			#if openfl_flight_native_host
			setSmoothing(texture, smoothing);
			#end
			var source = BitmapTextureAbi.fromBitmap(bitmap);
			BitmapTextureAbi.setSource(texture, source);
			flight.Texture.freeTextureSourceRef(cast source);
			if (region != null) flight.Texture.setTextureUvFromPixelRectTexture(texture, region.x, region.y, region.width, region.height);
		}
		var assigned = bindNativeTexture(sprite, texture);
		if (texture != null) flight.Image.freeTextureRef(texture);
		if (!assigned) throw new haxe.Exception("Flight could not assign a bitmap texture to the sprite.");
		#else
		var texture:SpriteTextureHandle = null;
		if (bitmap != null)
		{
			var sampler = smoothing ? TextureApi.createClampLinearSampler() : TextureApi.createPixelArtSampler();
			texture = TextureApi.createTexture2D({source: bitmap, sampler: sampler});
			if (region != null) TextureApi.setTextureUvFromPixelRect(texture, region.x, region.y, region.width, region.height);
		}
		sprite.data.texture = texture;
		NodeApi.invalidateNodeAppearance(sprite);
		return texture;
		#end
	}

	#if (flight >= "0.6.0" && (hl || cpp))
	public static function bindNativeTexture(sprite:flight.FlightNode, texture:flight.Texture):Bool
	{
		final assigned = BitmapTextureAbi.setSpriteTexture(sprite, texture);
		if (assigned) flight.Node.invalidateNodeAppearance(sprite);
		return assigned;
	}

	#if openfl_flight_native_host
	public static inline function setSmoothing(texture:flight.Texture, smoothing:Bool):Void
		BitmapTextureAbi.setSmoothing(texture, smoothing);
	#end
	#end
}

#if (flight >= "0.6.0" && (hl || cpp))
// Flight ships these retained-reference operations in its native ABI.
#if cpp
@:include("flight_ffi.h")
#if openfl_flight_native_host
@:include("openfl_desktop_bitmap.h")
#end
#end
private extern class BitmapTextureAbi
{
	#if openfl_flight_native_host
	#if hl @:hlNative("flight", "openfl_desktop_bitmap_texture_smoothing") #else @:native("openfl_desktop_bitmap_texture_smoothing") #end
	static function setSmoothing(texture:flight.Texture, smoothing:Bool):Void;
	#end

	#if hl @:hlNative("flight", "flight_bitmap_as_texture_source") #else @:native("flight_bitmap_as_texture_source") #end
	static function fromBitmap(bitmap:flight.Bitmap):flight.TextureSourceRef;

	#if hl @:hlNative("flight", "flight_set_texture_source__texture") #else @:native("flight_set_texture_source__texture") #end
	static function setSource(texture:flight.Texture, source:flight.TextureSourceRef):Void;

	#if hl @:hlNative("flight", "flight_set_sprite_texture") #else @:native("flight_set_sprite_texture") #end
	static function setSpriteTexture(sprite:SpriteHandle, texture:flight.Texture):Bool;
}
#end
