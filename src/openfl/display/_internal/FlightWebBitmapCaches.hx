package openfl.display._internal;

#if openfl_flight_web
import flight.esm.Adjustments;
import flight.esm.EffectsGl;
import flight.esm.Geometry;
import flight.esm.Node;
import flight.esm.Render;
import flight.esm.RenderGl;
import flight.esm.Scene2DGl;
import flight.esm.effects_gl.Contract as EffectsContract;
import flight.esm.render.Contract as RenderContract;
import flight.esm.render_gl.Contract as GlContract;
import flight.esm.scene2d_gl.Contract as SceneContract;
import flight.esm.types.effects_contract.Types.CustomShaderEffect;
import flight.esm.types.node.Types.NodeAny;
import flight.esm.types.render_contract.Types.RenderCache;
import flight.esm.types.render_contract.Types.RenderProxy2D;
import flight.esm.types.render_gl.Types.GlEffectRunner;
import flight.esm.types.render_gl.Types.GlRenderState;
import flight.esm.types.render_gl.Types.GlRenderStateOptions;
import flight.esm.types.render_gl.Types.GlTextureRenderTarget;
import flight.esm.types.render_gl.Types.GlTextureRenderTargetPool;
import haxe.ds.ObjectMap;
import js.html.webgl.WebGL2RenderingContext;
import js.lib.WeakMap;
import openfl.display.Bitmap;
import openfl.display.DisplayObject;
import openfl.display.Stage;
import openfl.events.RenderEvent;
import openfl.filters.BitmapFilter;
import openfl.filters.ColorMatrixFilter;
import openfl.filters.DisplacementMapFilter;
import openfl.filters.ShaderFilter;
import openfl.geom.Matrix;
import openfl.geom.Rectangle;

private typedef BitmapCacheEntry =
{
	final cache:RenderCache;
	var matrix:Matrix;
	var content:Array<Dynamic>;
	var bounds:Rectangle;
	var pending:BitmapCacheBake;
}

private typedef BitmapCacheBake =
{
	final x:Int;
	final y:Int;
	final width:Int;
	final height:Int;
	final background:Null<Int>;
	final effects:Array<FilterPass>;
}

private typedef BitmapCachePass =
{
	final state:GlRenderState;
	var effectSource:GlTextureRenderTarget;
	var effectScratch:GlTextureRenderTarget;
	var displacement:FlightWebDisplacement;
	var shaderInputs:FlightWebShaderFilterInputs;
}

private typedef FilterPass =
{
	final filter:BitmapFilter;
	final runner:GlEffectRunner;
}

/** Owns a window's bitmap caches, filter passes and their Flight render targets. **/
@:noCompletion
@:access(openfl.display.DisplayObject)
@:access(openfl.display.BitmapData)
@:access(openfl.filters.BitmapFilter)
@:access(openfl.filters.ShaderFilter)
@:access(openfl.geom.ColorTransform)
@:access(openfl.geom.Transform)
class FlightWebBitmapCaches
{
	private final owner:GlRenderState;
	private final options:GlRenderStateOptions;
	private final entries = new ObjectMap<DisplayObject, BitmapCacheEntry>();
	private final cachePasses:Array<BitmapCachePass> = [];
	private final byHandle = new WeakMap<DisplayObject>();
	private var screenEvents:DisplayObject->Matrix->Void;
	private var stage:Stage;
	private final screenTransform = new Matrix();
	private var bakeDepth = 0;
	private var effectPool:GlTextureRenderTargetPool;
	private var maxTextureSize:Int;

	public function new(owner:GlRenderState, options:GlRenderStateOptions)
	{
		this.owner = owner;
		this.options = options;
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
		if (transform == null) screenTransform.identity();
		else screenTransform.setTo(transform.a, transform.b, transform.c, transform.d, transform.tx, transform.ty);
		final seen = new ObjectMap<DisplayObject, Bool>();
		visit(root, seen);
		for (source in entries.keys())
		{
			if (!seen.exists(source))
			{
				release(source, entries.get(source));
				entries.remove(source);
			}
		}
	}

	public function close():Void
	{
		for (source in entries.keys()) release(source, entries.get(source));
		entries.clear();
		for (pass in cachePasses)
		{
			if (pass.effectSource != null) GlContract.destroyGlTextureRenderTarget(pass.effectSource);
			if (pass.effectScratch != null) GlContract.destroyGlTextureRenderTarget(pass.effectScratch);
		}
		if (effectPool != null) GlContract.destroyGlTextureRenderTargetPool(effectPool);
	}

	private function visit(source:DisplayObject, seen:ObjectMap<DisplayObject, Bool>):Bool
	{
		var hasEvents = source.hasEventListener(RenderEvent.RENDER_OPENGL);
		if (source.__children != null)
		{
			for (child in source.__children)
				if (visit(child, seen)) hasEvents = true;
		}
		if (source.cacheAsBitmap && refresh(source, hasEvents))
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
		recordNode(node, content, true);
		recordBitmaps(source, content);
		localBounds = includeChildCaches(source, new Matrix(), localBounds, content);
		if (localBounds.isEmpty()) return false;
		final cacheState = getCachePass(0).state;

		final background = source.opaqueBackground;
		final filters = source.__filters;
		final passes = new Array<FilterPass>();
		if (filters != null)
		{
			var hasEffect = false;
			for (filter in filters)
			{
				final effect = filter.__flightEffect;
				final runner = effect == null ? null : EffectsContract.getGlEffectRunner(cacheState, effect.kind);
				if (runner != null && Std.isOfType(filter, ShaderFilter))
				{
					final shaderFilter:ShaderFilter = cast filter;
					FlightWebShaderFilterInputs.record(shaderFilter.__flightInputs, content);
				}
				final displacementFilter = Std.downcast(filter, DisplacementMapFilter);
				final map = displacementFilter == null ? null : displacementFilter.mapBitmap;
				final hasMap = map != null && map.__flightBitmap != null;
				if (hasMap)
				{
					content.push(map.__flightBitmap);
					content.push(map.__flightBitmap.version);
					final point = displacementFilter.mapPoint;
					content.push(point == null ? 0 : point.x);
					content.push(point == null ? 0 : point.y);
					content.push(displacementFilter.componentX);
					content.push(displacementFilter.componentY);
					content.push(displacementFilter.scaleX);
					content.push(displacementFilter.scaleY);
					content.push(displacementFilter.mode);
					content.push(displacementFilter.color);
					content.push(displacementFilter.alpha);
				}
				final adjustment = filter.__getFlightColorAdjustment();
				if (hasMap || runner != null) hasEffect = true;
				if (hasMap || runner != null || adjustment != null)
				{
					passes.push({filter: filter, runner: runner});
					content.push(effect);
					content.push(adjustment);
				}
			}
			if (!hasEffect && !hasEvents && background == null) passes.resize(0);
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
		for (pass in passes)
		{
			final filter = pass.filter;
			filter.__expandFlightBounds(rasterBounds);
			content.push(filter);
		}
		final x = background != null && rasterBounds.x > 0 ? Math.ceil(rasterBounds.x) : Math.floor(rasterBounds.x);
		final y = background != null && rasterBounds.y > 0 ? Math.ceil(rasterBounds.y) : Math.floor(rasterBounds.y);
		// OpenFL includes a trailing pixel when allocating its bitmap cache.
		final width = background == null ? Math.ceil(rasterBounds.right) - x : Math.ceil(rasterBounds.width + 1);
		final height = background == null ? Math.ceil(rasterBounds.bottom) - y : Math.ceil(rasterBounds.height + 1);
		if (width <= 0 || height <= 0 || width > maxTextureSize || height > maxTextureSize) return false;
		content.push(x);
		content.push(y);
		content.push(width);
		content.push(height);
		content.push(background);

		var entry = entries.get(source);
		if (entry == null)
		{
			entry = {cache: Render.createRenderCache(), matrix: null, content: [], bounds: new Rectangle(), pending: null};
			entries.set(source, entry);
			byHandle.set(entry.cache, source);
			Render.useRenderCache(owner, node, entry.cache);
			for (pass in cachePasses) Render.useRenderCache(pass.state, node, entry.cache);
		}
		if (entry.matrix == null || !entry.matrix.equals(matrix) || !compareContents(entry.content, content))
		{
			entry.matrix = matrix;
			entry.content = content;
			final inverse = matrix.clone();
			inverse.invert();
			@:privateAccess (new Rectangle(x, y, width, height)).__transform(entry.bounds, inverse);
			inverse.tx += inverse.a * x + inverse.c * y;
			inverse.ty += inverse.b * x + inverse.d * y;
			Geometry.copyMatrix(entry.cache.transform, cast inverse);
			entry.pending = {x: x, y: y, width: width, height: height, background: background, effects: passes};
		}
		if (!hasEvents && entry.pending != null) bake(source, entry);
		return true;
	}

	private function installCacheRenderer(state:GlRenderState, dispatch:DisplayObject->Matrix->Void):Void
	{
		final identity = Geometry.createMatrix();
		RenderContract.registerRenderCacheNodeRenderer(state, cast {
			createData: RenderContract.noopRendererData,
			submit: (state:GlRenderState, proxy:RenderProxy2D) -> {
				final handle = RenderContract.getRenderProxyCache(state, proxy.source);
				final source = byHandle.get(handle);
				final entry = entries.get(source);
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
				GlContract.drawGlTextureRenderTargetResult(GlContract.getGlCurrentRenderPass(state), proxy, target, identity);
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

	private function getCachePass(depth:Int):BitmapCachePass
	{
		if (depth < cachePasses.length) return cachePasses[depth];
		final cacheState = Scene2DGl.createGlCacheState(owner, options);
		RenderGl.enableGlBlendModeSupport(cacheState);
		FlightWebGraphicsShaders.enable(cacheState);
		Scene2DGl.enableGlClipSupport(cacheState);
		final dispatch = FlightWebRenderEvents.installGl(cacheState, stage, () -> screenTransform);
		installCacheRenderer(cacheState, dispatch);
		for (source => entry in entries) Render.useRenderCache(cacheState, source.__flightNode, entry.cache);
		EffectsGl.registerGlBlurEffect(cacheState);
		EffectsGl.registerGlBevelEffect(cacheState);
		EffectsGl.registerGlConvolutionEffect(cacheState);
		EffectsGl.registerGlCustomShaderEffect(cacheState);
		EffectsGl.registerGlDropShadowEffect(cacheState);
		EffectsGl.registerGlInnerGlowEffect(cacheState);
		EffectsGl.registerGlInnerShadowEffect(cacheState);
		EffectsGl.registerGlOuterGlowEffect(cacheState);
		final pass:BitmapCachePass = {state: cacheState, effectSource: null, effectScratch: null, displacement: null, shaderInputs: null};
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
				content.push(entry.content);
			}
			else
			{
				bounds = includeChildCaches(child, matrix, bounds, content);
			}
		}
		return bounds;
	}

	private function bake(source:DisplayObject, entry:BitmapCacheEntry):Void
	{
		final layer = getCachePass(bakeDepth);
		layer.state.allowSmoothing = owner.allowSmoothing;
		final node = source.__flightNode;
		RenderContract.setRenderProxyAdapter(layer.state, node, null);
		bakeDepth++;
		try
		{
			bakeContent(source, entry, layer);
			entry.pending = null;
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

	private function bakeContent(source:DisplayObject, entry:BitmapCacheEntry, layer:BitmapCachePass):Void
	{
		final cacheState = layer.state;
		final matrix = entry.matrix;
		final pending = entry.pending;
		final x = pending.x;
		final y = pending.y;
		final width = pending.width;
		final height = pending.height;
		final effects = pending.effects;
		final node = source.__flightNode;
		final target = SceneContract.ensureGlRenderCacheTarget(owner, entry.cache, width, height);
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
			if (effectPool == null) effectPool = GlContract.createGlTextureRenderTargetPool();
		}
		final color = pending.background;
		final clear = color == null ? [0.0, 0, 0, 0] : [((color >> 16) & 0xFF) / 255, ((color >> 8) & 0xFF) / 255, (color & 0xFF) / 255, 1];
		final pass = RenderGl.beginGlRenderPass(cacheState, hasEffects ? layer.effectSource : target, {color: clear, stencil: 0});
		final alpha = node.alpha;
		final blend = node.blendMode;
		final adjustments = Node.getNodeColorAdjustments(node);
		node.alpha = 1;
		node.blendMode = cast "Normal";
		if (hasEffects && adjustments != null)
		{
			// Keep the authored color transform. ColorMatrixFilters run in their list order.
			final matrixCount = Lambda.count(source.__filters, filter -> filter.__getFlightColorAdjustment() != null);
			Node.setNodeColorAdjustments(node, adjustments.slice(0, adjustments.length - matrixCount));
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
		RenderGl.endGlRenderPass(pass);
		if (hasEffects)
		{
			GlContract.withGlRenderState(cacheState, () -> {
				var input = layer.effectSource;
				for (index in 0...effects.length)
				{
					final effect = effects[index];
					final output = (effects.length - index) % 2 == 1 ? target : layer.effectScratch;
					GlContract.clearGlRenderTarget(output, {color: [0, 0, 0, 0]});
					final context:flight.esm.types.render_gl.Types.GlEffectContext = {
						state: cacheState,
						source: input,
						dest: output,
						pool: effectPool,
						sceneDepthTexture: null,
						sceneVelocityTexture: null
					};
					if (Std.isOfType(effect.filter, DisplacementMapFilter))
					{
						if (layer.displacement == null) layer.displacement = new FlightWebDisplacement(cacheState);
						layer.displacement.draw(context, cast effect.filter, matrix, x, y);
					}
					else if (effect.runner != null)
					{
						final descriptor = effect.filter.__flightEffect;
						if (Std.isOfType(effect.filter, ShaderFilter))
						{
							final shaderFilter:ShaderFilter = cast effect.filter;
							final shaderEffect:CustomShaderEffect = cast descriptor;
							if (EffectsContract.getGlCustomShaderSource(cacheState, shaderEffect.shaderKey) == null)
								EffectsGl.registerGlCustomShaderSource(cacheState, shaderEffect.shaderKey, FlightWebShaderSource.filterFragment(shaderFilter.__flightFragmentSource));
							final uniforms = shaderEffect.uniforms == null ? {} : Reflect.copy(shaderEffect.uniforms);
							Reflect.setField(uniforms, "openfl_TextureSize", [input.width, input.height]);
							final configured:CustomShaderEffect = {kind: shaderEffect.kind, shaderKey: shaderEffect.shaderKey, uniforms: uniforms};
							Reflect.setField(configured, "openflBlendMode", (shaderFilter.blendMode : String));
							if (layer.shaderInputs == null) layer.shaderInputs = new FlightWebShaderFilterInputs(cacheState);
							layer.shaderInputs.draw(context, effect.runner, configured, shaderFilter.__flightInputs);
						}
						else effect.runner(context, descriptor);
					}
					else
					{
						final matrix = (cast effect.filter : ColorMatrixFilter).matrix;
						for (channel in 0...4) matrix[channel * 5 + 4] /= 255;
						EffectsContract.applyColorMatrixPassToGl(cacheState, input, output, matrix);
					}
					input = output;
				}
				return true;
			});
		}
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

	private function recordNode(node:NodeAny, out:Array<Dynamic>, root:Bool):Void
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
			if (RenderContract.getRenderProxyCache(owner, node) != null)
			{
				// The child records its own content. Compositing also uses these live values.
				final display:DisplayNode = cast node;
				out.push(display.visible);
				out.push(display.enabled);
				out.push(display.alpha);
				out.push(display.blendMode);
				return;
			}
			out.push(Node.getNodeAppearanceRevision(node));
		}
		for (child in Node.getNodeChildren(node)) recordNode(child, out, false);
	}

	private static function recordBitmaps(source:DisplayObject, out:Array<Dynamic>):Void
	{
		if (Std.isOfType(source, Bitmap))
		{
			final data = (cast source : Bitmap).bitmapData;
			if (data != null && data.__flightBitmap != null) out.push(data.__flightBitmap.version);
		}
		if (source.__children != null)
		{
			for (child in source.__children) recordBitmaps(child, out);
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
