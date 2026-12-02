package openfl.display._internal;

#if (js && flight_esm && flight >= "0.6.0")
import flight.esm.HostWeb;
import flight.esm.Render;
import flight.esm.RenderGl;
import flight.esm.Scene2DGl;
import flight.esm.types.geometry.Types.Matrix;
import flight.esm.types.render_gl.Types.GlContextOptions;
import flight.esm.types.render_gl.Types.GlRenderState;
import flight.esm.types.render_gl.Types.GlScreenRenderTarget;
import flight.esm.types.scene2d_contract.Types.Node2D;
import js.html.CanvasElement;
import js.html.webgl.WebGL2RenderingContext;
import js.Syntax;

/** Renders a Flight 2D scene on a browser canvas. The caller owns the canvas and scene. **/
@:noCompletion
class FlightWebFrame
{
	public var context(default, null):WebGL2RenderingContext;
	private var state:GlRenderState;
	private var target:GlScreenRenderTarget;

	public function new(canvas:CanvasElement, ?options:GlContextOptions)
	{
		var gl = HostWeb.createWebGlContext(canvas, options);
		context = cast gl;
		state = RenderGl.createGlRenderState(gl, Syntax.code("({...{0}, canvasHost: {1}, imageHost: {2}})", Scene2DGl.glScene2DRenderPreset,
			HostWeb.webHostCanvas, HostWeb.webHostImage));
		Scene2DGl.enableGlClipSupport(state);
		target = RenderGl.createGlScreenRenderTarget(gl);
	}

	/** Draws the Stage background, an optional Stage3D layer, and then the 2D display list. **/
	public function render(root:Node2D, backgroundColor:Int, ?beforeDisplayList:Void->Void, ?transform:Matrix):Void
	{
		if (state == null || context.isContextLost()) return;
		target.width = context.drawingBufferWidth;
		target.height = context.drawingBufferHeight;
		Render.prepareScene2DRender(state, root);
		var pass = RenderGl.beginGlRenderPass(state, target, {
			color: [((backgroundColor >> 16) & 0xFF) / 255, ((backgroundColor >> 8) & 0xFF) / 255, (backgroundColor & 0xFF) / 255, 1.0],
			stencil: 0
		});
		try
		{
			if (beforeDisplayList != null) beforeDisplayList();
			Scene2DGl.renderGlScene2D(pass, root, transform);
		}
		catch (error:Dynamic)
		{
			RenderGl.endGlRenderPass(pass);
			throw error;
		}
		RenderGl.endGlRenderPass(pass);
	}

	public function close():Void
	{
		if (state == null) return;
		RenderGl.destroyGlRenderState(state);
		state = null;
		target = null;
		context = null;
	}
}
#end
