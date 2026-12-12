package openfl.display._internal;

#if (openfl_flight_desktop_filters && (hl || cpp))
import flight.FlightNode;
import flight.GlRenderState;
import flight.SdlHostGlScene2DRenderProxies;
import flight.WgpuRenderState;
import haxe.io.Bytes;
import openfl.events.RenderEvent;
import openfl.display.BlendMode;
import openfl.display.DisplayObject;
import openfl.display.Graphics;
import openfl.display.Stage;
import openfl.display._internal.BitmapStorage.BitmapHandle;
import openfl.filters.BevelFilter;
import openfl.filters.BitmapFilter;
import openfl.filters.BlurFilter;
import openfl.filters.ColorMatrixFilter;
import openfl.filters.ConvolutionFilter;
import openfl.filters.DisplacementMapFilter;
import openfl.filters.DropShadowFilter;
import openfl.filters.GlowFilter;
import openfl.filters.ShaderFilter;
import openfl.geom.Rectangle;
import openfl.geom.ColorTransform;

#if hl
private typedef FilterHandle = hl.Bytes;
private typedef FilterBytes = hl.Bytes;
#else
private typedef FilterHandle = cpp.Star<cpp.Void>;
private typedef FilterBytes = cpp.Star<cpp.UInt8>;
#end

/** Collects per-object filter passes in child-first order for the Flight frame. **/
@:noCompletion
@:unreflective
@:access(openfl.display.BitmapData)
@:access(openfl.display.DisplayObject)
@:access(openfl.display.Graphics)
@:access(openfl.display.Stage)
@:access(openfl.geom.ColorTransform)
@:access(openfl.geom.Transform)
@:access(openfl.filters.BitmapFilter)
@:access(openfl.filters.BevelFilter)
@:access(openfl.filters.ColorMatrixFilter)
@:access(openfl.filters.ConvolutionFilter)
@:access(openfl.filters.ShaderFilter)
class FlightDesktopFilters
{
	private var handle:FilterHandle;
	private var bitmapCount = 0;

	public function new() {}

	public function prepareGl(state:GlRenderState, proxies:SdlHostGlScene2DRenderProxies, root:DisplayObject, renderEvents:Bool):Bool
	{
		collect(root, false, renderEvents);
		return handle == null || FilterAbi.prepareGl(handle, state, proxies);
	}

	#if openfl_flight_desktop_cached_render_events
	public function renderEventCacheHandle():FilterHandle return handle;
	#end

	public function prepareWgpu(state:WgpuRenderState, proxies:FilterHandle, root:DisplayObject):Bool
	{
		collect(root, true);
		return handle == null || FilterAbi.prepareWgpu(handle, state, proxies);
	}

	public function closeGl(state:GlRenderState):Void
	{
		if (handle != null) FilterAbi.closeGl(handle, state);
		handle = null;
	}

	public function closeWgpu(state:WgpuRenderState):Void
	{
		if (handle != null) FilterAbi.closeWgpu(handle, state);
		handle = null;
	}

	private function collect(source:DisplayObject, wgpu:Bool, renderEvents:Bool = false):Bool
	{
		if (source == null || !source.visible) return false;
		var containsEvents = renderEvents && source.hasEventListener(RenderEvent.RENDER_OPENGL);
		if (source.__children != null)
		{
			for (child in source.__children)
				if (collect(child, wgpu, renderEvents)) containsEvents = true;
		}

		final stage = source.stage;
		if (stage?.window != null && source.__graphics != null && !source.__isMask)
			collectGraphics(source.__graphics, stage);
		var passes:Array<Dynamic> = null;
		final extension = new Rectangle();
		if (source.__filters != null)
		{
			for (filter in source.__filters)
			{
				final pass = (filter is ShaderFilter) ? describeShader(cast filter, wgpu) : describe(filter, wgpu);
				if (pass == null) continue;
				if (passes == null) passes = [];
				passes.push(pass);
				final bevel = Std.downcast(filter, BevelFilter);
				if (bevel == null) filter.__expandFlightBounds(extension);
				else
				{
					final padding = bevel.__getRasterPadding();
					extension.inflate(padding.x, padding.y);
				}
			}
		}
		final group = !containsEvents && !source.cacheAsBitmap && stage?.window != null && FlightBlendGroups.required(source);
		final operation = !FlightBlendGroups.layerMask(source.blendMode) ? FlightBlendGroups.backdropMode(source.blendMode)
			: source.parent?.blendMode != BlendMode.LAYER ? "discard"
			: source.blendMode == BlendMode.ALPHA ? "openflAlpha" : "openflErase";
		if ((passes == null || passes.length == 0) && !source.__cacheAsBitmap && !group) return containsEvents;
		final matrix = group ? source.__getRenderTransform() : source.cacheAsBitmapMatrix;
		if (group) matrix.concat(stage.__displayMatrix);
		var alpha = source.alpha;
		var color:ColorTransform = null;
		if (group)
		{
			color = source.__objectTransform == null ? new ColorTransform() : source.transform.colorTransform;
			var ancestor:DisplayObject = source.parent;
			while (ancestor != null && !ancestor.cacheAsBitmap)
			{
				alpha *= ancestor.alpha;
				if (ancestor.__objectTransform != null) color.__combine(ancestor.__objectTransform.__colorTransform);
				ancestor = ancestor.parent;
			}
		}
		#if openfl_flight_desktop_cached_render_events
		final raster = containsEvents && matrix == null ? source.transform.matrix : null;
		#end
		addRequest(source.__flightNode, {
			passes: passes,
			padding: [-extension.x, -extension.y, extension.width + extension.x, extension.height + extension.y],
			matrix: matrix == null ? null : [matrix.a, matrix.b, matrix.c, matrix.d, matrix.tx, matrix.ty],
			group: group ? {
				alpha: alpha, width: stage.window.width * stage.window.scale, height: stage.window.height * stage.window.scale, operation: operation,
				color: [color.redMultiplier, color.greenMultiplier, color.blueMultiplier, color.redOffset, color.greenOffset, color.blueOffset, color.alphaOffset]
			} : null
			#if openfl_flight_desktop_cached_render_events
			, renderRevision: containsEvents ? source.__desktopCacheRevision : null
			, raster: raster == null ? null : [raster.a, raster.b, raster.c, raster.d]
			#end
		});
		bitmapCount = 0;
		return containsEvents;
	}

	private function collectGraphics(graphics:Graphics, stage:Stage):Void
	{
		final blends = graphics.__shapeBlendModes;
		final group = graphics.__scale9Root ?? graphics.__segmentRoot;
		var hasBackdrop = false;
		for (index in 0...blends.length)
		{
			final operation = FlightBlendGroups.backdropMode(blends[index]);
			if (operation == null) continue;
			hasBackdrop = true;
			if (group == null) break;
			final scaled = graphics.__scale9Root;
			final node = scaled == null ? graphics.__shapeOwners[index].node : flight.Node.getNodeChildAt(scaled, index);
			if (node == null) continue;
			addGraphicsRequest(node, stage, operation);
			if (scaled != null) flight.FlightNode.freeNullable(node);
		}
		if (hasBackdrop) addGraphicsRequest(group ?? graphics.__shapeOwners[0].node, stage, null);
	}

	private function addGraphicsRequest(node:DisplayNode, stage:Stage, operation:String):Void
	{
		final matrix = FlightDesktopDisplayNodes.getWorldTransform(node);
		matrix.concat(stage.__displayMatrix);
		final window = stage.window;
		addRequest(node, {
			matrix: [matrix.a, matrix.b, matrix.c, matrix.d, matrix.tx, matrix.ty],
			group: operation == null ? null : {
				alpha: 1, width: window.width * window.scale, height: window.height * window.scale, operation: operation,
				color: [1, 1, 1, 0, 0, 0, 0]
			}
		});
	}

	private function addRequest(node:DisplayNode, description:Dynamic):Void
	{
		final packet = Bytes.ofString(haxe.Json.stringify(description));
		final data:FilterBytes = #if hl packet.getData() #else cpp.Pointer.arrayElem(packet.getData(), 0).ptr #end;
		if (handle == null) handle = FilterAbi.create();
		FilterAbi.add(handle, node, data, packet.length);
	}

	private function describe(filter:BitmapFilter, wgpu:Bool):Dynamic
	{
		if (filter is ColorMatrixFilter)
		{
			final matrix:ColorMatrixFilter = cast filter;
			return matrix.__hasFlightMatrix() ? {kind: "matrix", matrix: matrix.matrix} : null;
		}
		if (Std.isOfType(filter, BlurFilter))
		{
			final blur:BlurFilter = cast filter;
			return {kind: "blur", x: blur.blurX, y: blur.blurY};
		}
		if (Std.isOfType(filter, GlowFilter))
		{
			final glow:GlowFilter = cast filter;
			return {
				kind: glow.inner ? "InnerGlowEffect" : "OuterGlowEffect",
				color: BitmapFilter.__flightColor(glow.color), alpha: glow.alpha,
				blurX: glow.blurX, blurY: glow.blurY, strength: glow.strength, quality: glow.quality,
				sourceMode: glow.knockout ? (glow.inner ? "hide" : "knockout") : "draw"
			};
		}
		if (Std.isOfType(filter, DropShadowFilter))
		{
			final shadow:DropShadowFilter = cast filter;
			return {
				kind: shadow.inner ? "InnerShadowEffect" : "DropShadowEffect",
				color: BitmapFilter.__flightColor(shadow.color), alpha: shadow.alpha,
				blurX: shadow.blurX, blurY: shadow.blurY, angle: shadow.angle, distance: shadow.distance,
				strength: shadow.strength, quality: shadow.quality,
				sourceMode: shadow.hideObject || (shadow.inner && shadow.knockout) ? "hide" : (shadow.knockout ? "knockout" : "draw")
			};
		}
		if (Std.isOfType(filter, BevelFilter))
		{
			final bevel:BevelFilter = cast filter;
			// The pinned WGPU bevel uses the opposite vertical texture axis.
			// Reflect the snapped offset so half-pixel distances keep SDL's rounding.
			final light = bevel.__getLightOffset();
			final angle = Math.atan2(wgpu ? -light.y : light.y, light.x) * (180 / Math.PI);
			return {
				kind: "BevelEffect", bevelType: (bevel.type : String), angle: angle, distance: light.length,
				blurX: bevel.blurX, blurY: bevel.blurY, strength: bevel.strength, quality: bevel.quality,
				highlightColor: BitmapFilter.__flightColor(bevel.highlightColor), highlightAlpha: bevel.highlightAlpha,
				shadowColor: BitmapFilter.__flightColor(bevel.shadowColor), shadowAlpha: bevel.shadowAlpha,
				sourceMode: bevel.knockout ? "knockout" : "draw"
			};
		}
		if (filter is ConvolutionFilter)
			return (cast filter : ConvolutionFilter).__flightOptions();
		if (filter is DisplacementMapFilter)
		{
			final displacement:DisplacementMapFilter = cast filter;
			final bitmap = displacement.mapBitmap;
			if (bitmap == null || bitmap.__flightBitmap == null || bitmap.width <= 0 || bitmap.height <= 0) return null;
			final point = displacement.mapPoint;
			return {
				kind: "displacement", bitmap: addBitmap(bitmap.__flightBitmap), x: point == null ? 0 : point.x, y: point == null ? 0 : point.y,
				componentX: displacement.componentX, componentY: displacement.componentY, scaleX: displacement.scaleX, scaleY: displacement.scaleY,
				mode: (displacement.mode : String), color: displacement.color, alpha: displacement.alpha
			};
		}
		return null;
	}

	private function addBitmap(bitmap:BitmapHandle):Int
	{
		if (handle == null) handle = FilterAbi.create();
		FilterAbi.addBitmap(handle, bitmap);
		return bitmapCount++;
	}

	private function describeShader(filter:ShaderFilter, wgpu:Bool):Dynamic
	{
		if (filter.__flightFragmentSource == null) return null;
		final bindings = wgpu ? FlightWgpuShaderSource.filter(filter.__flightFragmentSource) : null;
		final fragment = bindings == null ? FlightWebShaderSource.desktopFilterFragment(filter.__flightFragmentSource) : bindings.fragment;
		final samplers = [];
		for (index in 0...filter.__flightInputs.length)
		{
			final input = filter.__flightInputs[index];
			final source = index == 0 || input.name == "openfl_Texture" || input.name == "bitmap";
			final bitmap = input.input;
			var handle:Null<Int> = null;
			if (!source && bitmap != null && bitmap.__flightBitmap != null && bitmap.width > 0 && bitmap.height > 0)
			{
				handle = addBitmap(bitmap.__flightBitmap);
			}
			samplers.push({name: input.name, source: source, bitmap: handle, nearest: input.filter == NEAREST,
				repeatX: input.wrap == REPEAT || input.wrap == REPEAT_U_CLAMP_V, repeatY: input.wrap == REPEAT || input.wrap == CLAMP_U_REPEAT_V});
		}
		return {kind: "shader", key: "openfl.shader:" + fragment, fragment: fragment, samplers: samplers,
			textureBindings: bindings == null ? null : bindings.textures, uniforms: filter.__desktopUniforms, blend: (filter.blendMode : String)};
	}
}

#if cpp
@:include("openfl_desktop_filters.h")
#end
private extern class FilterAbi
{
	#if hl @:hlNative("flight", "openfl_desktop_filters_create") #else @:native("openfl_desktop_filters_create") #end
	static function create():FilterHandle;

	#if hl @:hlNative("flight", "openfl_desktop_filters_add") #else @:native("openfl_desktop_filters_add") #end
	static function add(filters:FilterHandle, node:FlightNode, packet:FilterBytes, length:Int):Void;

	#if hl @:hlNative("flight", "openfl_desktop_filters_bitmap") #else @:native("openfl_desktop_filters_bitmap") #end
	static function addBitmap(filters:FilterHandle, bitmap:BitmapHandle):Void;

	#if hl @:hlNative("flight", "openfl_desktop_filters_prepare_gl") #else @:native("openfl_desktop_filters_prepare_gl") #end
	static function prepareGl(filters:FilterHandle, state:GlRenderState, proxies:SdlHostGlScene2DRenderProxies):Bool;

	#if hl @:hlNative("flight", "openfl_desktop_filters_prepare_wgpu") #else @:native("openfl_desktop_filters_prepare_wgpu") #end
	static function prepareWgpu(filters:FilterHandle, state:WgpuRenderState, proxies:FilterHandle):Bool;

	#if hl @:hlNative("flight", "openfl_desktop_filters_close_gl") #else @:native("openfl_desktop_filters_close_gl") #end
	static function closeGl(filters:FilterHandle, state:GlRenderState):Void;

	#if hl @:hlNative("flight", "openfl_desktop_filters_close_wgpu") #else @:native("openfl_desktop_filters_close_wgpu") #end
	static function closeWgpu(filters:FilterHandle, state:WgpuRenderState):Void;
}
#end
