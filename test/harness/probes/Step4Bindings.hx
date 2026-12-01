#if (flight >= "0.6.0")
import flight.Bitmap;
import flight.Texture;
import flight.Image.freeTextureRef;
import flight.Font;
import flight.Geometry;

/** Exercises only owned, typed value paths; never consumes a Bitmap into a region. */
class Step4Bindings {
    static function check(ok:Bool, message:String):Void {
        if (!ok) throw message;
    }

    static function main():Void {
        var bitmap = createBitmap(2, 2, haxe.Int64.ofInt(0x11223344));
        var initial = getBitmapPixel(bitmap, 0, 0);
        var copy = cloneBitmap(bitmap);
        setBitmapPixel(bitmap, 1, 1, 0x55667788);
        var changed = getBitmapPixel(bitmap, 1, 1);
        var unchanged = getBitmapPixel(copy, 1, 1);
        setBitmapPixelRgb(bitmap, 1, 1, 0x123456);
        var rgb = getBitmapPixelRgb(bitmap, 1, 1);
        var rgba = getBitmapPixel(bitmap, 1, 1);
        invalidateBitmap(bitmap);
        freeBitmapRef(copy);
        freeBitmapRef(bitmap);
        check(initial == 0x11223344 && changed == 0x55667788 && unchanged == 0x11223344
            && rgb == 0x123456 && rgba == 0x12345688, "Bitmap pixel/clone semantics");
        Sys.println("PASS Bitmap owned create/get/set/RGB/clone-isolation/free (no regions)");

        var sampler = createSampler();
        var samplerCopy = cloneSampler(sampler);
        var equalBefore = equalsSampler(sampler, samplerCopy);
        sampler.anisotropy = 8;
        var equalAfter = equalsSampler(sampler, samplerCopy);
        var independent = samplerCopy.anisotropy == 1;
        var pixelSampler = createPixelArtSampler();
        var pixelMipmaps = pixelSampler.mipmaps;
        freeSampler(pixelSampler);
        freeSampler(samplerCopy);
        freeSampler(sampler);
        check(equalBefore && !equalAfter && independent && !pixelMipmaps, "Sampler clone/configuration");
        Sys.println("PASS Sampler owned clone/configuration/independence/free (not attached)");

        var texture = createTexture(null);
        var textureCopy = cloneTextureTexture(texture);
        var width = getTextureWidthTexture(texture);
        var height = getTextureHeightTexture(texture);
        var hasSource = hasTextureSourceTexture(texture);
        var ready = isTextureReadyTexture(texture);
        var point = createVector2(0, 0);
        setTextureUvScaleTexture(texture, 2, 3);
        transformTextureUvTexture(point, texture, 0.25, 0.5);
        var scaled = point.x == 0.5 && point.y == 1.5;
        transformTextureUvTexture(point, textureCopy, 0.25, 0.5);
        var cloneUv = point.x == 0.25 && point.y == 0.5;
        resetTextureUvTransformTexture(texture);
        transformTextureUvTexture(point, texture, 0.25, 0.5);
        var reset = point.x == 0.25 && point.y == 0.5;
        freeVector2(point);
        freeTextureRef(textureCopy);
        freeTextureRef(texture);
        // The native C header names a Texture2D-specific release function.
        // The Haxe bindings omit it, so this probe only allocates generic Texture refs.
        check(width == -1 && height == -1 && !hasSource && !ready && scaled && cloneUv && reset,
            "Empty texture/UV/clone semantics");
        Sys.println("PASS Empty generic Texture UV/clone/free");

        var font = createFontResource();
        var allocated = font != null;
        freeFontResource(font);
        check(allocated, "FontResource allocation");
        Sys.println("PASS FontResource allocation/free only (no family/registration)");
    }
}
#else
#error "Step4Bindings requires Flight 0.6.0 native bindings"
#end
