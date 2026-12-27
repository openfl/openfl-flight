package openfl.display._internal;

#if (openfl_flight_native_host && (hl || cpp))
import lime._internal.flight.CairoImageContext;
import haxe.ds.ObjectMap;
import haxe.io.Bytes;
import haxe.io.FPHelper;
#if openfl_flight_desktop_bitmap_version
import openfl.display.Shader;
#end
import openfl.display.Bitmap;
import openfl.display.BitmapData;
import openfl.display.BlendMode;
import openfl.display.CairoRenderer;
import openfl.display.DisplayObject;
import openfl.display.DisplayObjectContainer;
#if openfl_flight_desktop_graphics_raster
import openfl.display.Graphics;
#end
import openfl.display.Shape;
import openfl.display.SimpleButton;
import openfl.display.Stage;
import openfl.display.StageQuality;
import openfl.display.Tile;
import openfl.display.TileContainer;
import openfl.display.Tilemap;
import openfl.display.Tileset;
import openfl.events.RenderEvent;
import openfl.filters.BitmapFilter;
import openfl.filters.BevelFilter;
import openfl.filters.ColorMatrixFilter;
import openfl.filters.ConvolutionFilter;
import openfl.filters.DisplacementMapFilter;
#if openfl_flight_desktop_bitmap_version
import openfl.filters.DisplacementMapFilterMode;
#end
import openfl.filters.ShaderFilter;
import openfl.geom.ColorTransform;
import openfl.geom.Matrix;
import openfl.geom.Point;
import openfl.geom.Rectangle;
import openfl.media.Video;
import openfl.text.StaticText;
import openfl.text.TextField;
#if openfl_flight_desktop_text_raster
import openfl.text.Font;
import openfl.text.TextFieldType;
import openfl.text._internal.FlightDesktopText;
#end

#if openfl_flight_desktop_bitmap_version
private typedef CairoBitmapRevision =
{
	final generation:Int;
	final version:Int;
}

private typedef CairoDisplacementRevision =
{
	final map:BitmapData;
	final x:Float;
	final y:Float;
	final componentX:Int;
	final componentY:Int;
	final scaleX:Float;
	final scaleY:Float;
	final mode:DisplacementMapFilterMode;
	final color:Int;
	final alpha:Float;
}
#end

private typedef CairoDisplayRevision =
{
	final revision:Int;
	final matrix:Matrix;
}

/** Records mutable inputs that can change without invalidating the display list. **/
@:noCompletion
@:access(openfl.display.BitmapData)
@:access(openfl.display.DisplayObject)
@:access(openfl.filters.BitmapFilter)
@:access(openfl.filters.ColorMatrixFilter)
class FlightCairoInputs implements DisplayFilterChain.DisplayFilterRecorder
{
	private final displayObjects = new ObjectMap<DisplayObject, CairoDisplayRevision>();
	private final backgrounds = new ObjectMap<DisplayObject, Null<Int>>();
	private final bevels = new ObjectMap<BevelFilter, FlightCairoBevel>();
	private final colorMatrices = new ObjectMap<ColorMatrixFilter, Array<Float>>();
	private final convolutions = new ObjectMap<ConvolutionFilter, FlightCairoConvolution>();
	private final glowShadows = new ObjectMap<BitmapFilter, FlightCairoGlowShadow>();
	private final appliedFilters = new ObjectMap<BitmapFilter, Int>();
	#if openfl_flight_desktop_bitmap_version
	private final bitmaps = new ObjectMap<BitmapData, CairoBitmapRevision>();
	private final displacements = new ObjectMap<DisplacementMapFilter, CairoDisplacementRevision>();
	#end
	#if (openfl_flight_desktop_bitmap_version && !openfl_always_render)
	private final tilemaps = new ObjectMap<Tilemap, FlightCairoTilemapInputs>();
	#else
	private var hasTilemap = false;
	#end

	public function new() {}

	public function recordDisplayObject(object:DisplayObject):Void
	{
		if (!displayObjects.exists(object))
			displayObjects.set(object, {revision: object.__desktopCacheRevision, matrix: object.__getRenderTransform()});
	}

	public function recordBackground(object:DisplayObject):Void
	{
		if (!backgrounds.exists(object)) backgrounds.set(object, object.opaqueBackground);
	}

	public function recordColorMatrix(filter:ColorMatrixFilter):Void
	{
		if (!colorMatrices.exists(filter)) colorMatrices.set(filter, filter.__hasFlightMatrix() ? filter.matrix : null);
	}

	public function recordTilemap(tilemap:Tilemap):Void
	{
		#if (openfl_flight_desktop_bitmap_version && !openfl_always_render)
		if (!tilemaps.exists(tilemap)) tilemaps.set(tilemap, new FlightCairoTilemapInputs(tilemap, recordBitmap));
		#else
		hasTilemap = true;
		#end
	}

	public function recordConvolution(filter:ConvolutionFilter, revision:FlightCairoConvolution):Void
	{
		if (!convolutions.exists(filter)) convolutions.set(filter, revision);
	}

	public function recordBevel(filter:BevelFilter, revision:FlightCairoBevel):Void
	{
		if (!bevels.exists(filter)) bevels.set(filter, revision);
	}

	public function recordGlowShadow(filter:BitmapFilter, revision:FlightCairoGlowShadow):Void
	{
		if (!glowShadows.exists(filter)) glowShadows.set(filter, revision);
	}

	public function recordAppliedFilter(filter:BitmapFilter):Void
	{
		if (filter.__renderDirty)
		{
			filter.__renderDirty = false;
			filter.__cairoRevision++;
		}
		appliedFilters.set(filter, filter.__cairoRevision);
	}

	#if openfl_flight_desktop_bitmap_version
	public function recordBitmap(bitmap:BitmapData):Void
	{
		if (bitmap != null && !bitmaps.exists(bitmap))
			bitmaps.set(bitmap, {generation: bitmap.__nativeBitmapGeneration, version: NativeBitmapOperations.getVersion(bitmap.__bitmap)});
	}

	public function recordDisplacement(filter:DisplacementMapFilter):Void
	{
		recordBitmap(filter.mapBitmap);
		if (displacements.exists(filter)) return;
		displacements.set(filter, {
			map: filter.mapBitmap, x: FlightCairoDisplacement.finite(filter.mapPoint?.x ?? 0), y: FlightCairoDisplacement.finite(filter.mapPoint?.y ?? 0),
			componentX: filter.componentX, componentY: filter.componentY,
			scaleX: FlightCairoDisplacement.finite(filter.scaleX), scaleY: FlightCairoDisplacement.finite(filter.scaleY), mode: filter.mode,
			color: filter.color, alpha: FlightCairoDisplacement.finite(filter.alpha)
		});
	}
	#end

	public function include(other:FlightCairoInputs):Void
	{
		for (object => revision in other.displayObjects)
			if (!displayObjects.exists(object)) displayObjects.set(object, revision);
		for (object => color in other.backgrounds)
			if (!backgrounds.exists(object)) backgrounds.set(object, color);
		for (filter => revision in other.bevels)
			if (!bevels.exists(filter)) bevels.set(filter, revision);
		for (filter => revision in other.colorMatrices)
			if (!colorMatrices.exists(filter)) colorMatrices.set(filter, revision);
		for (filter => revision in other.convolutions)
			if (!convolutions.exists(filter)) convolutions.set(filter, revision);
		for (filter => revision in other.glowShadows)
			if (!glowShadows.exists(filter)) glowShadows.set(filter, revision);
		for (filter => revision in other.appliedFilters)
			if (!appliedFilters.exists(filter)) appliedFilters.set(filter, revision);
		#if openfl_flight_desktop_bitmap_version
		for (bitmap => revision in other.bitmaps)
			if (!bitmaps.exists(bitmap)) bitmaps.set(bitmap, revision);
		for (filter => revision in other.displacements)
			if (!displacements.exists(filter)) displacements.set(filter, revision);
		#end
		#if (openfl_flight_desktop_bitmap_version && !openfl_always_render)
		for (tilemap => revision in other.tilemaps)
			if (!tilemaps.exists(tilemap)) tilemaps.set(tilemap, revision);
		#else
		hasTilemap = hasTilemap || other.hasTilemap;
		#end
	}

	public function hasChanged():Bool
	{
		for (object => revision in displayObjects)
			if (object.__desktopCacheRevision != revision.revision || !object.__getRenderTransform().equals(revision.matrix)) return true;
		for (object => color in backgrounds)
			if (object.opaqueBackground != color) return true;
		for (filter => revision in bevels)
			if (revision.hasChanged(filter)) return true;
		for (filter => revision in colorMatrices)
		{
			final active = filter.__hasFlightMatrix();
			if (active != (revision != null)) return true;
			if (!active) continue;
			for (i in 0...revision.length)
			{
				final value = filter.__matrix[i];
				if (value != revision[i] && !(Math.isNaN(value) && Math.isNaN(revision[i]))) return true;
			}
		}
		for (filter => revision in convolutions)
			if (revision.hasChanged(filter)) return true;
		for (filter => revision in glowShadows)
			if (revision.hasChanged(filter)) return true;
		for (filter => revision in appliedFilters)
			if (filter.__renderDirty || filter.__cairoRevision != revision) return true;
		#if openfl_flight_desktop_bitmap_version
		for (bitmap => revision in bitmaps)
			if (bitmap.__nativeBitmapGeneration != revision.generation || NativeBitmapOperations.getVersion(bitmap.__bitmap) != revision.version)
				return true;
		for (filter => revision in displacements)
			if (filter.mapBitmap != revision.map || FlightCairoDisplacement.finite(filter.mapPoint?.x ?? 0) != revision.x
				|| FlightCairoDisplacement.finite(filter.mapPoint?.y ?? 0) != revision.y || filter.componentX != revision.componentX
				|| filter.componentY != revision.componentY || FlightCairoDisplacement.finite(filter.scaleX) != revision.scaleX
				|| FlightCairoDisplacement.finite(filter.scaleY) != revision.scaleY || filter.mode != revision.mode
				|| filter.color != revision.color || FlightCairoDisplacement.finite(filter.alpha) != revision.alpha)
				return true;
		#end
		#if (openfl_flight_desktop_bitmap_version && !openfl_always_render)
		for (tilemap => revision in tilemaps)
			if (revision.hasChanged(tilemap)) return true;
		#else
		if (hasTilemap) return true;
		#end
		return false;
	}
}

@:noCompletion
typedef FlightCairoCache =
{
	final pixels:Bytes;
	final matrix:Matrix;
	final colorTransform:ColorTransform;
	final worldColor:ColorTransform;
	final revision:Int;
	final ratio:Float;
	final smoothing:Bool;
	final left:Int;
	final top:Int;
	final width:Int;
	final height:Int;
	final inputs:FlightCairoInputs;
	// The alpha baked before the alpha offset, or 1 when alpha applies at composite.
	final bakedAlpha:Float;
}

/** Composites software display-list draws and Cairo listeners into the same destination. **/
@:noCompletion
@:access(openfl.display.Bitmap)
@:access(openfl.display.BitmapData)
@:access(openfl.display.CairoRenderer)
@:access(openfl.display.DisplayObject)
@:access(openfl.display.DisplayObjectRenderer)
@:access(openfl.display.Graphics)
@:access(openfl.display.SimpleButton)
@:access(openfl.display.Stage)
@:access(openfl.display.Tile)
@:access(openfl.display.TileContainer)
@:access(openfl.display.Tilemap)
#if openfl_flight_desktop_bitmap_version
@:access(openfl.display.Shader)
#end
@:access(openfl.filters.ColorMatrixFilter)
@:access(openfl.filters.BevelFilter)
#if openfl_flight_desktop_filters
#end
@:access(openfl.geom.ColorTransform)
@:access(openfl.geom.Matrix)
@:access(openfl.geom.Transform)
#if openfl_flight_desktop_text_raster
@:access(openfl.text.TextField)
#end
class FlightCairoBitmapDraw
{
	private final context:CairoImageContext;
	private final bitmapTarget:BitmapData;
	private final renderer:CairoRenderer;
	private final rootSource:DisplayObject;
	private final rootMatrix:Matrix;
	private var inputs:FlightCairoInputs;
	private var colorCompensation:ColorTransform;
	private var consumeStageDirtiness:Bool = false;
	// BitmapData.draw follows Flash for group blends and masks. The Stage keeps OpenFL 9.5.2 rendering.
	private var followFlash:Bool = false;

	private function new(context:CairoImageContext, bitmapTarget:BitmapData, rootSource:DisplayObject, rootMatrix:Matrix,
			worldTransform:Matrix, blend:BlendMode, smoothing:Bool, ?renderer:CairoRenderer)
	{
		this.context = context;
		this.bitmapTarget = bitmapTarget;
		this.rootSource = rootSource;
		this.rootMatrix = rootMatrix;
		this.renderer = renderer ?? new CairoRenderer(context);
		this.renderer.__worldTransform = worldTransform;
		this.renderer.__overrideBlendMode = blend;
		this.renderer.__allowSmoothing = smoothing;
	}

	public static function draw(destination:BitmapData, source:DisplayObject, matrix:Matrix, colorTransform:ColorTransform,
			blend:BlendMode, clip:Rectangle, smoothing:Bool):Bool
	{
		if (destination.width <= 0 || destination.height <= 0) return false;
		final worldColor = getWorldColor(source);
		final compensation = invertColor(worldColor);
		if (inspect(source, true, false, worldColor, compensation) != DRAW_CAIRO) return false;
		// As in Flash, draw the source in its own space: from an identity, not through the inverse of its
		// place in the display list. A source scaled to 0 still draws, and its position cannot move its
		// edges. Its scrollRect is part of its content and stays.
		final root = new Matrix();
		final scrollRect = source.__scrollRect;
		scrollTransform(root, scrollRect);
		final transform = root.clone();
		transform.invert();
		if (matrix != null) transform.concat(matrix);
		if (scrollRect != null) transform.translate(-scrollRect.x, -scrollRect.y);
		final before = readPixels(destination);
		var context:CairoImageContext;
		try context = new CairoImageContext(destination.width, destination.height) catch (_:haxe.Exception) return false;
		final wasVisible = source.visible;
		if (!wasVisible) source.visible = true;
		var after:Bytes = null;
		try
		{
			context.replacePixels(before);
			if (clip != null)
			{
				context.rectangle(clip.x, clip.y, clip.width, clip.height);
				context.clip();
			}
			if (!smoothing) context.setAntialias(1); // CAIRO_ANTIALIAS_NONE
			final draw = new FlightCairoBitmapDraw(context, destination, source, root, transform, blend, smoothing);
			draw.colorCompensation = compensation;
			draw.followFlash = true;
			if (colorTransform == null)
				draw.drawNode(source, root, 1, NORMAL, false, worldColor);
			else
				draw.drawWithColorTransform(source, colorTransform);
			// The result goes to a buffer shared by every draw: it is filled only after this draw's nested draws ran,
			// and written to the bitmap before anything else draws
			after = drawnPixels(before.length);
			context.copyPixels(after);
		}
		catch (error:Dynamic)
		{
			if (!wasVisible) source.visible = false;
			context.close();
			throw error;
		}
		if (!wasVisible) source.visible = false;
		context.close();
		// What the draw changed is compared with the pixels it started from, not read from the bitmap again
		if (destination.__bitmap != null && after.compare(before) != 0)
			BitmapStorage.writeRegion(destination.__bitmap, new Rectangle(0, 0, destination.width, destination.height), after);
		return true;
	}

	public static function canDrawStage(stage:Stage):Bool
	{
		return inspect(stage, true, false, combineColor(stage, null), null) != DRAW_UNSUPPORTED;
	}

	public static function drawStage(context:CairoImageContext, renderer:CairoRenderer, stage:Stage, inputs:FlightCairoInputs, dirty:Bool):Void
	{
		context.identityMatrix();
		context.resetClip();
		context.newPath();
		context.setOperator(1); // CAIRO_OPERATOR_SOURCE
		setBackgroundColor(context, stage.color);
		context.paint();
		context.setOperator(2); // CAIRO_OPERATOR_OVER
		renderer.__blendMode = NORMAL;

		final matrix = stage.__getRenderTransform();
		final draw = new FlightCairoBitmapDraw(context, null, stage, matrix, @:privateAccess stage.__displayMatrix, null,
			stage.quality != StageQuality.LOW, renderer);
		draw.inputs = inputs;
		draw.consumeStageDirtiness = dirty;
		renderer.__stage = stage;
		renderer.__pixelRatio = stage.window.scale;
		context.save();
		// Pending changes made by callbacks belong to the next frame.
		stage.__showCairoFrameDirtiness = dirty;
		try
		{
			draw.drawNode(stage, matrix, 1, NORMAL, false, combineColor(stage, null));
		}
		catch (error:Dynamic)
		{
			stage.__showCairoFrameDirtiness = false;
			context.restore();
			throw error;
		}
		stage.__showCairoFrameDirtiness = false;
		context.restore();
	}

	private function drawWithColorTransform(source:DisplayObject, colorTransform:ColorTransform):Void
	{
		final bounds = new Rectangle();
		source.__getBounds(bounds, new Matrix());
		if (bounds.isEmpty()) return;
		final copy = new BitmapData(Math.ceil(bounds.width), Math.ceil(bounds.height), true, 0);
		try
		{
			copy.draw(source, new Matrix(1, 0, 0, 1, -bounds.x, -bounds.y));
			transformColors(copy, colorTransform);
			final placement = new Matrix(1, 0, 0, 1, bounds.x, bounds.y);
			placement.concat(rootMatrix);
			renderer.__setBlendMode(NORMAL);
			renderer.applyMatrix(placement);
			drawImage(copy, 1, renderer.__allowSmoothing);
		}
		catch (error:Dynamic)
		{
			copy.dispose();
			throw error;
		}
		copy.dispose();
	}

	private static inline function transformColors(bitmap:BitmapData, transform:ColorTransform):Void
		DisplayFilterChain.transformColors(bitmap, transform);

	private static inline var DRAW_UNSUPPORTED = -1;
	private static inline var DRAW_DEFAULT = 0;
	private static inline var DRAW_CAIRO = 1;

	private static function inspect(source:DisplayObject, root:Bool, cached:Bool, worldColor:ColorTransform,
			compensation:ColorTransform):Int
	{
		if (!root && (!source.visible || source.alpha <= 0 || source.__isMask)) return DRAW_DEFAULT;
		if (!isCairoDrawable(source))
		{
			#if !openfl_flight_desktop_text_raster
			if (source is TextField) return DRAW_UNSUPPORTED;
			#end
			final video = Std.downcast(source, Video);
			return video != null && video.videoWidth > 0 && video.videoHeight > 0 ? DRAW_UNSUPPORTED : DRAW_DEFAULT;
		}
		#if !openfl_flight_desktop_graphics_raster
		if (source.__graphics != null) return DRAW_UNSUPPORTED;
		#end
		final button = Std.downcast(source, SimpleButton);
		final tilemap = Std.downcast(source, Tilemap);
		#if openfl_flight_desktop_text_raster
		final text = Std.downcast(source, TextField);
		if (text != null) text.__resolveAutoSize();
		#end
		final cacheAsBitmap = source.cacheAsBitmap;
		final colorTransform = combineTransforms(worldColor, compensation);
		final tinted = colorTransform != null;
		final needsCache = cacheAsBitmap || (button == null && tinted);
		if (needsCache)
		{
			cached = true;
			#if !openfl_flight_desktop_bitmap_version
			if (source.__filters != null)
				for (filter in source.__filters)
					if (filter is DisplacementMapFilter) return DRAW_UNSUPPORTED;
			#end
		}
		#if !openfl_flight_desktop_bitmap_version
		if (cached && source is Bitmap) return DRAW_UNSUPPORTED;
		#end
		var state = (source.hasEventListener(RenderEvent.RENDER_CAIRO) || source is Bitmap || button != null || tilemap != null
			|| source.__mask != null || source.__scrollRect != null || source.opaqueBackground != null || cacheAsBitmap || tinted
			#if openfl_flight_desktop_graphics_raster || (source.__graphics != null && source.__graphics.__visible) #end
			#if openfl_flight_desktop_text_raster || text != null #end) ? DRAW_CAIRO : DRAW_DEFAULT;
		if (button != null)
		{
			final current = button.__currentState;
			if (current == null || button.alpha <= 0) return DRAW_DEFAULT;
			if (current.__renderParent == null) return state;
			final childCompensation = needsCache ? invertColor(colorTransform) : compensation;
			final currentState = inspect(current, false, cached, childColor(current, source, worldColor), childCompensation);
			return currentState == DRAW_DEFAULT ? state : currentState;
		}
		if (source.__children != null)
		{
			final childCompensation = needsCache ? invertColor(colorTransform) : compensation;
			for (child in source.__children)
			{
				final childState = inspect(child, false, cached, childColor(child, source, worldColor), childCompensation);
				if (childState == DRAW_UNSUPPORTED) return DRAW_UNSUPPORTED;
				if (childState == DRAW_CAIRO) state = DRAW_CAIRO;
			}
		}
		return state;
	}

	private static inline function isPassThroughFilter(filter:BitmapFilter):Bool
		return DisplayFilterChain.isPassThroughFilter(filter);

	private static inline function isCairoDrawable(source:DisplayObject):Bool
	{
		return source is Bitmap || source is DisplayObjectContainer || source is Shape || source is SimpleButton || source is StaticText || source is Tilemap
			#if openfl_flight_desktop_text_raster || source is TextField #end;
	}

	private static inline function hasColorTransform(source:DisplayObject):Bool
	{
		return source.__objectTransform != null && !source.__objectTransform.__colorTransform.__isDefault(true);
	}

	private static function combineColor(source:DisplayObject, inherited:ColorTransform):ColorTransform
	{
		if (!hasColorTransform(source)) return inherited;
		final local = source.__objectTransform.__colorTransform;
		return inherited == null ? local.__clone() : combineTransforms(local, inherited);
	}

	private static function combineTransforms(local:ColorTransform, inherited:ColorTransform):ColorTransform
	{
		if (local == null) return inherited;
		if (inherited == null) return local;
		final color = local.__clone();
		color.__combine(inherited);
		return color.__isDefault(true) ? null : color;
	}

	private static function getWorldColor(source:DisplayObject):ColorTransform
	{
		var color:ColorTransform = null;
		var object = source;
		while (object != null)
		{
			if (hasColorTransform(object))
			{
				final local = object.__objectTransform.__colorTransform;
				if (color == null) color = local.__clone();
				else color.__combine(local);
			}
			object = object.__renderParent ?? object.parent;
		}
		return color != null && color.__isDefault(true) ? null : color;
	}

	private static inline function childColor(child:DisplayObject, parent:DisplayObject, inherited:ColorTransform):ColorTransform
	{
		return child.__renderParent != null && child.__renderParent != parent ? getWorldColor(child) : combineColor(child, inherited);
	}

	private static function invertColor(color:ColorTransform):ColorTransform
	{
		if (color == null) return null;
		final inverted = color.__clone();
		inverted.__invert();
		return inverted.__isDefault(true) ? null : inverted;
	}

	private static inline function sameColor(first:ColorTransform, second:ColorTransform):Bool
	{
		return first == null ? second == null : first.__equals(second, true);
	}

	private function drawNode(source:DisplayObject, matrix:Matrix, alpha:Float, inheritedBlend:BlendMode, cacheRoot:Bool = false,
			?worldColor:ColorTransform, grouped:Bool = false):Void
	{
		if (!isCairoDrawable(source)) return;
		// Inside its own group a blended container draws its content normally; the group carries its clips and blend.
		final blend = grouped ? NORMAL : source.blendMode == NORMAL ? inheritedBlend : source.blendMode;
		final scrollRect = grouped ? null : source.__scrollRect;
		final mask = cacheRoot || grouped ? null : source.__mask;
		final maskMatrix = mask == null ? null : getMaskMatrix(mask);
		if (inputs != null && mask != null) inputs.recordDisplayObject(mask);
		final button = Std.downcast(source, SimpleButton);
		final current = button?.__currentState;
		if (button != null && (current == null || alpha <= 0)) return;
		if (inputs != null) inputs.recordBackground(source);
		final colorTransform = cacheRoot ? null : combineTransforms(worldColor, colorCompensation);
		final cached = !cacheRoot && !grouped && (source.cacheAsBitmap || (button == null && colorTransform != null))
			&& drawCache(source, matrix, alpha, blend, mask, maskMatrix, colorTransform, worldColor);
		if (!cached && !cacheRoot && !grouped && followFlash && button == null && renderer.__overrideBlendMode == null
			&& source is DisplayObjectContainer && source.blendMode != NORMAL && source.blendMode != LAYER)
		{
			drawGroup(source, matrix, alpha, worldColor, scrollRect, mask, maskMatrix);
			return;
		}
		if (button != null)
		{
			if (!cached && current.__renderParent != null)
			{
				inputs?.recordDisplayObject(current);
				if (isCairoDrawable(current))
				{
					final previousBlend = pushClips(scrollRect, matrix, mask, maskMatrix);
					drawChild(current, source, matrix, alpha, blend, worldColor);
					popClips(scrollRect, mask, previousBlend);
				}
			}
			drawEvent(source, matrix, blend, scrollRect, mask, maskMatrix);
			return;
		}
		if (!cached && !cacheRoot && source.opaqueBackground != null)
		{
			final width = source.width;
			final height = source.height;
			if (width > 0 && height > 0 && alpha > 0)
			{
				renderer.__setBlendMode(blend);
				final previousBlend = pushClips(scrollRect, matrix, mask, maskMatrix);
				renderer.applyMatrix(matrix);
				context.newPath();
				context.rectangle(0, 0, width, height);
				setBackgroundColor(context, source.opaqueBackground);
				context.fill();
				popClips(scrollRect, mask, previousBlend);
			}
		}
		#if openfl_flight_desktop_graphics_raster
		if (!cached && source.__graphics != null && source.__graphics.__visible)
		{
			renderer.__setBlendMode(blend);
			final previousBlend = pushClips(scrollRect, matrix, mask, maskMatrix);
			drawGraphics(source.__graphics, matrix, alpha);
			popClips(scrollRect, mask, previousBlend);
		}
		#end
		if (!cached && source is Bitmap)
		{
			final bitmap:Bitmap = cast source;
			if (bitmap.bitmapData != null && bitmap.bitmapData.__bitmap != null && bitmap.bitmapData.width > 0 && bitmap.bitmapData.height > 0)
			{
				renderer.__setBlendMode(blend);
				final previousBlend = pushClips(scrollRect, matrix, mask, maskMatrix);
				renderer.applyMatrix(matrix);
				drawImage(bitmap.bitmapData, alpha, renderer.__allowSmoothing && bitmap.smoothing);
				popClips(scrollRect, mask, previousBlend);
				renderer.__setBlendMode(NORMAL);
			}
		}
		final tilemap = Std.downcast(source, Tilemap);
		if (!cached && tilemap != null)
		{
			if (inputs != null) inputs.recordTilemap(tilemap);
			if (tilemap.numTiles > 0 && tilemap.__width > 0 && tilemap.__height > 0)
			{
				final previousBlend = pushClips(scrollRect, matrix, mask, maskMatrix);
				drawTilemap(tilemap, matrix, alpha, blend);
				popClips(scrollRect, mask, previousBlend);
			}
		}
		#if openfl_flight_desktop_text_raster
		final text = Std.downcast(source, TextField);
		if (!cached && text != null)
		{
			renderer.__setBlendMode(blend);
			final previousBlend = pushClips(scrollRect, matrix, mask, maskMatrix);
			drawText(text, matrix, alpha);
			popClips(scrollRect, mask, previousBlend);
		}
		#end
		drawEvent(source, matrix, blend, scrollRect, mask, maskMatrix);
		if (!cached && source.__children != null)
		{
			final previousBlend = pushClips(scrollRect, matrix, mask, maskMatrix);
			for (child in source.__children)
			{
				drawChild(child, source, matrix, alpha, blend, worldColor);
				if (consumeStageDirtiness) child.__cairoFrameDirty = false;
			}
			popClips(scrollRect, mask, previousBlend);
		}
	}

	// Flash composites a blended container as one group over the backdrop.
	private function drawGroup(source:DisplayObject, matrix:Matrix, alpha:Float, worldColor:ColorTransform, scrollRect:Rectangle,
			mask:DisplayObject, maskMatrix:Matrix):Void
	{
		// Cairo restores the operator with the group, so the renderer's record of it is restored too.
		final savedBlend = renderer.__blendMode;
		context.pushGroup();
		try drawNode(source, matrix, alpha, NORMAL, false, worldColor, true) catch (error:Dynamic)
		{
			context.popGroupToSource();
			renderer.__blendMode = savedBlend;
			throw error;
		}
		context.popGroupToSource();
		renderer.__blendMode = savedBlend;
		final previousBlend = pushClips(scrollRect, matrix, mask, maskMatrix);
		renderer.__setBlendMode(source.blendMode);
		context.paint();
		popClips(scrollRect, mask, previousBlend);
		renderer.__setBlendMode(NORMAL);
	}

	private function drawChild(child:DisplayObject, parent:DisplayObject, matrix:Matrix, alpha:Float, blend:BlendMode,
			inheritedColor:ColorTransform):Void
	{
		if (!child.visible || child.alpha <= 0 || child.__isMask) return;
		final childMatrix = child.__transform.clone();
		var ancestor = child.__renderParent;
		if (ancestor == null || ancestor == parent)
		{
			childMatrix.concat(matrix);
			scrollTransform(childMatrix, child.__scrollRect);
		}
		else
		{
			// A shared button state keeps its render parent's placement across display-list visits.
			alpha = 1;
			blend = NORMAL;
			inheritedColor = getWorldColor(ancestor);
			scrollTransform(childMatrix, child.__scrollRect);
			while (ancestor != null)
			{
				inputs?.recordDisplayObject(ancestor);
				if (blend == NORMAL) blend = ancestor.blendMode;
				if (ancestor == rootSource)
				{
					childMatrix.concat(rootMatrix);
					break;
				}
				final local = ancestor.__transform.clone();
				scrollTransform(local, ancestor.__scrollRect);
				childMatrix.concat(local);
				alpha *= ancestor.alpha;
				ancestor = ancestor.__renderParent ?? ancestor.parent;
			}
		}
		drawNode(child, childMatrix, alpha * child.alpha, blend, false, combineColor(child, inheritedColor));
	}

	private function drawEvent(source:DisplayObject, matrix:Matrix, blend:BlendMode, scrollRect:Rectangle, mask:DisplayObject, maskMatrix:Matrix):Void
	{
		if (!source.hasEventListener(RenderEvent.RENDER_CAIRO)) return;
		renderer.__setBlendMode(blend);
		final previousBlend = pushClips(scrollRect, matrix, mask, maskMatrix);
		renderer.__renderEvent(source, matrix);
		popClips(scrollRect, mask, previousBlend);
	}

	#if openfl_flight_desktop_text_raster
	private function drawText(text:TextField, matrix:Matrix, alpha:Float):Void
	{
		final width = text.__fieldWidth;
		final height = text.__fieldHeight;
		if (!Math.isFinite(width) || !Math.isFinite(height) || width <= 0 || height <= 0) return;
		if (text.length == 0 && !text.background && !text.border && !text.__desktopCaretActive) return;
		// Keep the text canvas within its pixel limit while preserving the field's aspect ratio.
		final ratio = Math.min(#if (openfl_disable_hdpi || openfl_disable_hdpi_textfield) 1 #else renderer.__pixelRatio #end,
			4096 / Math.max(width, height));
		final rasterWidth = Std.int(Math.max(1, Math.min(4096, Math.ceil(width * ratio))));
		final rasterHeight = Std.int(Math.max(1, Math.min(4096, Math.ceil(height * ratio))));
		final monochrome = text.antiAliasType == ADVANCED && text.sharpness == 400;
		// Outline passes draw unchanged text repeatedly with different placement matrices.
		final cacheable = bitmapTarget != null && rasterWidth * rasterHeight <= 65536 && text.type == TextFieldType.DYNAMIC && !text.selectable;
		final revision = text.__desktopCacheRevision;
		final appearance = cacheable ? flight.Node.getNodeAppearanceRevision(text.__flightText) : 0;
		final fonts = @:privateAccess Font.__registryRevision;
		var raster = text.__desktopBitmapTextRaster;
		if (!cacheable || raster == null || raster.revision != revision || raster.appearance != appearance || raster.fonts != fonts
			|| raster.ratio != ratio || raster.monochrome != monochrome || raster.image.width != rasterWidth || raster.image.height != rasterHeight)
		{
			raster?.image.close();
			text.__desktopBitmapTextRaster = null;
			final pixels = Bytes.alloc(rasterWidth * rasterHeight * 4);
			if (!FlightDesktopText.rasterize(text.__flightText, pixels, rasterWidth, rasterHeight, ratio, monochrome))
				throw new haxe.Exception("Flight could not rasterize the TextField into a Cairo image.");
			final image = new CairoImageContext(rasterWidth, rasterHeight);
			try image.replacePixels(pixels) catch (error:Dynamic)
			{
				image.close();
				throw error;
			}
			raster = {revision: revision, appearance: appearance, fonts: fonts, ratio: ratio, monochrome: monochrome, image: image};
			if (cacheable) text.__desktopBitmapTextRaster = raster;
		}
		final placement = new Matrix(1 / ratio, 0, 0, 1 / ratio, text.__offsetX, text.__offsetY);
		placement.concat(matrix);
		try
		{
			renderer.applyMatrix(placement);
			context.paintImage(raster.image, alpha, renderer.__allowSmoothing);
		}
		catch (error:Dynamic)
		{
			if (!cacheable) raster.image.close();
			throw error;
		}
		if (!cacheable) raster.image.close();
	}
	#end

	private function drawTilemap(tilemap:Tilemap, matrix:Matrix, alpha:Float, blend:BlendMode):Void
	{
		final images = new ObjectMap<BitmapData, CairoImageContext>();
		final previousBlend = renderer.__blendMode;
		context.save();
		try
		{
			renderer.__setBlendMode(blend);
			renderer.applyMatrix(matrix);
			context.newPath();
			context.rectangle(0, 0, tilemap.__width, tilemap.__height);
			context.clip();
			drawTiles(tilemap.__group, tilemap, matrix, tilemap.tileset, alpha, blend, null, images);
		}
		catch (error:Dynamic)
		{
			context.restore();
			renderer.__blendMode = previousBlend;
			for (image in images) image.close();
			throw error;
		}
		context.restore();
		renderer.__blendMode = previousBlend;
		for (image in images) image.close();
	}

	private function drawTiles(group:TileContainer, tilemap:Tilemap, matrix:Matrix, inheritedTileset:Tileset, alpha:Float, blend:BlendMode,
			inheritedColor:ColorTransform, images:ObjectMap<BitmapData, CairoImageContext>):Void
	{
		for (tile in group.__tiles)
		{
			if (!tile.visible || tile.alpha * alpha <= 0) continue;
			final tileMatrix = new Matrix(1, 0, 0, 1, -tile.originX, -tile.originY);
			tileMatrix.concat(tile.matrix);
			tileMatrix.concat(matrix);
			final tileset = tile.tileset ?? inheritedTileset;
			final tileAlpha = tilemap.tileAlphaEnabled ? tile.alpha * alpha : 1;
			final tileBlend = tilemap.tileBlendModeEnabled && tile.__blendMode != null ? tile.__blendMode : blend;
			final tileColor = tilemap.tileColorTransformEnabled ? TileNodes.combineColor(inheritedColor, tile.__colorTransform) : null;
			if (tile.__length > 0)
			{
				drawTiles(cast tile, tilemap, tileMatrix, tileset, tileAlpha, tileBlend, tileColor, images);
				continue;
			}
			final bitmap = tileset?.bitmapData;
			if (bitmap == null || bitmap.__bitmap == null || bitmap.width <= 0 || bitmap.height <= 0) continue;
			final rect = tile.id == -1 ? tile.__rect : tileset.getRect(tile.id);
			if (rect == null || rect.isEmpty()) continue;
			var image = images.get(bitmap);
			if (image == null)
			{
				image = new CairoImageContext(bitmap.width, bitmap.height);
				images.set(bitmap, image);
				if (bitmap != bitmapTarget) image.replacePixels(readPixels(bitmap));
			}
			if (bitmap == bitmapTarget)
			{
				final pixels = Bytes.alloc(bitmap.width * bitmap.height * 4);
				context.copyPixels(pixels);
				image.replacePixels(pixels);
			}
			renderer.__setBlendMode(tileBlend);
			final smoothing = renderer.__allowSmoothing && tilemap.smoothing;
			if (tileColor != null && !tileColor.__isDefault(false))
			{
				drawColoredTile(image, rect, tileMatrix, tileAlpha, tileColor, smoothing);
				continue;
			}
			renderer.applyMatrix(tileMatrix);
			context.save();
			context.newPath();
			context.rectangle(0, 0, rect.width, rect.height);
			context.clip();
			context.translate(-rect.x, -rect.y);
			context.paintImage(image, tileAlpha, smoothing);
			context.restore();
		}
	}

	private function drawColoredTile(image:CairoImageContext, rect:Rectangle, matrix:Matrix, alpha:Float, color:ColorTransform, smoothing:Bool):Void
	{
		final device = matrix.clone();
		if (renderer.__worldTransform != null) device.concat(renderer.__worldTransform);
		if (renderer.__roundPixels)
		{
			device.tx = Math.round(device.tx);
			device.ty = Math.round(device.ty);
		}
		final bounds = DisplayObject.__transformRectangle(new Rectangle(0, 0, rect.width, rect.height), device)
			.intersection(new Rectangle(0, 0, context.width, context.height));
		if (bounds.isEmpty()) return;
		final left = Math.floor(bounds.x);
		final top = Math.floor(bounds.y);
		final surface = new CairoImageContext(Math.ceil(bounds.right) - left, Math.ceil(bounds.bottom) - top);
		try
		{
			if (!renderer.__allowSmoothing) surface.setAntialias(1);
			surface.setMatrix(device.a, device.b, device.c, device.d, device.tx - left, device.ty - top);
			surface.rectangle(0, 0, rect.width, rect.height);
			surface.clip();
			surface.translate(-rect.x, -rect.y);
			surface.paintImage(image, 1, smoothing);
			final pixels = Bytes.alloc(surface.width * surface.height * 4);
			surface.copyPixels(pixels);
			colorTilePixels(pixels, alpha, color);
			surface.replacePixels(pixels);
			context.save();
			context.identityMatrix();
			context.translate(left, top);
			try context.paintImage(surface, 1, false) catch (error:Dynamic)
			{
				context.restore();
				throw error;
			}
			context.restore();
		}
		catch (error:Dynamic)
		{
			surface.close();
			throw error;
		}
		surface.close();
	}

	private static function colorTilePixels(pixels:Bytes, alpha:Float, transform:ColorTransform):Void
	{
		final opacity = Math.max(0, Math.min(1, alpha)) * transform.alphaMultiplier;
		for (i in 0...Std.int(pixels.length / 4))
		{
			final offset = i * 4;
			final coverage = pixels.get(offset + 3);
			if (coverage == 0) continue;
			final output = Math.max(0, Math.min(255, coverage * opacity + transform.alphaOffset));
			final straight = 255 / coverage;
			final premultiplied = output / 255;
			pixels.set(offset, tileColorChannel(pixels.get(offset) * straight, transform.redMultiplier, transform.redOffset, premultiplied));
			pixels.set(offset + 1, tileColorChannel(pixels.get(offset + 1) * straight, transform.greenMultiplier, transform.greenOffset, premultiplied));
			pixels.set(offset + 2, tileColorChannel(pixels.get(offset + 2) * straight, transform.blueMultiplier, transform.blueOffset, premultiplied));
			pixels.set(offset + 3, Math.round(output));
		}
	}

	private static inline function tileColorChannel(channel:Float, multiplier:Float, offset:Float, alpha:Float):Int
		return Math.round(Math.max(0, Math.min(255, channel * multiplier + offset)) * alpha);

	private function drawCache(source:DisplayObject, matrix:Matrix, alpha:Float, blend:BlendMode, mask:DisplayObject, maskMatrix:Matrix,
			colorTransform:ColorTransform, worldColor:ColorTransform):Bool
	{
		final explicit = source.__cacheAsBitmapMatrix;
		final basis = explicit == null ? matrix.clone() : explicit.clone();
		basis.tx = basis.ty = 0;
		final ratio = renderer.__pixelRatio;
		final smoothing = renderer.__allowSmoothing;
		// Flash multiplies alpha before adding alphaOffset, so a draw with an alpha offset bakes alpha into
		// the cache. OpenFL 9.5.2's Cairo Stage adds the offset first and multiplies at composite.
		final bakedAlpha = followFlash && colorTransform != null && colorTransform.alphaOffset != 0 ? Math.max(0, Math.min(1, alpha)) : 1.0;
		var cache = renderer.__stage == null ? null : source.__cairoCache;
		if (cache == null || cache.revision != source.__desktopCacheRevision || cache.ratio != ratio || cache.smoothing != smoothing
			|| cache.bakedAlpha != bakedAlpha
			|| !basis.equals(cache.matrix) || !sameColor(colorTransform, cache.colorTransform) || !sameColor(worldColor, cache.worldColor)
			|| cache.inputs.hasChanged())
		{
			cache = bakeCache(source, matrix, basis, ratio, smoothing, colorTransform, worldColor, bakedAlpha);
			if (cache == null) return false;
			if (renderer.__stage != null) source.__cairoCache = cache;
		}
		if (inputs != null && cache.inputs != null) inputs.include(cache.inputs);

		final placement = new Matrix();
		if (explicit != null)
		{
			placement.copyFrom(basis);
			placement.invert();
			placement.concat(matrix);
		}
		else
		{
			placement.tx = matrix.tx;
			placement.ty = matrix.ty;
		}
		placement.a /= ratio;
		placement.d /= ratio;
		placement.tx += cache.left;
		placement.ty += cache.top;
		renderer.__setBlendMode(blend);
		if (followFlash && mask != null && source.cacheAsBitmap && mask.cacheAsBitmap)
		{
			paintAlphaMasked(cache, placement, bakedAlpha == 1 ? alpha : 1, smoothing, mask, maskMatrix);
			return true;
		}
		final previousBlend = pushClips(null, matrix, mask, maskMatrix);
		renderer.applyMatrix(placement);
		try paintPixels(cache.pixels, cache.width, cache.height, bakedAlpha == 1 ? alpha : 1, smoothing) catch (error:Dynamic)
		{
			popClips(null, mask, previousBlend);
			throw error;
		}
		popClips(null, mask, previousBlend);
		return true;
	}

	// Flash masks by alpha when both the mask and the masked object cache as bitmaps.
	private function paintAlphaMasked(cache:FlightCairoCache, placement:Matrix, alpha:Float, smoothing:Bool, mask:DisplayObject,
			maskMatrix:Matrix):Void
	{
		final layer = renderMaskLayer(mask, maskMatrix);
		final savedBlend = renderer.__blendMode;
		try
		{
			context.pushGroup();
			try
			{
				renderer.__setBlendModeCairo(context, NORMAL);
				renderer.applyMatrix(placement);
				paintPixels(cache.pixels, cache.width, cache.height, alpha, smoothing);
			}
			catch (error:Dynamic)
			{
				context.popGroupToSource();
				throw error;
			}
			// The group restores the caller's blend operator for the masked composite.
			context.popGroupToSource();
			renderer.__blendMode = savedBlend;
			context.save();
			context.identityMatrix();
			context.maskSurface(layer, 0, 0);
			context.restore();
		}
		catch (error:Dynamic)
		{
			renderer.__blendMode = savedBlend;
			layer.close();
			throw error;
		}
		layer.close();
	}

	// Renders the mask at its own placement into a surface the size of the current target.
	private function renderMaskLayer(mask:DisplayObject, maskMatrix:Matrix):CairoImageContext
	{
		final layer = new CairoImageContext(context.width, context.height);
		final wasMask = mask.__isMask;
		try
		{
			if (!renderer.__allowSmoothing) layer.setAntialias(1); // CAIRO_ANTIALIAS_NONE
			final draw = new FlightCairoBitmapDraw(layer, null, rootSource, rootMatrix, renderer.__worldTransform, null, renderer.__allowSmoothing);
			draw.renderer.__stage = renderer.__stage;
			draw.renderer.__pixelRatio = renderer.__pixelRatio;
			draw.followFlash = true;
			final worldColor = getWorldColor(mask);
			draw.colorCompensation = invertColor(worldColor);
			mask.__isMask = false;
			draw.drawNode(mask, maskMatrix, 1, NORMAL, false, worldColor);
		}
		catch (error:Dynamic)
		{
			mask.__isMask = wasMask;
			layer.close();
			throw error;
		}
		mask.__isMask = wasMask;
		return layer;
	}

	private function bakeCache(source:DisplayObject, matrix:Matrix, basis:Matrix, ratio:Float, smoothing:Bool,
			colorTransform:ColorTransform, worldColor:ColorTransform, bakedAlpha:Float = 1):FlightCairoCache
	{
		final bounds = new Rectangle();
		source.__getFilterBounds(bounds, basis);
		if (bounds.isEmpty()) return null;
		if (source.__filters != null)
		{
			var artwork:Rectangle = null;
			for (filter in source.__filters)
			{
				final bevel = Std.downcast(filter, BevelFilter);
				if (bevel == null || bevel.type == "inner") continue;
				if (artwork == null)
				{
					artwork = new Rectangle();
					source.__getRenderBounds(artwork, basis);
				}
				// Both shifted samples contribute outside the original artwork.
				final padding = bevel.__getRasterPadding();
				final expanded = artwork.clone();
				expanded.inflate(padding.x, padding.y);
				bounds.copyFrom(bounds.union(expanded));
			}
		}
		final width = Math.ceil((bounds.width + 1) * ratio);
		final height = Math.ceil((bounds.height + 1) * ratio);
		final left = bounds.x > 0 ? Math.ceil(bounds.x) : Math.floor(bounds.x);
		final top = bounds.y > 0 ? Math.ceil(bounds.y) : Math.floor(bounds.y);
		final revision = source.__desktopCacheRevision;
		final transform = matrix.clone();
		transform.invert();
		transform.concat(basis);
		transform.translate(-left, -top);
		transform.scale(ratio, ratio);
		var image:CairoImageContext;
		try image = new CairoImageContext(width, height) catch (_:haxe.Exception) return null;
		var pixels:Bytes;
		final cacheInputs = renderer.__stage == null ? null : new FlightCairoInputs();
		try
		{
			pixels = Bytes.alloc(width * height * 4);
			if (!smoothing) image.setAntialias(1); // CAIRO_ANTIALIAS_NONE
			if (source.opaqueBackground != null)
			{
				setBackgroundColor(image, source.opaqueBackground);
				image.paint();
			}
			final draw = new FlightCairoBitmapDraw(image, null, source, matrix, transform, null, smoothing);
			draw.renderer.__stage = renderer.__stage;
			draw.renderer.__pixelRatio = ratio;
			draw.inputs = cacheInputs;
			draw.followFlash = followFlash;
			// OpenFL uses the inverse of this cache's effective color for the next raster pass.
			draw.colorCompensation = invertColor(colorTransform);
			draw.drawNode(source, matrix, 1, NORMAL, true, worldColor);
			image.copyPixels(pixels);
		}
		catch (error:Dynamic)
		{
			image.close();
			throw error;
		}
		image.close();
		final color = colorTransform?.__clone();
		if (source.__filters != null || color != null)
		{
			final bitmap = new BitmapData(width, height, true, 0);
			final origin = new Point();
			try
			{
				writePixels(bitmap, pixels);
				if (source.__filters != null)
					DisplayFilterChain.apply(bitmap, source, basis, left, top, ratio, Math.ceil(bounds.width * ratio), Math.ceil(bounds.height * ratio),
						cacheInputs);
				if (color != null)
				{
					color.alphaMultiplier = bakedAlpha;
					transformColors(bitmap, color);
				}
				pixels = readPixels(bitmap);
			}
			catch (error:Dynamic)
			{
				bitmap.dispose();
				throw error;
			}
			bitmap.dispose();
		}
		return {
			pixels: pixels, matrix: basis, colorTransform: color, worldColor: worldColor, revision: revision, ratio: ratio, smoothing: smoothing,
			left: left, top: top, width: width, height: height,
			inputs: cacheInputs, bakedAlpha: bakedAlpha
		};
	}

	private function getMaskMatrix(mask:DisplayObject):Matrix
	{
		if (mask == rootSource) return rootMatrix;
		if (mask.stage != null && rootSource.stage != null && !isDescendant(mask, rootSource))
		{
			// a mask elsewhere on the stage keeps its place relative to the source
			final sourceWorld = rootSource.__getRenderTransform().clone();
			if (sourceWorld.a * sourceWorld.d - sourceWorld.b * sourceWorld.c != 0)
			{
				final matrix = mask.__getRenderTransform().clone();
				sourceWorld.invert();
				matrix.concat(sourceWorld);
				matrix.concat(rootMatrix);
				return matrix;
			}
		}
		if (mask.stage != null && rootSource.stage == null) return mask.__getRenderTransform();

		final local = mask.__transform.clone();
		scrollTransform(local, mask.__scrollRect);
		final matrix = local.clone();
		var ancestor:DisplayObject = mask.parent;
		while (ancestor != null)
		{
			if (ancestor == rootSource)
			{
				matrix.concat(rootMatrix);
				return matrix;
			}
			final parentMatrix = ancestor.__transform.clone();
			scrollTransform(parentMatrix, ancestor.__scrollRect);
			matrix.concat(parentMatrix);
			ancestor = ancestor.parent;
		}
		return local;
	}

	private static function isDescendant(object:DisplayObject, ancestor:DisplayObject):Bool
	{
		var current = object.parent;
		while (current != null)
		{
			if (current == ancestor) return true;
			current = current.parent;
		}
		return false;
	}

	private static inline function setBackgroundColor(context:CairoImageContext, color:Int):Void
	{
		context.setSourceRGB((color >>> 16 & 0xFF) / 255, (color >>> 8 & 0xFF) / 255, (color & 0xFF) / 255);
	}

	private static function scrollTransform(matrix:Matrix, scrollRect:Rectangle):Void
	{
		if (scrollRect != null) matrix.__translateTransformed(-scrollRect.x, -scrollRect.y);
	}

	private function pushClips(scrollRect:Rectangle, matrix:Matrix, mask:DisplayObject, maskMatrix:Matrix):BlendMode
	{
		final previousBlend = renderer.__blendMode;
		if (scrollRect != null)
		{
			context.save();
			renderer.applyMatrix(matrix);
			context.newPath();
			context.rectangle(scrollRect.x, scrollRect.y, scrollRect.width, scrollRect.height);
			context.clip();
		}
		if (mask != null)
		{
			context.save();
			context.newPath();
			if (followFlash)
			{
				// Flash places each part of the mask by its own transform, and a Bitmap by its bitmap's size.
				FlightCairoMask.appendPlaced(context, mask, maskMatrix, renderer.applyMatrix.bind(_, null));
			}
			else
			{
				renderer.applyMatrix(maskMatrix);
				FlightCairoMask.append(context, mask);
			}
			context.clip();
		}
		return previousBlend;
	}

	private function popClips(scrollRect:Rectangle, mask:DisplayObject, previousBlend:BlendMode):Void
	{
		if (mask != null) context.restore();
		if (scrollRect != null) context.restore();
		// Cairo restores the operator along with the clip.
		if (mask != null || scrollRect != null) renderer.__blendMode = previousBlend;
	}

	#if openfl_flight_desktop_graphics_raster
	private function drawGraphics(graphics:Graphics, matrix:Matrix, alpha:Float):Void
	{
		#if openfl_flight_desktop_bitmap_version
		if (inputs != null)
		{
			for (record in graphics.__records)
			{
				switch (record.name)
				{
					case "beginBitmapFill", "lineBitmapStyle":
						inputs.recordBitmap(cast record.values[0]);
					case "beginShaderFill":
						final shader:Shader = cast record.values[0];
						final input = shader.__inputBitmapData[0];
						if (input != null) inputs.recordBitmap(input.input);
					default:
				}
			}
		}
		#end
		graphics.__syncScale9();
		final bounds = new Rectangle();
		graphics.__getBounds(bounds, new Matrix());
		if (bounds.isEmpty()) return;
		final scaled = graphics.__scale9Root;
		// A negative scale can leave the artwork hidden.
		if (scaled == null && graphics.__scale9Source != null) return;
		final transform = matrix.clone();
		var clip:Rectangle = null;
		if (scaled != null)
		{
			final local = flight.Node.getNodeLocalMatrix(scaled);
			transform.setTo(local.a, local.b, local.c, local.d, local.tx, local.ty);
			flight.Geometry.freeMatrix(local);
			transform.concat(matrix);
			final nativeBounds = flight.Geometry.createRectangle(0, 0, 0, 0);
			flight.Node.computeNodeRootLocalBoundsRectangle(nativeBounds, scaled);
			bounds.setTo(nativeBounds.x, nativeBounds.y, nativeBounds.width, nativeBounds.height);
			final nativeClip:flight.ClipRegion = cast scaled.node2dClip;
			if (nativeClip != null)
			{
				flight.Clip.getClipRegionBounds(nativeBounds, nativeClip);
				clip = new Rectangle(nativeBounds.x, nativeBounds.y, nativeBounds.width, nativeBounds.height);
				flight.Clip.freeClipRegionRef(nativeClip);
				bounds.copyFrom(bounds.intersection(clip));
			}
			flight.Geometry.freeRectangle(nativeBounds);
		}
		transform.concat(renderer.__worldTransform);
		final viewport = new Rectangle(0, 0, context.width, context.height);
		final device = DisplayObject.__transformRectangle(bounds, transform).intersection(viewport);
		if (device.isEmpty()) return;
		final left = Math.floor(device.x);
		final top = Math.floor(device.y);
		final width = Math.ceil(device.right) - left;
		final height = Math.ceil(device.bottom) - top;
		final rasterTransform = transform.clone();
		rasterTransform.translate(-left, -top);
		final pixels = Bytes.alloc(width * height * 4);
		rasterizeGraphics(graphics, scaled, pixels, width, height, rasterTransform);
		context.save();
		if (clip != null)
		{
			context.setMatrix(transform.a, transform.b, transform.c, transform.d, transform.tx, transform.ty);
			context.newPath();
			context.rectangle(clip.x, clip.y, clip.width, clip.height);
			context.clip();
		}
		context.identityMatrix();
		context.translate(left, top);
		try paintPixels(pixels, width, height, alpha, false) catch (error:Dynamic)
		{
			context.restore();
			throw error;
		}
		context.restore();
		renderer.applyMatrix(matrix);
		graphics.__acknowledgeRender(true, false);
	}

	private function rasterizeGraphics(graphics:Graphics, scaled:DisplayNode, pixels:Bytes, width:Int, height:Int, transform:Matrix):Void
	{
		final blends = graphics.__shapeBlendModes;
		final hasBackdrop = Lambda.exists(blends, mode -> FlightBlendGroups.backdropMode(mode) != null);
		var composition:CairoImageContext = null;
		var segment:CairoImageContext = null;
		try
		{
			if (hasBackdrop)
			{
				// The software Graphics surface samples the paint drawn by its own earlier commands.
				composition = new CairoImageContext(width, height);
				segment = new CairoImageContext(width, height);
			}
			for (index in 0...graphics.__shapeOwners.length)
			{
				if (hasBackdrop) pixels.fill(0, pixels.length, 0);
				final shape = scaled == null ? graphics.__shapeOwners[index].node : flight.Node.getNodeChildAt(scaled, index);
				final drawn = FlightDesktopGraphics.rasterize(shape, pixels, width, height, transform);
				if (scaled != null) flight.FlightNode.freeNullable(shape);
				if (!drawn) throw new haxe.Exception("Flight could not rasterize the Graphics into a Cairo image.");
				if (hasBackdrop)
				{
					segment.replacePixels(pixels);
					renderer.__setBlendModeCairo(cast composition, blends[index]);
					composition.paintImage(segment, 1, false);
				}
			}
			if (hasBackdrop) composition.copyPixels(pixels);
		}
		catch (error:Dynamic)
		{
			segment?.close();
			composition?.close();
			throw error;
		}
		segment?.close();
		composition?.close();
	}
	#end

	private function drawImage(bitmap:BitmapData, alpha:Float, smoothing:Bool):Void
	{
		#if openfl_flight_desktop_bitmap_version
		if (inputs != null) inputs.recordBitmap(bitmap);
		#end
		final pixels = bitmap == bitmapTarget ? Bytes.alloc(bitmap.width * bitmap.height * 4) : readPixels(bitmap);
		if (bitmap == bitmapTarget) context.copyPixels(pixels);
		paintPixels(pixels, bitmap.width, bitmap.height, alpha, smoothing);
	}

	private function paintPixels(pixels:Bytes, width:Int, height:Int, alpha:Float, smoothing:Bool):Void
	{
		final image = new CairoImageContext(width, height);
		try
		{
			image.replacePixels(pixels);
			context.paintImage(image, alpha, smoothing);
		}
		catch (error:Dynamic)
		{
			image.close();
			throw error;
		}
		image.close();
	}

	static var drawn:Bytes;

	// A buffer of exactly `length` bytes for a draw's result, kept between draws: Flixel's text borders draw a field
	// into its bitmap up to eight times, and each result was a fresh allocation the size of the bitmap
	private static function drawnPixels(length:Int):Bytes
	{
		if (drawn == null || drawn.length != length) drawn = Bytes.alloc(length);
		return drawn;
	}

	private static function readPixels(bitmap:BitmapData):Bytes
	{
		return BitmapStorage.readRegion(bitmap.__bitmap, 0, 0, bitmap.width, bitmap.height);
	}

	private static function writePixels(bitmap:BitmapData, pixels:Bytes):Void
	{
		final target = bitmap.__bitmap;
		if (target == null || pixels.length == 0 || pixels.compare(readPixels(bitmap)) == 0) return;
		BitmapStorage.writeRegion(target, new Rectangle(0, 0, bitmap.width, bitmap.height), pixels);
	}
}
#end
