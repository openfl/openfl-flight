import haxe.io.Bytes;
import openfl.display.CairoRenderer;
import openfl.geom.Matrix;

#if harness_capture
import lime.graphics.cairo.Cairo;
import lime.graphics.cairo.CairoImageSurface;
import lime.graphics.cairo.CairoOperator;
import lime.graphics.Image;
import lime.system.System;
#else
import lime._internal.flight.CairoImageContext;
#end

@:access(openfl.display.CairoRenderer)
@:access(openfl.display.DisplayObjectRenderer)
class NativeCairoImageProbe
{
	static function main():Void
	{
		#if harness_capture
		Sys.println(harness.CaptureProvenance.requireReference());
		#end
		final width = 21;
		final height = 18;
		#if harness_capture
		final mainImage = new Image(null, 0, 0, width, height, 0);
		final alternateImage = new Image(null, 0, 0, width, height, 0);
		final main:CairoImageSurface = CairoImageSurface.fromImage(mainImage);
		final alternate:CairoImageSurface = CairoImageSurface.fromImage(alternateImage);
		final cairo = new Cairo(main);
		final other = new Cairo(alternate);
		#else
		final cairo = new CairoImageContext(width, height);
		final other = new CairoImageContext(width, height);
		#end
		final renderer = new CairoRenderer(cairo);
		final draw = renderer.cairo;
		renderer.__worldTransform = new Matrix(1.5, 0, 0, 2, 3.3, 1.4);
		renderer.__roundPixels = true;
		final object = new Matrix(0, 1, -1, 0, 8.2, 2.3);

		draw.setSourceRGB(0.2, 0.4, 0.6);
		draw.paint();
		draw.save();
		renderer.applyMatrix(object);
		cairo.rectangle(0, 0, 5, 3);
		cairo.clip();
		cairo.setSourceRGBA(0.8, 0.2, 0.4, 0.5);
		cairo.rectangle(1, -1, 6, 4);
		cairo.fill();
		cairo.restore();
		cairo.translate(1, 2);
		cairo.scale(2, 1);
		cairo.setSourceRGB(1, 0, 0);
		cairo.lineWidth = 2;
		check(cairo.lineWidth == 2, "The Cairo line width differs.");
		cairo.moveTo(0, 3);
		cairo.lineTo(2, 3);
		cairo.stroke();

		renderer.applyMatrix(object, other);
		other.setSourceRGBA(0.8, 0.4, 0.2, 0.5);
		other.rectangle(0, 0, 2, 3);
		other.fill();
		other.identityMatrix();
		other.rectangle(6, 2, 1, 1);
		other.clip();
		other.setOperator(#if harness_capture CairoOperator.CLEAR #else 0 #end);
		other.paint();
		other.resetClip();
		check(object.tx == 8.2 && object.ty == 2.3, "applyMatrix changed the caller's matrix.");

		#if harness_capture
		final primaryPixels = copyReference(main, mainImage);
		final alternatePixels = copyReference(alternate, alternateImage);
		#else
		final primaryPixels = Bytes.alloc(width * height * 4);
		final alternatePixels = Bytes.alloc(width * height * 4);
		cairo.copyPixels(primaryPixels);
		other.copyPixels(alternatePixels);
		cairo.close();
		cairo.close();
		other.close();
		try
		{
			cairo.paint();
			throw "The closed surface was still writable.";
		}
		catch (error:haxe.Exception)
		{
			check(error.message == "The Cairo image context is closed.", error.message);
		}
		#end
		check(primaryPixels.get(3) == 255 && alternatePixels.get(3) == 0, "Unexpected surface alpha.");
		Sys.println(haxe.crypto.Sha256.make(primaryPixels).toHex() + " " + haxe.crypto.Sha256.make(alternatePixels).toHex());
	}

	#if harness_capture
	static function copyReference(surface:CairoImageSurface, image:Image):Bytes
	{
		surface.flush();
		final width = image.width;
		final height = image.height;
		final input = image.data;
		final output = Bytes.alloc(width * height * 4);
		final channels = System.endianness == BIG_ENDIAN ? [1, 2, 3, 0] : [2, 1, 0, 3];
		for (y in 0...height)
			for (x in 0...width)
				for (channel in 0...channels.length)
					output.set((y * width + x) * 4 + channel, input[y * surface.stride + x * 4 + channels[channel]]);
		return output;
	}
	#end

	static function check(match:Bool, message:String):Void
	{
		if (!match) throw message;
	}
}
