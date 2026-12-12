import lime.graphics.Image;
import lime.graphics.cairo.Cairo;
import lime.graphics.cairo.CairoFontOptions;
import lime.graphics.cairo.CairoImageSurface;
import lime.graphics.cairo.CairoPattern;
import lime.math.Matrix3;
#if (js && html5)
import js.Browser;
import lime.graphics.cairo.CairoFTFontFace;
import lime.graphics.cairo.CairoFontFace;
#else
import lime.system.CFFIPointer;
#end

class LimeCairoSmoke
{
	#if (js && html5)
	static function main():Void
	{
		#if harness_capture
		trace(harness.CaptureProvenance.requireReference());
		#end
		final image = new Image(null, 0, 0, 2, 2);
		image.setPixel32(0, 0, 0x112233ff);
		final imageSurface = CairoImageSurface.fromImage(image);
		final surface = new CairoImageSurface(ARGB32, 2, 2);
		final context = new Cairo(surface);
		final pattern = CairoPattern.createRGBA(1, 0, 0, 1);
		final options = new CairoFontOptions();
		final face:CairoFontFace = CairoFTFontFace.create(null, CairoFTFontFace.FT_LOAD_FORCE_AUTOHINT);
		surface.flush();
		context.setSourceRGBA(1, 0, 0, 1);
		context.paint();
		context.moveTo(1, 1);
		context.lineWidth = 2;
		context.matrix = new Matrix3();
		pattern.addColorStopRGBA(0, 1, 0, 0, 1);
		options.antialias = GRAY;
		if (imageSurface != null || Cairo.version != 0 || Cairo.versionString != "" || surface.width != 0 || surface.height != 0 || surface.stride != 0
			|| (surface.data : Int) != 0 || (cast context.target : Dynamic) != 0 || context.hasCurrentPoint || context.currentPoint != null
			|| context.lineWidth != 0 || context.matrix != null || context.status() != SUCCESS || pattern.colorStopCount != 0 || pattern.matrix != null
			|| options.antialias != DEFAULT || face.status() != SUCCESS || image.getPixel32(0, 0) != 0x112233ff)
			throw "Unexpected Cairo behavior without native bindings.";
		Browser.document.body.textContent = "PASS browser Lime Cairo disabled behavior";
	}
	#else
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
		checkGroupsAndMasks();
		checkContextState();
		#if !harness_capture
		checkGroupSourceLifetime();
		#end
		Sys.println("PASS Lime Cairo surface storage and shared drawing");
	}

	private static function checkContextState():Void
	{
		final version = Cairo.versionString.split(".");
		if (version.length < 3 || Std.parseInt(version[0]) != Std.int(Cairo.version / 10000))
			throw "Cairo did not report its native library version.";

		final surface:CairoImageSurface = new CairoImageSurface(ARGB32, 12, 12);
		final surfaceHandle:CFFIPointer = surface;
		final restoredSurface:CairoImageSurface = surfaceHandle;
		final context = new Cairo(restoredSurface);
		context.rectangle(2, 2, 6, 6);
		context.clipPreserve();
		context.clipExtents(0, 0, 0, 0);
		context.fillExtents(0, 0, 0, 0);
		if (!context.inFill(4, 4) || !context.inClip(4, 4) || context.inClip(1, 4))
			throw "Cairo did not preserve the path and apply the clip.";
		context.resetClip();
		context.newPath();
		context.moveTo(0, 4);
		context.relMoveTo(1, 0);
		context.relLineTo(8, 0);
		context.relCurveTo(1, 0, 2, 1, 2, 2);
		if (context.currentPoint.x != 11 || context.currentPoint.y != 6)
			throw "Cairo did not use the current point for relative path commands.";

		context.save();
		context.miterLimit = 3;
		context.tolerance = 0.25;
		context.lineWidth = 1;
		context.dash = [1.5, 2.25];
		context.strokeExtents(0, 0, 0, 0);
		if (context.miterLimit != 3 || context.tolerance != 0.25 || context.dashCount != 2 || context.dash.join(",") != "1.5,2.25")
			throw "Cairo did not retain dash and stroke settings.";
		if (!context.inStroke(1.75, 4) || context.inStroke(3.75, 4))
			throw "Cairo stroke membership did not follow its dash pattern.";
		context.dash = [];
		if (context.dashCount != 0 || !context.inStroke(3.75, 4))
			throw "Cairo did not clear its dash pattern.";
		context.restore();
		if (context.miterLimit == 3 || context.tolerance == 0.25) throw "Cairo did not restore the original stroke settings.";

		context.newPath();
		context.arcNegative(6, 6, 2, Math.PI / 2, 0);
		if (context.currentPoint.x != 8 || context.currentPoint.y != 6)
			throw "Cairo did not end the negative arc at the specified angle.";

		final options = new CairoFontOptions();
		options.antialias = GRAY;
		options.hintMetrics = OFF;
		options.hintStyle = FULL;
		options.subpixelOrder = BGR;
		if (options.antialias != GRAY || options.hintMetrics != OFF || options.hintStyle != FULL || options.subpixelOrder != BGR)
			throw "Cairo did not round-trip the font option values.";
		context.fontOptions = options;
		#if !harness_capture
		// The pinned HashLink library faults when reading options from a context.
		options.antialias = NONE;
		final active = context.fontOptions;
		if (active.antialias != GRAY || active.hintMetrics != OFF || active.hintStyle != FULL || active.subpixelOrder != BGR)
			throw "Cairo did not retain an independent copy of the font options.";
		active.hintStyle = SLIGHT;
		if (context.fontOptions.hintStyle != FULL) throw "Retrieving Cairo font options exposed the mutable context state.";
		#end
		final patternHandle:CFFIPointer = CairoPattern.createRGB(0, 1, 0);
		context.source = new CairoPattern(patternHandle);
		context.copyPage();
		context.showPage();
		if (context.status() != SUCCESS) throw "Cairo did not retain a valid image context.";
	}

	private static function checkGroupsAndMasks():Void
	{
		final image = new Image(null, 0, 0, 4, 2, 0, DATA);
		image.format = BGRA32;
		image.premultiplied = true;
		final target = CairoImageSurface.fromImage(image);
		final context = new Cairo(target);
		context.setSourceRGB(1, 0, 0);
		context.pushGroupWithContent(ALPHA);
		context.setSourceRGBA(1, 1, 1, 0.5);
		context.pushGroup();
		context.rectangle(0, 0, 1, 1);
		context.fill();
		context.popGroupToSource();
		context.paint();
		final groupTarget = context.groupTarget;
		groupTarget.flush();
		final group = context.popGroup();
		target.flush();
		if (image.getPixel32(0, 0) != 0) throw "Cairo drew to the original surface while a group was active.";
		context.mask(group);
		target.flush();
		if (image.getPixel32(0, 0) != 0xFF000080) throw "Cairo did not restore the red source and apply the nested alpha group.";

		context.pushGroup();
		context.setSourceRGB(0, 1, 0);
		context.rectangle(1, 0, 1, 1);
		context.fill();
		context.popGroupToSource();
		context.paint();
		final mask = new CairoImageSurface(ARGB32, 1, 1);
		final alpha = new Cairo(mask);
		alpha.setSourceRGB(1, 1, 1);
		alpha.paint();
		context.setSourceRGB(0, 0, 1);
		context.maskSurface(mask, 2, 0);
		target.flush();
		if (context.status() != SUCCESS || image.getPixel32(1, 0) != 0x00FF00FF || image.getPixel32(2, 0) != 0x0000FFFF || image.getPixel32(3, 0) != 0)
			throw "Cairo did not paint the group source or apply the offset surface mask.";
	}

	#if !harness_capture
	private static function checkGroupSourceLifetime():Void
	{
		final image = new Image(null, 0, 0, 1, 1, 0, DATA);
		image.format = BGRA32;
		image.premultiplied = true;
		final surface = CairoImageSurface.fromImage(image);
		final context = new Cairo(surface);
		applyRedSurfaceSource(context);
		context.pushGroup();
		context.setSourceRGB(0, 0, 1);
		#if hl
		hl.Gc.major();
		#elseif cpp
		cpp.vm.Gc.run(true);
		#end
		context.popGroup();
		context.paint();
		surface.flush();
		if (image.getPixel32(0, 0) != 0xFF0000FF) throw "Cairo lost the pixels of the source saved by the group.";
	}

	private static function applyRedSurfaceSource(context:Cairo):Void
	{
		final surface = new CairoImageSurface(ARGB32, 1, 1);
		final red = new Cairo(surface);
		red.setSourceRGB(1, 0, 0);
		red.paint();
		context.setSourceSurface(surface, 0, 0);
	}
	#end
	#end
}
