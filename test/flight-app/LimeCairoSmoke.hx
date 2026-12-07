import lime.graphics.Image;
import lime.graphics.cairo.Cairo;
import lime.graphics.cairo.CairoImageSurface;
import lime.graphics.cairo.CairoPattern;
import lime.math.Matrix3;

class LimeCairoSmoke
{
	static function main():Void
	{
		#if harness_capture
		Sys.println(harness.CaptureProvenance.requireReference());
		#end
		final image = new Image(null, 0, 0, 4, 4, 0, DATA);
		image.format = BGRA32;
		image.premultiplied = true;
		final surface:CairoImageSurface = CairoImageSurface.fromImage(image);
		if (surface.width != 4 || surface.height != 4 || surface.stride != 16 || surface.format != ARGB32)
			throw "Cairo did not report the image surface layout.";
		final context = new Cairo(surface);
		context.antialias = NONE;
		context.fillRule = EVEN_ODD;
		context.lineCap = ROUND;
		context.lineJoin = BEVEL;
		context.lineWidth = 2;
		context.setSourceRGB(1, 0, 0);
		context.save();
		context.setOperator(SOURCE);
		context.matrix = new Matrix3(1, 0, 0, 1, 1, 0);
		context.transform(new Matrix3(1, 0, 0, 1, 0, 1));
		if (context.matrix.tx != 1 || context.matrix.ty != 1) throw "Cairo did not concatenate the drawing matrix.";
		context.translate(0, -1);
		context.rectangle(0, 0, 1, 4);
		context.clip();
		context.paint();
		context.restore();
		surface.flush();
		if (context.status() != SUCCESS || context.getOperator() != OVER || context.antialias != NONE || context.lineWidth != 2)
			throw "Cairo did not retain the context settings.";
		if (context.matrix.tx != 0 || context.fillRule != EVEN_ODD || context.lineCap != ROUND || context.lineJoin != BEVEL)
			throw "Cairo did not restore the matrix and path settings.";
		if (image.getPixel32(1, 1) != 0xFF0000FF || image.getPixel32(0, 1) != 0)
			throw "Cairo draws must update the original Lime Image bytes.";

		final independent = new Cairo(surface);
		independent.setSourceRGB(0, 1, 0);
		independent.rectangle(3, 0, 1, 4);
		independent.fill();
		context.moveTo(1, 2);
		if (!context.hasCurrentPoint || context.currentPoint.x != 1 || context.currentPoint.y != 2)
			throw "Cairo did not preserve the active point.";
		surface.flush();
		if (image.getPixel32(3, 1) != 0x00FF00FF) throw "Cairo contexts did not share their target pixels.";
		final destination = new Image(null, 0, 0, 4, 4, 0, DATA);
		destination.format = BGRA32;
		destination.premultiplied = true;
		final destinationSurface = CairoImageSurface.fromImage(destination);
		final compositing = new Cairo(destinationSurface);
		compositing.setSourceSurface(surface, 0, 0);
		compositing.save();
		compositing.setSourceRGB(0, 0, 1);
		compositing.restore();
		compositing.paint();
		destinationSurface.flush();
		if (destination.getPixel32(1, 1) != 0xFF0000FF || destination.getPixel32(3, 1) != 0x00FF00FF)
			throw "Cairo did not restore and composite the source surface.";
		final gradient = CairoPattern.createLinear(0, 0, 4, 0);
		gradient.addColorStopRGB(0, 1, 0, 0);
		gradient.addColorStopRGBA(1, 0, 0, 1, 1);
		gradient.extend = PAD;
		gradient.filter = NEAREST;
		gradient.matrix = new Matrix3(1, 0, 0, 1, 0.25, 0);
		compositing.source = gradient;
		compositing.paint();
		destinationSurface.flush();
		final source = compositing.source;
		if (source.colorStopCount != 2 || source.filter != NEAREST || source.extend != PAD || source.matrix.tx != 0.25)
			throw "Cairo did not preserve the active pattern state.";
		if (destination.getPixel32(0, 0) >>> 24 < 128 || destination.getPixel32(3, 0) >>> 24 > 127)
			throw "Cairo did not draw the gradient across the target.";

		final blank:CairoImageSurface = new CairoImageSurface(ARGB32, 7, 5);
		if (blank.width != 7 || blank.height != 5 || blank.stride != 28)
			throw "Cairo did not allocate the requested image surface.";
		#if !harness_capture
		// The pinned HashLink library faults when drawing through a surface made from blank.data.
		final same = new Cairo(CairoImageSurface.create(blank.data, blank.format, blank.width, blank.height, blank.stride));
		same.setSourceRGB(1, 1, 1);
		same.paint();
		blank.flush();
		if (same.status() != SUCCESS) throw "Cairo could not use an existing image data pointer.";
		#end
		Sys.println("PASS Lime Cairo surface storage and shared drawing");
	}
}
