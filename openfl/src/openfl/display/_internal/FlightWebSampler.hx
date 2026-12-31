package openfl.display._internal;

import flight.esm.Texture;
import flight.esm.types.texture_contract.Types.Sampler;
import openfl.display3D.Context3DMipFilter;
import openfl.display3D.Context3DTextureFilter;
import openfl.display3D.Context3DWrapMode;

/**
	Flight samplers for OpenFL's 2D display content, set as stock OpenFL 9.5.3's TextureBase.__setSamplerState sets a
	GL texture's state.

	Smoothing in OpenFL is GL LINEAR with no mip levels: Bitmap, Tilemap, Video and a LINEAR shader input sample
	the base level only. Flight's `createClampLinearSampler` is trilinear with mipmaps, so a scaled-down bitmap
	sampled through it is softer than stock's, by an amount that depends on the GPU's mip generation. Only a
	shader input whose `mipFilter` asks for mip levels samples them, as in stock.
**/
class FlightWebSampler
{
	/** GL LINEAR, clamped, no mip levels: OpenFL's smoothing. **/
	public static function smooth():Sampler
	{
		return Texture.createSampler({magFilter: cast "linear", minFilter: cast "linear", mipmaps: false});
	}

	/** GL NEAREST, clamped, no mip levels. **/
	public static function nearest():Sampler
	{
		return Texture.createPixelArtSampler();
	}

	/** The sampler for a shader input's filter, mip filter and wrap mode, as stock's TextureBase sets them. **/
	public static function forInput(filter:Context3DTextureFilter, mipFilter:Context3DMipFilter, wrap:Context3DWrapMode):Sampler
	{
		final nearestFilter = filter == NEAREST;
		final mag = nearestFilter ? "nearest" : "linear";
		final min = switch (mipFilter)
		{
			case MIPLINEAR: nearestFilter ? "nearest-mipmap-linear" : "linear-mipmap-linear";
			case MIPNEAREST: nearestFilter ? "nearest-mipmap-nearest" : "linear-mipmap-nearest";
			default: mag;
		}
		final anisotropy = switch (filter)
		{
			case ANISOTROPIC2X: 2;
			case ANISOTROPIC4X: 4;
			case ANISOTROPIC8X: 8;
			case ANISOTROPIC16X: 16;
			default: 1;
		}
		return Texture.createSampler({
			anisotropy: anisotropy,
			magFilter: cast mag,
			minFilter: cast min,
			mipmaps: mipFilter == MIPLINEAR || mipFilter == MIPNEAREST,
			wrapU: wrap == REPEAT || wrap == REPEAT_U_CLAMP_V ? cast "repeat" : cast "clamp-to-edge",
			wrapV: wrap == REPEAT || wrap == CLAMP_U_REPEAT_V ? cast "repeat" : cast "clamp-to-edge"
		});
	}

	/** A cache key for forInput's arguments. **/
	public static function inputKey(filter:Context3DTextureFilter, mipFilter:Context3DMipFilter, wrap:Context3DWrapMode):String
	{
		return '$filter/$mipFilter/$wrap';
	}
}
