package openfl.display._internal;

#if (openfl_flight_desktop_filters && (hl || cpp))
import flight.FlightNode;
import flight.GlRenderState;
import flight.WgpuRenderState;
import haxe.io.Bytes;
import openfl.display._internal.FlightRaw.Ptr;
import openfl.events.RenderEvent;
import openfl.display.Bitmap;
import openfl.display.BlendMode;
import openfl.display.DisplayObject;
import openfl.display.Graphics;
import openfl.display.Stage;
import openfl.display._internal.BitmapStorage.BitmapHandle;
import openfl.filters.BitmapFilter;
import openfl.filters.ConvolutionFilter;
import openfl.filters.DisplacementMapFilter;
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

private typedef CacheInputs =
{
	final revisions:Array<Int>;
	var hasFilters:Bool;
	var hasLiveFilterInputs:Bool;
}

/** Collects per-object filter passes in child-first order for the Flight frame. **/
@:noCompletion
@:unreflective
@:access(openfl.display.BitmapData)
@:access(openfl.display.DisplayObject)
@:access(openfl.display.Graphics)
@:access(openfl.display.Stage)
@:access(openfl.display.Window)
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
	private var effectCount = 0;
	private var backdropSeen = false;
	private var backdropCopyRequested = false;
	#if openfl_flight_desktop_filter_effects
	private final effects = new FlightDesktopFilterEffects();
	private var frameGl:GlRenderState;
	private var frameWgpu:WgpuRenderState;
	#end

	public function new() {}

	public function prepareGl(state:GlRenderState, proxies:flight.GlScene2DRenderProxies, root:DisplayObject, renderEvents:Bool):Bool
	{
		#if openfl_flight_desktop_filter_effects
		effects.begin();
		frameGl = state;
		frameWgpu = null;
		#end
		collect(root, false, renderEvents);
		return handle == null || FilterAbi.prepareGl(handle, state, proxies);
	}

	#if openfl_flight_desktop_cached_render_events
	public function renderEventCacheHandle():FilterHandle return handle;
	#end

	public function prepareWgpu(state:WgpuRenderState, proxies:FilterHandle, root:DisplayObject):Bool
	{
		#if openfl_flight_desktop_filter_effects
		effects.begin();
		frameGl = null;
		frameWgpu = state;
		#end
		collect(root, true);
		#if openfl_flight_desktop_window_capture
		// Backdrop blends copy the frame under them, which the Winit swap chain allows only once
		// screen copies are on. Turn them on the first time a backdrop blend appears.
		if (backdropSeen && !backdropCopyRequested)
		{
			backdropCopyRequested = true;
			final capture = root.stage?.window?.__desktopHost?.captureOperations();
			if (capture != null) capture.enableCopy();
		}
		#end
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
		#if openfl_flight_desktop_filter_effects
		var chained = false;
		#end
		var filterTargetSwapped = false;
		final extension = new Rectangle();
		if (source.__filters != null)
		{
			#if openfl_flight_desktop_filter_effects
			// GL runs the whole filter list as one Flight effect chain when every pass can be one.
			final chain = wgpu ? null : chainPasses(source.__filters);
			chained = chain != null;
			var chainIndex = 0;
			#end
			for (filter in source.__filters)
			{
				var addedPass = false;
				for (stageFilter in filter.__getFlightPasses())
				{
					final pass = #if openfl_flight_desktop_filter_effects chain != null ? chain[chainIndex++] : #end
						(stageFilter is ShaderFilter) ? describeShader(cast stageFilter, wgpu) : describe(stageFilter, wgpu);
					if (pass == null) continue;
					if (passes == null) passes = [];
					if (!addedPass) Reflect.setField(pass, "preserveInput", filter.__preserveObject);
					passes.push(pass);
					addedPass = true;
				}
				if (!addedPass) continue;
				if (filter.__numShaderPasses % 2 != 0) filterTargetSwapped = !filterTargetSwapped;
				filter.__expandFlightBounds(extension);
			}
		}
		final group = !containsEvents && !source.cacheAsBitmap && stage?.window != null && FlightBlendGroups.required(source);
		final operation = !FlightBlendGroups.layerMask(source.blendMode) ? FlightBlendGroups.backdropMode(source.blendMode)
			: source.parent?.blendMode != BlendMode.LAYER ? "discard"
			: FlightBlendGroups.compositeOperator(source.blendMode);
		if (group && FlightBlendGroups.backdropMode(source.blendMode) != null) backdropSeen = true;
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
		final trailingPixel = passes == null ? 0 : 1;
		var cacheRevision:Array<Int> = null;
		if (source.__cacheAsBitmap && source.__filters == null && !containsEvents)
		{
			final inputs:CacheInputs = {revisions: [source.__desktopCacheRevision], hasFilters: false, hasLiveFilterInputs: false};
			recordCacheInputs(source, inputs);
			if ((inputs.hasFilters || source.__mask != null) && !inputs.hasLiveFilterInputs) cacheRevision = inputs.revisions;
		}
		// Flash masks a cached object by a cached mask's alpha instead of its geometry.
		final alphaMask = group ? null : FlightDesktopDisplayNodes.alphaMaskOf(source);
		var alphaMaskSignature:Array<Float> = null;
		if (alphaMask != null)
		{
			final relative = alphaMask.__getRenderTransform();
			final inverse = source.__getRenderTransform();
			inverse.invert();
			relative.concat(inverse);
			final maskInputs:CacheInputs = {revisions: [alphaMask.__desktopCacheRevision], hasFilters: false, hasLiveFilterInputs: false};
			recordCacheInputs(alphaMask, maskInputs);
			alphaMaskSignature = [relative.a, relative.b, relative.c, relative.d, relative.tx, relative.ty, alphaMask.parent == null ? 1 : 0];
			for (revision in maskInputs.revisions)
				alphaMaskSignature.push(revision);
			if (maskInputs.hasLiveFilterInputs) cacheRevision = null;
		}
		final lastPass = passes == null ? null : passes[passes.length - 1];
		final maskedBlend = passes == null && source.__cacheAsBitmap ? lastMaskedCacheBlend(source) : null;
		if (alphaMask != null)
		{
			if (handle == null) handle = FilterAbi.create();
			FilterAbi.setAlphaMask(handle, alphaMask.__flightNode, alphaMask.parent == null);
		}
		addRequest(source.__flightNode, {
			passes: passes,
			chain: #if openfl_flight_desktop_filter_effects chained #else false #end,
			alphaMask: alphaMaskSignature,
			padding: [-extension.x, -extension.y, extension.width + extension.x + trailingPixel, extension.height + extension.y + trailingPixel],
			matrix: matrix == null ? null : [matrix.a, matrix.b, matrix.c, matrix.d, matrix.tx, matrix.ty],
			cacheRevision: cacheRevision,
			presentationRevision: lastPass?.kind == "shader" || lastPass?.kind == "effect" || maskedBlend != null ? source.__desktopCacheRevision : null,
			maskedBlend: maskedBlend,
			filterTargetSwapped: filterTargetSwapped,
			cacheOperation: !group && source.cacheAsBitmap ? operation : null,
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
		#if openfl_flight_desktop_filter_effects
		effectCount = 0;
		#end
		return containsEvents;
	}

	private static function lastMaskedCacheBlend(source:DisplayObject):String
	{
		if (source.__children == null) return null;
		var index = source.__children.length;
		while (index > 0)
		{
			final child = source.__children[--index];
			if (!child.visible || child.__isMask) continue;
			if (child.__mask == null || !child.cacheAsBitmap) return null;
			return switch (child.blendMode)
			{
				case ADD: "add";
				case SCREEN: "screen";
				default: null;
			};
		}
		return null;
	}

	private static function recordCacheInputs(source:DisplayObject, inputs:CacheInputs):Void
	{
		#if openfl_flight_desktop_bitmap_version
		final bitmap = Std.downcast(source, Bitmap)?.bitmapData;
		if (bitmap?.__flightBitmap != null)
		{
			inputs.revisions.push(bitmap.__nativeBitmapGeneration);
			inputs.revisions.push(NativeBitmapOperations.getVersion(bitmap.__flightBitmap));
		}
		#end
		if (source.__filters != null)
		{
			inputs.hasFilters = true;
			for (filter in source.__filters)
				if (filter is DisplacementMapFilter || filter is ShaderFilter) inputs.hasLiveFilterInputs = true;
		}
		if (source.__children != null)
			for (child in source.__children)
				recordCacheInputs(child, inputs);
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
			backdropSeen = true;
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

	#if openfl_flight_desktop_filter_effects
	/**
		Every pass of `filters` as a Flight effect for one GL effect chain, in `__getFlightPasses` order (null
		where the runner would skip the pass), or null when any pass needs the runner's own shader pass or
		no pass reads a filter's original input.
		A filter that keeps its input reads, as its original, the chain's source for the first filter and
		otherwise the output of the previous filter's last pass, named for it.
	**/
	private function chainPasses(filters:Array<BitmapFilter>):Array<Dynamic>
	{
		final passes:Array<Dynamic> = [];
		// The step the next filter reads as its original: the chain's source until a filter has run,
		// then the previous filter's named output, or null when that output has no name.
		var original:Null<String> = "";
		var named = 0;
		var readsOriginal = false;
		for (filter in filters)
		{
			var lastEffect:Ptr = null;
			var added = false;
			for (stageFilter in filter.__getFlightPasses())
			{
				if (!(stageFilter is ShaderFilter))
				{
					final options = describe(stageFilter, false);
					passes.push(options);
					if (options != null)
					{
						added = true;
						lastEffect = null;
					}
					continue;
				}
				final shader:ShaderFilter = cast stageFilter;
				if (shader.__flightFragmentSource == null)
				{
					passes.push(null);
					continue;
				}
				if (shader.__flightOriginalInput != null)
				{
					if (original == null) return null;
					readsOriginal = true;
				}
				final effect = effects.chainEffect(shader, frameGl, original ?? "", "");
				if (effect == null) return null;
				if (handle == null) handle = FilterAbi.create();
				FilterAbi.addEffect(handle, #if hl effect #else FlightRaw.star(effect) #end);
				passes.push({kind: "effect", effect: effectCount++});
				added = true;
				lastEffect = effect;
			}
			if (!added) continue;
			if (lastEffect == null) original = null;
			else
			{
				original = "openfl.filter" + named++;
				FlightDesktopFilterEffects.nameStep(lastEffect, original);
			}
		}
		// Without a pass reading an original, the runner's own loop gives the same pixels.
		return readsOriginal ? passes : null;
	}
	#end

	private function describe(filter:BitmapFilter, wgpu:Bool):Dynamic
	{
		if (!(filter is ConvolutionFilter)) return null;
		// GL and WGPU both run Flight's convolution effect, so the display list keeps one Flash definition.
		return (cast filter : ConvolutionFilter).__flightOptions();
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
		#if openfl_flight_desktop_filter_effects
		final effect = effects.effect(filter, frameGl, frameWgpu);
		if (effect != null)
		{
			if (handle == null) handle = FilterAbi.create();
			FilterAbi.addEffect(handle, #if hl effect #else FlightRaw.star(effect) #end);
			return {kind: "effect", effect: effectCount++};
		}
		#end
		final bindings = wgpu ? FlightWgpuShaderSource.filter(filter.__flightFragmentSource) : null;
		final fragment = bindings == null ? FlightWebShaderSource.desktopFilterFragment(filter.__flightFragmentSource) : bindings.fragment;
		final samplers = [];
		for (index in 0...filter.__flightInputs.length)
		{
			final input = filter.__flightInputs[index];
			final source = index == 0 || input.name == "openfl_Texture" || input.name == "bitmap";
			final original = input.name == filter.__flightOriginalInput;
			final bitmap = input.input;
			var handle:Null<Int> = null;
			if (!source && !original && bitmap != null && bitmap.__flightBitmap != null && bitmap.width > 0 && bitmap.height > 0)
			{
				handle = addBitmap(bitmap.__flightBitmap);
			}
			samplers.push({name: input.name, source: source, original: original, bitmap: handle, nearest: input.filter == NEAREST,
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

	#if hl @:hlNative("flight", "openfl_desktop_filters_mask") #else @:native("openfl_desktop_filters_mask") #end
	static function setAlphaMask(filters:FilterHandle, node:FlightNode, detached:Bool):Void;

	#if openfl_flight_desktop_filter_effects
	#if hl @:hlNative("flight", "openfl_desktop_filters_effect") #else @:native("openfl_desktop_filters_effect") #end
	static function addEffect(filters:FilterHandle, effect:#if hl hl.Bytes #else cpp.Star<cpp.Void> #end):Void;
	#end

	#if hl @:hlNative("flight", "openfl_desktop_filters_bitmap") #else @:native("openfl_desktop_filters_bitmap") #end
	static function addBitmap(filters:FilterHandle, bitmap:BitmapHandle):Void;

	#if hl @:hlNative("flight", "openfl_desktop_filters_prepare_gl") #else @:native("openfl_desktop_filters_prepare_gl") #end
	static function prepareGl(filters:FilterHandle, state:GlRenderState, proxies:flight.GlScene2DRenderProxies):Bool;

	#if hl @:hlNative("flight", "openfl_desktop_filters_prepare_wgpu") #else @:native("openfl_desktop_filters_prepare_wgpu") #end
	static function prepareWgpu(filters:FilterHandle, state:WgpuRenderState, proxies:FilterHandle):Bool;

	#if hl @:hlNative("flight", "openfl_desktop_filters_close_gl") #else @:native("openfl_desktop_filters_close_gl") #end
	static function closeGl(filters:FilterHandle, state:GlRenderState):Void;

	#if hl @:hlNative("flight", "openfl_desktop_filters_close_wgpu") #else @:native("openfl_desktop_filters_close_wgpu") #end
	static function closeWgpu(filters:FilterHandle, state:WgpuRenderState):Void;
}
#end
