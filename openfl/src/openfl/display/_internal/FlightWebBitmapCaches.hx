package openfl.display._internal;

#if openfl_flight_web
import flight.esm.Adjustments;
import flight.esm.EffectsGl;
import flight.esm.Geometry;
import flight.esm.Node;
import flight.esm.Render;
import flight.esm.RenderGl;
import flight.esm.Scene2DGl;
import flight.esm.Shape as FlightShape;
import flight.esm.effects.Contract as EffectDescriptors;
import flight.esm.effects_gl.Contract as EffectsContract;
import flight.esm.render.Contract as RenderContract;
import flight.esm.render_gl.Contract as GlContract;
import flight.esm.scene2d_gl.Contract as SceneContract;
import flight.esm.types.effects_contract.Types.CustomShaderEffect;
import flight.esm.types.node.Types.NodeAny;
import flight.esm.types.render_contract.Types.RenderCache;
import flight.esm.types.render_contract.Types.RenderProxy2D;
import flight.esm.types.render_contract.Types.RenderProxyAdapter;
import flight.esm.types.render_gl.Types.GlEffectRunner;
import flight.esm.types.render_gl.Types.GlRenderPass;
import flight.esm.types.render_gl.Types.GlRenderState;
import flight.esm.types.render_gl.Types.GlRenderStateOptions;
import flight.esm.types.render_gl.Types.GlTextureRenderTarget;
import flight.esm.types.render_gl.Types.GlTextureRenderTargetPool;
import haxe.ds.ObjectMap;
import js.html.webgl.WebGL2RenderingContext;
import js.lib.WeakMap;
import openfl.display.Bitmap;
import openfl.display.BlendMode;
import openfl.display.DisplayObject;
import openfl.display.Graphics;
import openfl.display.Stage;
import openfl.events.RenderEvent;
import openfl.filters.BitmapFilter;
import openfl.filters.DisplacementMapFilter;
import openfl.filters.ShaderFilter;
import openfl.geom.Matrix;
import openfl.geom.Rectangle;

private typedef BitmapCacheEntry =
{
	final cache:RenderCache;
	final group:Bool;
	var matrix:Matrix;
	var content:Array<Dynamic>;
	var bounds:Rectangle;
	var pending:BitmapCacheBake;
	var firstBlend:String;
	// An uncached opaqueBackground: an opaque rectangle under the group's content, in local coordinates.
	var background:Null<Int>;
	var backgroundRect:Rectangle;
	var filterTargetSwapped:Bool;
}

private typedef BitmapCacheBake =
{
	final x:Int;
	final y:Int;
	final width:Int;
	final height:Int;
	final background:Null<Int>;
	final effects:Array<FilterPass>;
	@:optional final backgroundRect:Rectangle;
	@:optional final backgroundColor:Int;
}

private typedef BitmapCachePass =
{
	final state:GlRenderState;
	var effectSource:GlTextureRenderTarget;
	var effectScratch:GlTextureRenderTarget;
	var effectSpare:GlTextureRenderTarget;
	var shaderInputs:FlightWebShaderFilterInputs;
}

private typedef FilterPass =
{
	final filter:BitmapFilter;
	final runner:GlEffectRunner;
	final owner:BitmapFilter;
}

private typedef GraphicsBlendLayer =
{
	final cache:RenderCache;
	var mode:String;
}

/** Owns a window's bitmap caches, filter passes and their Flight render targets. **/
@:noCompletion
@:access(openfl.display.DisplayObject)
@:access(openfl.display.Bitmap)
@:access(openfl.display.BitmapData)
@:access(openfl.display.Graphics)
@:access(openfl.filters.BitmapFilter)
@:access(openfl.filters.ShaderFilter)
@:access(openfl.geom.ColorTransform)
@:access(openfl.geom.Transform)
class FlightWebBitmapCaches
{
	public var hasBackdrop(default, null):Bool;

	private final owner:GlRenderState;
	private final options:GlRenderStateOptions;
	private final didDrawGraphics:Graphics->Bool->Void;
	private final entries = new ObjectMap<DisplayObject, BitmapCacheEntry>();
	private final cachePasses:Array<BitmapCachePass> = [];
	private final byHandle = new WeakMap<DisplayObject>();
	private final graphicsLayers = new ObjectMap<DisplayNode, GraphicsBlendLayer>();
	private final graphicsByHandle = new WeakMap<GraphicsBlendLayer>();
	private var graphicsGroupState:GlRenderState;
	private var graphicsSegmentState:GlRenderState;
	private var screenEvents:DisplayObject->Matrix->Void;
	private var stage:Stage;
	private final screenTransform = new Matrix();
	private var bakeDepth = 0;
	private var effectPool:GlTextureRenderTargetPool;
	private var maxTextureSize:Int;

	public function new(owner:GlRenderState, options:GlRenderStateOptions, didDrawGraphics:Graphics->Bool->Void)
	{
		this.owner = owner;
		this.options = options;
		this.didDrawGraphics = didDrawGraphics;
		var gl:WebGL2RenderingContext = cast owner.gl;
		maxTextureSize = gl.getParameter(WebGL2RenderingContext.MAX_TEXTURE_SIZE);
		installCacheRenderer(owner, (object, matrix) -> screenEvents(object, matrix));
	}

	public function installRenderEvents(stage:Stage):Void
	{
		this.stage = stage;
		screenEvents = FlightWebRenderEvents.installGl(owner, stage);
	}

	public function update(root:DisplayObject, transform:flight.esm.types.geometry.Types.Matrix):Void
	{
		hasBackdrop = false;
		if (transform == null) screenTransform.identity();
		else screenTransform.setTo(transform.a, transform.b, transform.c, transform.d, transform.tx, transform.ty);
		final seen = new ObjectMap<DisplayObject, Bool>();
		final seenGraphics = new ObjectMap<DisplayNode, Bool>();
		visit(root, seen, seenGraphics);
		for (source in entries.keys())
		{
			if (!seen.exists(source))
			{
				release(source, entries.get(source));
				entries.remove(source);
			}
		}
		for (node in graphicsLayers.keys())
			if (!seenGraphics.exists(node)) releaseGraphicsLayer(node);
	}

	public function close():Void
	{
		for (source in entries.keys()) release(source, entries.get(source));
		entries.clear();
		for (node in graphicsLayers.keys()) releaseGraphicsLayer(node);
		for (pass in cachePasses)
		{
			if (pass.effectSource != null) GlContract.destroyGlTextureRenderTarget(pass.effectSource);
			if (pass.effectScratch != null) GlContract.destroyGlTextureRenderTarget(pass.effectScratch);
			if (pass.effectSpare != null) GlContract.destroyGlTextureRenderTarget(pass.effectSpare);
		}
		if (effectPool != null) GlContract.destroyGlTextureRenderTargetPool(effectPool);
	}

	private function visit(source:DisplayObject, seen:ObjectMap<DisplayObject, Bool>, seenGraphics:ObjectMap<DisplayNode, Bool>):Bool
	{
		if (source.visible && FlightBlendGroups.backdropMode(source.blendMode) != null) hasBackdrop = true;
		if (source.visible && source.__graphics != null) visitGraphics(source.__graphics, seenGraphics);
		var hasEvents = source.hasEventListener(RenderEvent.RENDER_OPENGL);
		if (source.__children != null)
		{
			for (child in source.__children)
				if (visit(child, seen, seenGraphics)) hasEvents = true;
		}
		if (source.cacheAsBitmap ? refresh(source, hasEvents) : refreshGroup(source, FlightBlendGroups.required(source)))
		{
			seen.set(source, true);
		}
		else if (entries.exists(source))
		{
			release(source, entries.get(source));
			entries.remove(source);
		}
		return hasEvents;
	}

	private function visitGraphics(graphics:Graphics, seen:ObjectMap<DisplayNode, Bool>):Void
	{
		final group = graphics.__scale9Root ?? graphics.__segmentRoot;
		if (group == null)
		{
			final segment = graphics.__shapeSegments[0];
			if (commandBackdrop(segment) != null) useGraphicsLayer(segment, null, seen);
			else releaseGraphicsLayer(segment);
			return;
		}
		var needsGroup = false;
		for (child in Node.getNodeChildren(group))
		{
			final segment:DisplayNode = cast child;
			final mode = commandBackdrop(segment);
			if (mode == null)
			{
				releaseGraphicsLayer(segment);
				continue;
			}
			useGraphicsLayer(segment, mode, seen);
			needsGroup = true;
		}
		if (needsGroup) useGraphicsLayer(group, null, seen);
		else releaseGraphicsLayer(group);
	}

	private static function commandBackdrop(node:DisplayNode):String
		return FlightBlendGroups.backdropMode(node.blendMode?.toLowerCase());

	private function useGraphicsLayer(node:DisplayNode, mode:String, seen:ObjectMap<DisplayNode, Bool>):Void
	{
		seen.set(node, true);
		var layer = graphicsLayers.get(node);
		if (layer != null && (layer.mode == null) == (mode == null))
		{
			layer.mode = mode;
			return;
		}
		if (layer != null) releaseGraphicsLayer(node);
		if (graphicsGroupState == null)
		{
			graphicsGroupState = createCacheState();
			graphicsSegmentState = createCacheState();
			installCacheRenderer(graphicsGroupState, null);
		}
		layer = {cache: Render.createRenderCache(), mode: mode};
		graphicsByHandle.set(layer.cache, layer);
		graphicsLayers.set(node, layer);
		// Paint into the isolated layer before applying its blend operation.
		final plain:RenderProxyAdapter = {adapt: (_, _, proxy) -> {
			proxy.blendMode = "Normal";
			return null;
		}};
		if (mode == null)
		{
			Render.useRenderCache(owner, node, layer.cache);
			for (pass in cachePasses) Render.useRenderCache(pass.state, node, layer.cache);
			RenderContract.setRenderProxyAdapter(graphicsGroupState, node, plain);
		}
		else
		{
			Render.useRenderCache(graphicsGroupState, node, layer.cache);
			RenderContract.setRenderProxyAdapter(graphicsSegmentState, node, plain);
		}
	}

	private function releaseGraphicsLayer(node:DisplayNode):Void
	{
		final layer = graphicsLayers.get(node);
		if (layer == null) return;
		RenderContract.setRenderProxyAdapter(graphicsGroupState, node, null);
		if (layer.mode == null)
		{
			RenderContract.setRenderProxyAdapter(owner, node, null);
			for (pass in cachePasses) RenderContract.setRenderProxyAdapter(pass.state, node, null);
		}
		else RenderContract.setRenderProxyAdapter(graphicsSegmentState, node, null);
		graphicsByHandle.delete(layer.cache);
		graphicsLayers.remove(node);
	}

	// A blend group, or an uncached object with opaqueBackground, renders as a group raster each frame.
	private function refreshGroup(source:DisplayObject, blendGroup:Bool):Bool
	{
		// OpenFL fills the uncached background from the local origin with the object's public width and height.
		final background = source.opaqueBackground;
		final backgroundRect = background != null && source.width > 0 && source.height > 0 ? new Rectangle(0, 0, source.width, source.height) : null;
		if (!blendGroup && backgroundRect == null) return false;
		final bounds = Geometry.createRectangle();
		Node.computeNodeRootLocalBoundsRectangle(bounds, source.__flightNode);
		var local = includeChildCaches(source, new Matrix(), new Rectangle(bounds.x, bounds.y, bounds.width, bounds.height), []);
		if (backgroundRect != null) local = local.isEmpty() ? backgroundRect.clone() : local.union(backgroundRect);
		if (local.isEmpty()) return false;
		final entry = getEntry(source, true);
		entry.bounds = local;
		entry.background = backgroundRect == null ? null : background;
		entry.backgroundRect = backgroundRect;
		return true;
	}

	private function getEntry(source:DisplayObject, group:Bool):BitmapCacheEntry
	{
		var entry = entries.get(source);
		if (entry == null || entry.group != group)
		{
			if (entry != null) release(source, entry);
			entry = {
				cache: Render.createRenderCache(), group: group, matrix: null, content: [], bounds: new Rectangle(), pending: null,
				firstBlend: null, filterTargetSwapped: false, background: null, backgroundRect: null
			};
			entries.set(source, entry);
			byHandle.set(entry.cache, source);
			Render.useRenderCache(owner, source.__flightNode, entry.cache);
			for (pass in cachePasses) Render.useRenderCache(pass.state, source.__flightNode, entry.cache);
		}
		return entry;
	}

	private function refresh(source:DisplayObject, hasEvents:Bool):Bool
	{
		final node = source.__flightNode;
		final local = Node.getNodeLocalMatrix(node);
		if (!node.visible || local.a * local.d - local.b * local.c == 0) return false;
		final requested = source.cacheAsBitmapMatrix;
		final matrix = requested == null ? new Matrix(local.a, local.b, local.c, local.d) : requested.clone();
		if (matrix.a * matrix.d - matrix.b * matrix.c == 0) return false;
		final bounds = Geometry.createRectangle();
		Node.computeNodeRootLocalBoundsRectangle(bounds, node);
		var localBounds = new Rectangle(bounds.x, bounds.y, bounds.width, bounds.height);
		final content:Array<Dynamic> = [];
		final retainChildFilters = source.__cacheAsBitmap && source.__filters == null;
		recordNode(node, content, true, retainChildFilters);
		recordDisplayInputs(source, content);
		localBounds = includeChildCaches(source, new Matrix(), localBounds, retainChildFilters ? null : content);
		if (localBounds.isEmpty()) return false;
		final cacheState = getCachePass(0).state;

		final background = source.opaqueBackground;
		final filters = source.__filters;
		final passes = new Array<FilterPass>();
		if (filters != null)
		{
			for (bitmapFilter in filters)
			{
			// The native reference kernel, so blur, glow and drop shadow caches match Cairo and the portable path.
			if (FlightWebReferenceFilter.qualifies(bitmapFilter))
			{
				passes.push({filter: bitmapFilter, runner: null, owner: bitmapFilter});
				content.push(FlightWebReferenceFilter.key(bitmapFilter));
				continue;
			}
			for (filter in bitmapFilter.__getFlightPasses())
			{
				final effect = filter.__flightEffect;
				if (effect == null) continue;
				final runner = EffectsContract.getGlEffectRunner(cacheState, effect.kind);
				if (runner == null) continue;
				if (filter is ShaderFilter)
				{
					final shaderFilter:ShaderFilter = cast filter;
					FlightWebShaderFilterInputs.record(shaderFilter.__flightInputs, content);
				}
				passes.push({filter: filter, runner: runner, owner: bitmapFilter});
				content.push(effect);
			}
			}
		}
		if (!source.__cacheAsBitmap && passes.length == 0 && background == null) return false;
		if (passes.length == 0)
		{
			final color = source.__worldColorTransform;
			content.push(color.redMultiplier);
			content.push(color.greenMultiplier);
			content.push(color.blueMultiplier);
			content.push(color.redOffset);
			content.push(color.greenOffset);
			content.push(color.blueOffset);
			content.push(color.alphaOffset);
		}
		final rasterBounds = new Rectangle();
		@:privateAccess localBounds.__transform(rasterBounds, matrix);
		var lastFilter:BitmapFilter = null;
		for (pass in passes)
		{
			final filter = pass.owner;
			if (filter == lastFilter) continue;
			filter.__expandFlightBounds(rasterBounds);
			content.push(filter);
			lastFilter = filter;
		}
		final x = background != null && rasterBounds.x > 0 ? Math.ceil(rasterBounds.x) : Math.floor(rasterBounds.x);
		final y = background != null && rasterBounds.y > 0 ? Math.ceil(rasterBounds.y) : Math.floor(rasterBounds.y);
		// OpenFL includes a trailing pixel in its filtered and opaque bitmap caches.
		final trailingPixel = passes.length > 0 ? 1 : 0;
		final width = background == null ? Math.ceil(rasterBounds.right) - x + trailingPixel : Math.ceil(rasterBounds.width + 1);
		final height = background == null ? Math.ceil(rasterBounds.bottom) - y + trailingPixel : Math.ceil(rasterBounds.height + 1);
		if (width <= 0 || height <= 0 || width > maxTextureSize || height > maxTextureSize) return false;
		// A stored child filter can change its output and halo without dirtying the parent.
		if (!retainChildFilters)
		{
			content.push(x);
			content.push(y);
			content.push(width);
			content.push(height);
		}
		content.push(background);

		final entry = getEntry(source, false);
		if (entry.matrix == null || !entry.matrix.equals(matrix) || !compareContents(entry.content, content)
			|| (retainChildFilters && source.__renderDirty))
		{
			final previous = entry.filterTargetSwapped && retainChildFilters && background == null && !hasEvents && entry.matrix.equals(matrix)
				? SceneContract.getGlRenderCacheTarget(owner, entry.cache) : null;
			entry.matrix = matrix;
			entry.content = content;
			final inverse = matrix.clone();
			inverse.invert();
			@:privateAccess (new Rectangle(x, y, width, height)).__transform(entry.bounds, inverse);
			inverse.tx += inverse.a * x + inverse.c * y;
			inverse.ty += inverse.b * x + inverse.d * y;
			Geometry.copyMatrix(entry.cache.transform, cast inverse);
			// After an odd filter pass count, the reference still presents the other bitmap when an explicit cache loses its filters.
			if (previous != null && previous.width >= width && previous.height >= height)
			{
				entry.filterTargetSwapped = false;
				entry.pending = null;
			}
			else entry.pending = {x: x, y: y, width: width, height: height, background: background, effects: passes};
		}
		if (!hasEvents && entry.pending != null) bake(source, entry);
		return true;
	}

	private function installCacheRenderer(state:GlRenderState, dispatch:DisplayObject->Matrix->Void):Void
	{
		GlContract.registerGlBlendMode(state, "openflBackdrop", {src: "ONE", dst: "ZERO"});
		final identity = Geometry.createMatrix();
		RenderContract.registerRenderCacheNodeRenderer(state, cast {
			createData: RenderContract.noopRendererData,
			submit: (state:GlRenderState, proxy:RenderProxy2D) -> {
				final handle = RenderContract.getRenderProxyCache(state, proxy.source);
				final graphicsLayer = graphicsByHandle.get(handle);
				if (graphicsLayer != null)
				{
					drawGraphicsLayer(state, proxy, graphicsLayer.mode);
					return;
				}
				final source = byHandle.get(handle);
				final entry = entries.get(source);
				final masked = FlightBlendGroups.layerMask(source.blendMode);
				if (masked && source.parent?.blendMode != BlendMode.LAYER) return;
				if (entry.group)
				{
					drawGroup(state, proxy, source, entry);
					return;
				}
				if (entry.pending != null)
				{
					SceneContract.flushGlQuadBatchWriter(state);
					GlContract.withGlRenderState(state, () -> {
						// Cache targets have their own clip stack and coordinate space.
						GlContract.getGlRenderStateRuntime(state).currentScissorRect = null;
						bake(source, entry);
						return null;
					});
				}
				final target = SceneContract.getGlRenderCacheTarget(owner, handle);
				if (target == null) return;
				SceneContract.flushGlQuadBatchWriter(state);
				final pass = GlContract.getGlCurrentRenderPass(state);
				final mode = FlightBlendGroups.backdropMode(source.blendMode);
				final alphaMask = alphaMaskOf(source);
				if (mode == null && !masked && alphaMask == null) drawCachedBitmap(state, pass, proxy, target, identity, entry);
				else drawGroup(state, proxy, source, entry, target, alphaMask == null ? null : cacheRenderMatrix(proxy, handle));
				if (source.hasEventListener(RenderEvent.RENDER_OPENGL))
				{
					// Flight's cache adapter includes the quad placement in the proxy matrix.
					final t = proxy.transform2D;
					final p = handle.transform;
					final matrix = new Matrix(p.a, p.b, p.c, p.d, p.tx, p.ty);
					matrix.invert();
					matrix.concat(new Matrix(t.a, t.b, t.c, t.d, t.tx, t.ty));
					dispatch(source, matrix);
				}
			}
		});
	}

	private static function drawCachedBitmap(state:GlRenderState, pass:GlRenderPass, proxy:RenderProxy2D, target:GlTextureRenderTarget,
			identity:flight.esm.types.geometry.Types.Matrix, entry:BitmapCacheEntry):Void
	{
		final authored = proxy.blendMode;
		final firstBlend = entry.firstBlend;
		entry.firstBlend = null;
		final context = GlContract.getGlRenderStateRuntime(state).context;
		final previous = context.currentBlendSignature;
		final gl = context.gl;
		if (firstBlend == null || (authored != null && authored != "Normal")
			|| (previous != null && (previous.src != gl.ONE || previous.dst != gl.ONE_MINUS_SRC_ALPHA || previous.equation != gl.FUNC_ADD)))
		{
			GlContract.drawGlTextureRenderTargetResult(pass, proxy, target, identity);
			return;
		}
		proxy.blendMode = firstBlend;
		try GlContract.drawGlTextureRenderTargetResult(pass, proxy, target, identity) catch (error:Dynamic)
		{
			proxy.blendMode = authored;
			GlContract.applyGlBlendMode(state, authored);
			throw error;
		}
		proxy.blendMode = authored;
		GlContract.applyGlBlendMode(state, authored);
	}

	private function drawGraphicsLayer(state:GlRenderState, proxy:RenderProxy2D, mode:String):Void
	{
		final pass = GlContract.getGlCurrentRenderPass(state);
		final node = proxy.source;
		final transform = proxy.transform2D;
		final matrix = new Matrix(transform.a, transform.b, transform.c, transform.d, transform.tx, transform.ty);
		final bounds = Geometry.createRectangle();
		Node.computeNodeRootLocalBoundsRectangle(bounds, node);
		final region = groupRegion(pass, new Rectangle(bounds.x, bounds.y, bounds.width, bounds.height), matrix);
		if (region == null) return;

		SceneContract.flushGlQuadBatchWriter(state);
		if (effectPool == null) effectPool = GlContract.createGlTextureRenderTargetPool();
		var target:GlTextureRenderTarget = null;
		final blend = proxy.blendMode;
		try
		{
			GlContract.withGlRenderState(state, () -> {
				target = GlContract.acquireGlTextureRenderTarget(state, effectPool, {width: region.width, height: region.height, depth: "depth-stencil"});
				GlContract.getGlRenderStateRuntime(state).currentScissorRect = null;
				final layer = mode == null ? graphicsGroupState : graphicsSegmentState;
				layer.allowSmoothing = owner.allowSmoothing;
				final local = Node.getNodeLocalMatrix(node);
				final render = new Matrix(local.a, local.b, local.c, local.d, local.tx, local.ty);
				render.invert();
				render.concat(matrix);
				render.translate(-region.x, -region.y);
				final raster = RenderGl.beginGlRenderPass(layer, target, {color: [0, 0, 0, 0], stencil: 0});
				try
				{
					Render.prepareScene2DRender(layer, node);
					Scene2DGl.renderGlScene2D(raster, node, cast render);
				}
				catch (error:Dynamic)
				{
					RenderGl.endGlRenderPass(raster);
					throw error;
				}
				RenderGl.endGlRenderPass(raster);
				return null;
			});
			matrix.invert();
			matrix.tx += matrix.a * region.x + matrix.c * region.y;
			matrix.ty += matrix.b * region.x + matrix.d * region.y;
			if (mode == null) GlContract.drawGlTextureRenderTargetResult(pass, proxy, target, cast matrix);
			else
			{
				final viewport = GlContract.getGlRenderStateRuntime(state).renderTargetViewport;
				drawBackdrop(pass, proxy, target, cast matrix, mode, region.x + (viewport?.x ?? 0),
					pass.target.height - region.bottom - (viewport?.y ?? 0));
			}
		}
		catch (error:Dynamic)
		{
			proxy.blendMode = blend;
			if (target != null) GlContract.releaseGlTextureRenderTarget(effectPool, target);
			throw error;
		}
		proxy.blendMode = blend;
		GlContract.releaseGlTextureRenderTarget(effectPool, target);
	}

	private function groupRegion(pass:GlRenderPass, bounds:Rectangle, matrix:Matrix):Rectangle
	{
		if (matrix.a * matrix.d - matrix.b * matrix.c == 0) return null;
		final raster = new Rectangle();
		@:privateAccess bounds.__transform(raster, matrix);
		final viewport = GlContract.getGlRenderStateRuntime(pass.state).renderTargetViewport;
		final x = Math.max(0, Math.floor(raster.x));
		final y = Math.max(0, Math.floor(raster.y));
		final width = Math.min(viewport?.width ?? pass.target.width, Math.ceil(raster.right)) - x;
		final height = Math.min(viewport?.height ?? pass.target.height, Math.ceil(raster.bottom)) - y;
		return width <= 0 || height <= 0 || width > maxTextureSize || height > maxTextureSize ? null : new Rectangle(x, y, width, height);
	}

	/**
		Flash masks by alpha when both the mask and the masked object cache as bitmaps. The Stage and the
		browser capture then leave the mask out of the clip, and the cache is composited through the
		mask's rendered alpha.
	**/
	public static function alphaMaskOf(source:DisplayObject):DisplayObject
	{
		final mask = source.__mask;
		return mask != null && source.cacheAsBitmap && mask.cacheAsBitmap ? mask : null;
	}

	// Flight's cache adapter includes the quad placement in the proxy matrix.
	private static function cacheRenderMatrix(proxy:RenderProxy2D, handle:RenderCache):Matrix
	{
		final t = proxy.transform2D;
		final p = handle.transform;
		final matrix = new Matrix(p.a, p.b, p.c, p.d, p.tx, p.ty);
		matrix.invert();
		matrix.concat(new Matrix(t.a, t.b, t.c, t.d, t.tx, t.ty));
		return matrix;
	}

	private function drawGroup(state:GlRenderState, proxy:RenderProxy2D, source:DisplayObject, entry:BitmapCacheEntry,
		cached:GlTextureRenderTarget = null, maskBase:Matrix = null):Void
	{
		final pass = GlContract.getGlCurrentRenderPass(state);
		final transform = proxy.transform2D;
		final matrix = new Matrix(transform.a, transform.b, transform.c, transform.d, transform.tx, transform.ty);
		final bounds = cached == null ? entry.bounds : new Rectangle(0, 0, cached.width, cached.height);
		final region = groupRegion(pass, bounds, matrix);
		if (region == null) return;
		final viewport = GlContract.getGlRenderStateRuntime(state).renderTargetViewport;
		final x = Std.int(region.x);
		final y = Std.int(region.y);
		final width = Std.int(region.width);
		final height = Std.int(region.height);

		SceneContract.flushGlQuadBatchWriter(state);
		if (effectPool == null) effectPool = GlContract.createGlTextureRenderTargetPool();
		var target:GlTextureRenderTarget = null;
		final alpha = proxy.alpha;
		final blend = proxy.blendMode;
		try
		{
			GlContract.withGlRenderState(state, () -> {
				target = GlContract.acquireGlTextureRenderTarget(state, effectPool, {width: width, height: height, depth: "depth-stencil"});
				GlContract.getGlRenderStateRuntime(state).currentScissorRect = null;
				if (cached == null)
					bake(source, entry, target, matrix, {
						x: x, y: y, width: width, height: height, background: null, effects: [],
						backgroundRect: entry.backgroundRect, backgroundColor: entry.background
					}, alpha);
				else rasterizeCache(proxy, cached, target, x, y);
				if (maskBase != null) target = applyAlphaMask(state, source, maskBase, target, x, y);
				return null;
			});
			// The raster already contains the effective alpha and full parent transform.
			matrix.invert();
			matrix.tx += matrix.a * x + matrix.c * y;
			matrix.ty += matrix.b * x + matrix.d * y;
			proxy.alpha = 1;
			final mode = FlightBlendGroups.backdropMode(source.blendMode);
			final composite = FlightBlendGroups.compositeOperator(source.blendMode);
			if (mode == null && composite == null) GlContract.drawGlTextureRenderTargetResult(pass, proxy, target, cast matrix);
			else drawBackdrop(pass, proxy, target, cast matrix, mode, x + (viewport?.x ?? 0),
				pass.target.height - y - height - (viewport?.y ?? 0), composite);
		}
		catch (error:Dynamic)
		{
			proxy.alpha = alpha;
			proxy.blendMode = blend;
			if (target != null) GlContract.releaseGlTextureRenderTarget(effectPool, target);
			throw error;
		}
		proxy.alpha = alpha;
		proxy.blendMode = blend;
		GlContract.releaseGlTextureRenderTarget(effectPool, target);
	}

	private function rasterizeCache(proxy:RenderProxy2D, cached:GlTextureRenderTarget, target:GlTextureRenderTarget, x:Int, y:Int):Void
	{
		final state = getCachePass(bakeDepth).state;
		final pass = RenderGl.beginGlRenderPass(state, target, {color: [0, 0, 0, 0]});
		final transform = proxy.transform2D;
		final blend = proxy.blendMode;
		proxy.blendMode = "Normal";
		proxy.transform2D = cast new Matrix(transform.a, transform.b, transform.c, transform.d, transform.tx - x, transform.ty - y);
		try
		{
			GlContract.drawGlTextureRenderTargetResult(pass, proxy, cached, Geometry.createMatrix());
		}
		catch (error:Dynamic)
		{
			proxy.transform2D = transform;
			proxy.blendMode = blend;
			RenderGl.endGlRenderPass(pass);
			throw error;
		}
		proxy.transform2D = transform;
		proxy.blendMode = blend;
		RenderGl.endGlRenderPass(pass);
	}

	private function drawBackdrop(pass:GlRenderPass, proxy:RenderProxy2D, source:GlTextureRenderTarget, placement:flight.esm.types.geometry.Types.Matrix,
		mode:String, x:Float, y:Float, ?composite:String):Void
	{
		final state = pass.state;
		final key = "openflGroupBackdrop";
		final size = {width: source.width, height: source.height};
		var backdrop:GlTextureRenderTarget = null;
		var output:GlTextureRenderTarget = null;
		try
		{
			GlContract.withGlRenderState(state, () -> {
				backdrop = GlContract.acquireGlTextureRenderTarget(state, effectPool, size);
				output = GlContract.acquireGlTextureRenderTarget(state, effectPool, size);
				final gl:WebGL2RenderingContext = cast pass.gl;
				gl.bindFramebuffer(WebGL2RenderingContext.READ_FRAMEBUFFER, pass.target.framebuffer);
				gl.bindFramebuffer(WebGL2RenderingContext.DRAW_FRAMEBUFFER, backdrop.framebuffer);
				gl.disable(WebGL2RenderingContext.SCISSOR_TEST);
				gl.blitFramebuffer(Std.int(x), Std.int(y), Std.int(x + size.width), Std.int(y + size.height), 0, 0, Std.int(size.width),
					Std.int(size.height), WebGL2RenderingContext.COLOR_BUFFER_BIT, WebGL2RenderingContext.NEAREST);
				EffectsContract.registerGlBlendEffectBackdrop(state, key, backdrop.texture);
				if (mode == "openfl.Invert")
				{
					final program = EffectsContract.getGlEffectProgram(state, mode, INVERT_FRAGMENT);
					GlContract.drawGlFullscreenPass(state, program, [source.texture, backdrop.texture], output, (_, _) -> {});
				}
				else if (composite == null)
					EffectsContract.applyBlendEffectToGl(state, source, output, EffectDescriptors.createBlendEffect(mode, {backdropKey: key}));
				else
					EffectsContract.applyCompositeEffectToGl(state, source, output, EffectDescriptors.createCompositeEffect(composite, {backdropKey: key}));
				return null;
			});
			proxy.blendMode = "openflBackdrop";
			GlContract.drawGlTextureRenderTargetResult(pass, proxy, output, placement);
		}
		catch (error:Dynamic)
		{
			EffectsContract.unregisterGlBlendEffectBackdrop(state, key);
			if (backdrop != null) GlContract.releaseGlTextureRenderTarget(effectPool, backdrop);
			if (output != null) GlContract.releaseGlTextureRenderTarget(effectPool, output);
			throw error;
		}
		EffectsContract.unregisterGlBlendEffectBackdrop(state, key);
		GlContract.releaseGlTextureRenderTarget(effectPool, backdrop);
		GlContract.releaseGlTextureRenderTarget(effectPool, output);
	}

	// Renders the mask at its own transform into a target matching the content raster, then keeps the
	// content where the mask has alpha. The mask's own alpha and color transform are not applied.
	private function applyAlphaMask(state:GlRenderState, source:DisplayObject, sourceRender:Matrix, content:GlTextureRenderTarget, x:Int,
			y:Int):GlTextureRenderTarget
	{
		final mask = source.__mask;
		final width = content.width;
		final height = content.height;
		final maskTarget = GlContract.acquireGlTextureRenderTarget(state, effectPool, {width: width, height: height, depth: "depth-stencil"});
		final output = GlContract.acquireGlTextureRenderTarget(state, effectPool, {width: width, height: height});
		final maskRender = mask.__getRenderTransform().clone();
		final sourceWorld = source.__getRenderTransform().clone();
		sourceWorld.invert();
		maskRender.concat(sourceWorld);
		maskRender.concat(sourceRender);
		final layer = getCachePass(bakeDepth);
		layer.state.allowSmoothing = owner.allowSmoothing;
		final node = mask.__flightNode;
		final visible = node.visible;
		final alpha = node.alpha;
		RenderContract.setRenderProxyAdapter(layer.state, node, null);
		node.visible = true;
		Node.invalidateNodeAppearance(node);
		bakeDepth++;
		try
			bakeContent(mask, layer, maskTarget, maskRender, {x: x, y: y, width: Std.int(width), height: Std.int(height), background: null, effects: []}, 1)
		catch (error:Dynamic)
		{
			bakeDepth--;
			node.visible = visible;
			node.alpha = alpha;
			Node.invalidateNodeAppearance(node);
			GlContract.releaseGlTextureRenderTarget(effectPool, maskTarget);
			GlContract.releaseGlTextureRenderTarget(effectPool, output);
			throw error;
		}
		bakeDepth--;
		node.visible = visible;
		node.alpha = alpha;
		Node.invalidateNodeAppearance(node);
		final program = EffectsContract.getGlEffectProgram(state, "openfl.AlphaMask", ALPHA_MASK_FRAGMENT);
		// Pool targets keep old pixels, and the fullscreen pass blends over them.
		GlContract.clearGlRenderTarget(output, {color: [0, 0, 0, 0]});
		GlContract.drawGlFullscreenPass(state, program, [content.texture, maskTarget.texture], output, (_, _) -> {});
		GlContract.releaseGlTextureRenderTarget(effectPool, maskTarget);
		GlContract.releaseGlTextureRenderTarget(effectPool, content);
		return output;
	}

	private static inline var ALPHA_MASK_FRAGMENT = "#version 300 es
precision highp float;
uniform sampler2D u_texture0;
uniform sampler2D u_texture1;
in vec2 v_texCoord;
out vec4 o_color;
void main() {
  o_color = texture(u_texture0, v_texCoord) * texture(u_texture1, v_texCoord).a;
}";

	private static inline var INVERT_FRAGMENT = "#version 300 es
precision highp float;
uniform sampler2D u_texture0;
uniform sampler2D u_texture1;
in vec2 v_texCoord;
out vec4 o_color;
void main() {
  vec4 layer = texture(u_texture0, v_texCoord);
  vec4 back = texture(u_texture1, v_texCoord);
  vec3 rgb = layer.rgb * (1.0 - back.a) + layer.a * (vec3(back.a) - back.rgb) + back.rgb * (1.0 - layer.a);
  o_color = vec4(rgb, layer.a + back.a * (1.0 - layer.a));
}";

	private function createCacheState():GlRenderState
	{
		final cacheState = Scene2DGl.createGlCacheState(owner, options);
		RenderGl.enableGlBlendModeSupport(cacheState);
		FlightWebGraphicsShaders.enable(cacheState, didDrawGraphics);
		Scene2DGl.enableGlClipSupport(cacheState);
		return cacheState;
	}

	private function getCachePass(depth:Int):BitmapCachePass
	{
		if (depth < cachePasses.length) return cachePasses[depth];
		final cacheState = createCacheState();
		final dispatch = FlightWebRenderEvents.installGl(cacheState, stage, () -> screenTransform);
		installCacheRenderer(cacheState, dispatch);
		for (source => entry in entries) Render.useRenderCache(cacheState, source.__flightNode, entry.cache);
		for (node => layer in graphicsLayers)
			if (layer.mode == null) Render.useRenderCache(cacheState, node, layer.cache);
		EffectsGl.registerGlBlurEffect(cacheState);
		EffectsGl.registerGlBevelEffect(cacheState);
		EffectsGl.registerGlConvolutionEffect(cacheState);
		EffectsGl.registerGlCustomShaderEffect(cacheState);
		EffectsGl.registerGlDropShadowEffect(cacheState);
		EffectsGl.registerGlInnerGlowEffect(cacheState);
		EffectsGl.registerGlInnerShadowEffect(cacheState);
		EffectsGl.registerGlOuterGlowEffect(cacheState);
		final pass:BitmapCachePass = {state: cacheState, effectSource: null, effectScratch: null, effectSpare: null, shaderInputs: null};
		cachePasses.push(pass);
		return pass;
	}

	private function includeChildCaches(source:DisplayObject, parent:Matrix, bounds:Rectangle, content:Array<Dynamic>):Rectangle
	{
		if (source.__children == null) return bounds;
		for (child in source.__children)
		{
			if (!child.visible) continue;
			final local = Node.getNodeLocalMatrix(child.__flightNode);
			final matrix = new Matrix(local.a, local.b, local.c, local.d, local.tx, local.ty);
			matrix.concat(parent);
			final entry = entries.get(child);
			if (entry != null)
			{
				final rect = new Rectangle();
				@:privateAccess entry.bounds.__transform(rect, matrix);
				bounds = bounds.union(rect);
				if (content != null) content.push(entry.content);
			}
			else
			{
				bounds = includeChildCaches(child, matrix, bounds, content);
			}
		}
		return bounds;
	}

	private function bake(source:DisplayObject, entry:BitmapCacheEntry, target:GlTextureRenderTarget = null, matrix:Matrix = null,
		pending:BitmapCacheBake = null, alpha:Float = 1):Void
	{
		final layer = getCachePass(bakeDepth);
		layer.state.allowSmoothing = owner.allowSmoothing;
		final node = source.__flightNode;
		RenderContract.setRenderProxyAdapter(layer.state, node, null);
		bakeDepth++;
		try
		{
			if (target == null)
			{
				pending = entry.pending;
				matrix = entry.matrix;
				target = SceneContract.ensureGlRenderCacheTarget(owner, entry.cache, pending.width, pending.height);
			}
			final contentBlend = bakeContent(source, layer, target, matrix, pending, alpha);
			if (!entry.group)
			{
				entry.pending = null;
				final effects = pending.effects;
				var filterPassCount = 0;
				var owner:BitmapFilter = null;
				for (effect in effects)
				{
					if (effect.owner == owner) continue;
					owner = effect.owner;
					filterPassCount += owner.__numShaderPasses;
				}
				entry.filterTargetSwapped = filterPassCount % 2 != 0;
				final last = effects.length == 0 ? null : Std.downcast(effects[effects.length - 1].filter, ShaderFilter);
				// The reference normally presents a freshly baked cache with the last draw's equation.
				entry.firstBlend = switch (last?.blendMode)
				{
					case ADD: "Add";
					case SCREEN: "Screen";
					default: contentBlend;
				};
			}
		}
		catch (error:Dynamic)
		{
			bakeDepth--;
			Render.useRenderCache(layer.state, node, entry.cache);
			throw error;
		}
		bakeDepth--;
		Render.useRenderCache(layer.state, node, entry.cache);
	}

	// The uncached background is opaque and ignores the object's alpha and color transform. The group
	// composite applies the node's clip, so the object's scroll rectangle and mask clip it as well.
	private function drawBackground(state:GlRenderState, pass:GlRenderPass, pending:BitmapCacheBake, matrix:Matrix):Void
	{
		final rect = pending.backgroundRect;
		final shape = FlightShape.createShape();
		FlightShape.appendShapeBeginFill(shape, (pending.backgroundColor & 0xFFFFFF) * 256.0 + 0xFF, 1);
		FlightShape.appendShapeRectangle(shape, rect.x, rect.y, rect.width, rect.height);
		FlightShape.appendShapeEndFill(shape);
		final transform = matrix.clone();
		transform.translate(-pending.x, -pending.y);
		Render.prepareScene2DRender(state, cast shape);
		Scene2DGl.renderGlScene2D(pass, cast shape, cast transform);
	}

	private function bakeContent(source:DisplayObject, layer:BitmapCachePass, target:GlTextureRenderTarget, matrix:Matrix,
		pending:BitmapCacheBake, effectiveAlpha:Float):String
	{
		final cacheState = layer.state;
		final x = pending.x;
		final y = pending.y;
		final width = pending.width;
		final height = pending.height;
		final effects = pending.effects;
		final node = source.__flightNode;
		final local = Node.getNodeLocalMatrix(node);
		final render = new Matrix(local.a, local.b, local.c, local.d, local.tx, local.ty);
		render.invert();
		render.concat(matrix);
		render.translate(-x, -y);

		final hasEffects = effects.length > 0;
		if (hasEffects)
		{
			layer.effectSource = ensureScratch(cacheState, layer.effectSource, width, height, true);
			if (effects.length > 1) layer.effectScratch = ensureScratch(cacheState, layer.effectScratch, width, height);
			if (effects.length > 2 && Lambda.exists(effects, step -> step.owner.__preserveObject))
				layer.effectSpare = ensureScratch(cacheState, layer.effectSpare, width, height);
			if (effectPool == null) effectPool = GlContract.createGlTextureRenderTargetPool();
		}
		final color = pending.background;
		final clear = color == null ? [0.0, 0, 0, 0] : [((color >> 16) & 0xFF) / 255, ((color >> 8) & 0xFF) / 255, (color & 0xFF) / 255, 1];
		final pass = RenderGl.beginGlRenderPass(cacheState, hasEffects ? layer.effectSource : target, {color: clear, stencil: 0});
		final alpha = node.alpha;
		final blend = node.blendMode;
		final adjustments = Node.getNodeColorAdjustments(node);
		node.alpha = effectiveAlpha;
		node.blendMode = cast "Normal";
		if (hasEffects && adjustments != null)
		{
			// The filters read uncolored artwork. The effective color transform applies to their result below,
			// as in the native and portable caches. ColorMatrixFilters run as passes in their list order.
			Node.setNodeColorAdjustments(node, null);
		}
		else if (!hasEffects)
		{
			// The cache pass starts at this node. Keep its inherited color in the bake so solid meshes and raster paints use their own material rules.
			final color = source.__worldColorTransform;
			final localColor = source.__objectTransform == null ? null : source.__objectTransform.__colorTransform;
			final filterStart = localColor == null || localColor.__isDefault(false) ? 0 : 1;
			final effective = adjustments == null ? [] : adjustments.slice(filterStart);
			if (!color.__isDefault(false))
			{
				effective.unshift(cast Adjustments.createColorScaleBiasAdjustment({
					redScale: color.redMultiplier, greenScale: color.greenMultiplier, blueScale: color.blueMultiplier, alphaScale: 1,
					redBias: color.redOffset / 255, greenBias: color.greenOffset / 255, blueBias: color.blueOffset / 255, alphaBias: color.alphaOffset / 255
				}));
			}
			Node.setNodeColorAdjustments(node, effective.length == 0 ? null : effective);
		}
		Node.invalidateNodeAppearance(node);
		try
		{
			if (pending.backgroundRect != null && effectiveAlpha > 0) drawBackground(cacheState, pass, pending, matrix);
			Render.prepareScene2DRender(cacheState, node);
			Scene2DGl.renderGlScene2D(pass, node, cast render);
		}
		catch (error:Dynamic)
		{
			node.alpha = alpha;
			node.blendMode = blend;
			Node.setNodeColorAdjustments(node, adjustments);
			Node.invalidateNodeAppearance(node);
			RenderGl.endGlRenderPass(pass);
			throw error;
		}
		node.alpha = alpha;
		node.blendMode = blend;
		Node.setNodeColorAdjustments(node, adjustments);
		Node.invalidateNodeAppearance(node);
		final context = GlContract.getGlRenderStateRuntime(cacheState).context;
		final equation = context.currentBlendSignature;
		final gl = context.gl;
		RenderGl.endGlRenderPass(pass);
		if (!hasEffects && equation != null && equation.src == gl.ONE && equation.equation == gl.FUNC_ADD)
		{
			if (equation.dst == gl.ONE) return "Add";
			if (equation.dst == gl.ONE_MINUS_SRC_COLOR) return "Screen";
		}
		if (hasEffects)
		{
			GlContract.withGlRenderState(cacheState, () -> {
				var input = layer.effectSource;
				var original:GlTextureRenderTarget = null;
				var filter:BitmapFilter = null;
				for (index in 0...effects.length)
				{
					final effect = effects[index];
					if (effect.owner != filter)
					{
						filter = effect.owner;
						original = filter.__preserveObject ? input : null;
					}
					// The current and preserved textures are both live until this filter ends.
					var output = target;
					if (index < effects.length - 1)
					{
						if (layer.effectSource != input && layer.effectSource != original) output = layer.effectSource;
						else if (layer.effectScratch != input && layer.effectScratch != original) output = layer.effectScratch;
						else output = layer.effectSpare;
					}
					GlContract.clearGlRenderTarget(output, {color: [0, 0, 0, 0]});
					final context:flight.esm.types.render_gl.Types.GlEffectContext = {
						state: cacheState,
						source: input,
						dest: output,
						pool: effectPool,
						sceneDepthTexture: null,
						sceneVelocityTexture: null
					};
					final descriptor = effect.filter.__flightEffect;
					if (effect.runner == null) FlightWebReferenceFilter.apply(cacheState, effectPool, input, output, original, effect.filter);
					else if (effect.filter is ShaderFilter)
					{
						final shaderFilter:ShaderFilter = cast effect.filter;
						final shaderEffect:CustomShaderEffect = cast descriptor;
						if (EffectsContract.getGlCustomShaderSource(cacheState, shaderEffect.shaderKey) == null)
							EffectsGl.registerGlCustomShaderSource(cacheState, shaderEffect.shaderKey, FlightWebShaderSource.filterFragment(shaderFilter.__flightFragmentSource));
						final uniforms = shaderEffect.uniforms == null ? {} : Reflect.copy(shaderEffect.uniforms);
						Reflect.setField(uniforms, "openfl_TextureSize", [input.width, input.height]);
						final configured:CustomShaderEffect = {kind: shaderEffect.kind, shaderKey: shaderEffect.shaderKey, uniforms: uniforms};
						if (layer.shaderInputs == null) layer.shaderInputs = new FlightWebShaderFilterInputs(cacheState);
						layer.shaderInputs.draw(context, effect.runner, configured, shaderFilter.__flightInputs,
							shaderFilter.__flightOriginalInput, original, shaderFilter.blendMode);
					}
					else effect.runner(context, descriptor);
					input = output;
				}
				final color = source.__worldColorTransform;
				if (!color.__isDefault(true)) FlightWebReferenceFilter.applyColor(cacheState, effectPool, target, color);
				return true;
			});
		}
		return null;
	}

	private function ensureScratch(state:GlRenderState, target:GlTextureRenderTarget, width:Int, height:Int, stencil:Bool = false):GlTextureRenderTarget
	{
		if (target == null)
			return GlContract.createGlTextureRenderTarget(state, {width: width, height: height, depth: stencil ? "depth-stencil" : "none"});
		GlContract.resizeGlTextureRenderTarget(state, target, width, height);
		return target;
	}

	private function release(source:DisplayObject, entry:BitmapCacheEntry):Void
	{
		RenderContract.setRenderProxyAdapter(owner, source.__flightNode, null);
		for (pass in cachePasses) RenderContract.setRenderProxyAdapter(pass.state, source.__flightNode, null);
		byHandle.delete(entry.cache);
		SceneContract.releaseGlRenderCache(owner, entry.cache);
	}

	private function recordNode(node:NodeAny, out:Array<Dynamic>, root:Bool, visitCachedChildren:Bool):Void
	{
		out.push(node);
		out.push(Node.getNodeLocalContentRevision(node));
		out.push(Node.getNodeLocalBoundsRevision(node));
		out.push(Node.getNodeChildrenRevision(node));
		FlightWebGraphicsShaders.recordInputs(node, out);
		if (root)
		{
			out.push((cast node : DisplayNode).clip);
			out.push(Node.getNodeColorAdjustments(node));
		}
		else
		{
			out.push(Node.getNodeLocalTransformRevision(node));
			final cached = RenderContract.getRenderProxyCache(owner, node);
			final cachedObject = cached == null ? null : byHandle.get(cached);
			if (cachedObject != null && !entries.get(cachedObject).group)
			{
				// The child records its own content. Compositing also uses these live values.
				final display:DisplayNode = cast node;
				out.push(display.visible);
				out.push(display.enabled);
				out.push(display.alpha);
				out.push(display.blendMode);
				if (!visitCachedChildren) return;
			}
			else out.push(Node.getNodeAppearanceRevision(node));
		}
		for (child in Node.getNodeChildren(node)) recordNode(child, out, false, visitCachedChildren);
	}

	private static function recordDisplayInputs(source:DisplayObject, out:Array<Dynamic>):Void
	{
		out.push(source.__filters);
		out.push(source.opaqueBackground);
		if (source.__filters != null)
		{
			for (filter in source.__filters)
			{
				if (filter is DisplacementMapFilter)
				{
					final map = (cast filter : DisplacementMapFilter).mapBitmap?.__flightBitmap;
					out.push(map);
					if (map != null) out.push(map.version);
				}
				else if (filter is ShaderFilter)
				{
					FlightWebShaderFilterInputs.record((cast filter : ShaderFilter).__flightInputs, out);
				}
			}
		}
		if (Std.isOfType(source, Bitmap))
		{
			final bitmap:Bitmap = cast source;
			final data = bitmap.bitmapData;
			if (data != null && data.__flightBitmap != null)
			{
				out.push(data.__flightBitmap.version);
				out.push(bitmap.__flightTexture?.sampler.magFilter);
			}
		}
		if (source.__children != null)
		{
			for (child in source.__children) recordDisplayInputs(child, out);
		}
	}

	private static function compareContents(previous:Array<Dynamic>, current:Array<Dynamic>):Bool
	{
		if (previous.length != current.length) return false;
		for (index in 0...previous.length)
		{
			if (previous[index] != current[index]) return false;
		}
		return true;
	}
}
#end
