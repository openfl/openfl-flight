package openfl.display._internal;

#if openfl_flight_web
import flight.esm.Geometry;
import flight.esm.Node;
import flight.esm.Render;
import flight.esm.RenderGl;
import flight.esm.Scene2DGl;
import flight.esm.render.Contract as RenderContract;
import flight.esm.scene2d_gl.Contract as SceneContract;
import flight.esm.types.node.Types.NodeAny;
import flight.esm.types.render_contract.Types.RenderCache;
import flight.esm.types.render_gl.Types.GlRenderState;
import flight.esm.types.render_gl.Types.GlRenderStateOptions;
import haxe.ds.ObjectMap;
import js.html.webgl.WebGL2RenderingContext;
import openfl.display.Bitmap;
import openfl.display.DisplayObject;
import openfl.geom.Matrix;
import openfl.geom.Rectangle;

private typedef BitmapCacheEntry =
{
	final cache:RenderCache;
	var matrix:Matrix;
	var content:Array<Dynamic>;
}

/** Owns a window's bitmap caches and their Flight render targets. **/
@:noCompletion
@:access(openfl.display.DisplayObject)
@:access(openfl.display.BitmapData)
class FlightWebBitmapCaches
{
	private final owner:GlRenderState;
	private final options:GlRenderStateOptions;
	private final entries = new ObjectMap<DisplayObject, BitmapCacheEntry>();
	private var cacheState:GlRenderState;
	private var maxTextureSize:Int;

	public function new(owner:GlRenderState, options:GlRenderStateOptions)
	{
		this.owner = owner;
		this.options = options;
	}

	public function update(root:DisplayObject):Void
	{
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
	}

	private function visit(source:DisplayObject, seen:ObjectMap<DisplayObject, Bool>):Void
	{
		if (source.__cacheAsBitmap && refresh(source)) seen.set(source, true);
		if (source.__children != null)
		{
			for (child in source.__children) visit(child, seen);
		}
	}

	private function refresh(source:DisplayObject):Bool
	{
		final node = source.__flightNode;
		final local = Node.getNodeLocalMatrix(node);
		if (local.a * local.d - local.b * local.c == 0) return false;
		final requested = source.cacheAsBitmapMatrix;
		final matrix = requested == null ? new Matrix(local.a, local.b, local.c, local.d) : requested.clone();
		if (matrix.a * matrix.d - matrix.b * matrix.c == 0) return false;
		final bounds = Geometry.createRectangle();
		Node.computeNodeRootLocalBoundsRectangle(bounds, node);
		final localBounds = new Rectangle(bounds.x, bounds.y, bounds.width, bounds.height);
		final rasterBounds = new Rectangle();
		@:privateAccess localBounds.__transform(rasterBounds, matrix);
		final x = Math.floor(rasterBounds.x);
		final y = Math.floor(rasterBounds.y);
		final width = Math.ceil(rasterBounds.right) - x;
		final height = Math.ceil(rasterBounds.bottom) - y;
		if (width <= 0 || height <= 0) return false;
		if (cacheState == null)
		{
			cacheState = Scene2DGl.createGlCacheState(owner, options);
			Scene2DGl.enableGlClipSupport(cacheState);
			Scene2DGl.enableGlRenderCache(owner);
			var gl:WebGL2RenderingContext = cast owner.gl;
			maxTextureSize = gl.getParameter(WebGL2RenderingContext.MAX_TEXTURE_SIZE);
		}
		if (width > maxTextureSize || height > maxTextureSize) return false;

		final content:Array<Dynamic> = [];
		recordNode(node, content, true);
		recordBitmaps(source, content);
		var entry = entries.get(source);
		if (entry == null)
		{
			entry = {cache: Render.createRenderCache(), matrix: null, content: []};
			entries.set(source, entry);
			Render.useRenderCache(owner, node, entry.cache);
		}
		if (entry.matrix == null || !entry.matrix.equals(matrix) || !compareContents(entry.content, content))
		{
			bake(source, entry.cache, matrix, x, y, width, height);
			entry.matrix = matrix;
			entry.content = content;
		}
		return true;
	}

	private function bake(source:DisplayObject, cache:RenderCache, matrix:Matrix, x:Int, y:Int, width:Int, height:Int):Void
	{
		final node = source.__flightNode;
		final target = SceneContract.ensureGlRenderCacheTarget(owner, cache, width, height);
		final local = Node.getNodeLocalMatrix(node);
		final render = new Matrix(local.a, local.b, local.c, local.d, local.tx, local.ty);
		render.invert();
		render.concat(matrix);
		render.translate(-x, -y);

		final placement = matrix.clone();
		placement.invert();
		placement.tx += placement.a * x + placement.c * y;
		placement.ty += placement.b * x + placement.d * y;
		Geometry.copyMatrix(cache.transform, cast placement);
		Node.invalidateNodeAppearance(node);

		final pass = RenderGl.beginGlRenderPass(cacheState, target, {color: [0, 0, 0, 0], stencil: 0});
		final alpha = node.alpha;
		final blend = node.blendMode;
		node.alpha = 1;
		node.blendMode = cast "Normal";
		try
		{
			Render.prepareScene2DRender(cacheState, node);
			Scene2DGl.renderGlScene2D(pass, node, cast render);
		}
		catch (error:Dynamic)
		{
			node.alpha = alpha;
			node.blendMode = blend;
			RenderGl.endGlRenderPass(pass);
			throw error;
		}
		node.alpha = alpha;
		node.blendMode = blend;
		RenderGl.endGlRenderPass(pass);
	}

	private function release(source:DisplayObject, entry:BitmapCacheEntry):Void
	{
		RenderContract.setRenderProxyAdapter(owner, source.__flightNode, null);
		SceneContract.releaseGlRenderCache(owner, entry.cache);
	}

	private static function recordNode(node:NodeAny, out:Array<Dynamic>, root:Bool):Void
	{
		out.push(node);
		out.push(Node.getNodeLocalContentRevision(node));
		out.push(Node.getNodeLocalBoundsRevision(node));
		out.push(Node.getNodeChildrenRevision(node));
		if (root)
		{
			out.push((cast node : DisplayNode).clip);
			out.push(Node.getNodeColorAdjustments(node));
		}
		else
		{
			out.push(Node.getNodeLocalTransformRevision(node));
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
