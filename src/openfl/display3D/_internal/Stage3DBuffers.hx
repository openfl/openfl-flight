package openfl.display3D._internal;

#if (lime && !flash)
import flight.RenderGl;
import flight.types.GlRenderState;
import flight.types.GlRenderTarget;
import lime.graphics.WebGL2RenderContext;
import lime.graphics.WebGLRenderContext;
import lime.graphics.opengl.GLBuffer;
import lime.graphics.opengl.GLVertexArrayObject;
import openfl.errors.Error;

@:noCompletion
class Stage3DBuffers
{
	public var front(default, null):GlRenderTarget;
	private var back:GlRenderTarget;
	private var spare:GlRenderTarget;
	private var state:GlRenderState;
	private var gl:WebGLRenderContext;
	private var gl2:WebGL2RenderContext;
	private var vertices:GLVertexArrayObject;

	public function new(state:GlRenderState, gl:WebGLRenderContext, gl2:WebGL2RenderContext, width:Int, height:Int, antiAlias:Int, depthStencil:Bool)
	{
		this.state = state;
		this.gl = gl;
		this.gl2 = gl2;
		var descriptor = {width: width, height: height, sampleCount: antiAlias, depth: depthStencil ? "depth-stencil" : "none"};
		try
		{
			RenderGl.withGlRenderState(state, function():Void {
				back = RenderGl.createGlRenderTarget(state, cast descriptor);
				spare = RenderGl.createGlRenderTarget(state, cast descriptor);
			});
			if (back == null || spare == null) throw new Error("Unable to allocate Stage3D back buffers");
			if (gl2 != null) vertices = gl2.createVertexArray();
		}
		catch (error:Dynamic)
		{
			dispose();
			throw error;
		}
	}

	public function draw(callback:Void->Void):Void
	{
		var arrayBuffer:GLBuffer = gl.getParameter(gl.ARRAY_BUFFER_BINDING);
		try
		{
			RenderGl.withGlRenderState(state, function():Void {
				gl.bindFramebuffer(gl.FRAMEBUFFER, cast back.framebuffer);
				gl.viewport(0, 0, Std.int(back.width), Std.int(back.height));
				if (gl2 != null) gl2.bindVertexArray(vertices);
				callback();
			});
		}
		catch (error:Dynamic)
		{
			gl.bindBuffer(gl.ARRAY_BUFFER, arrayBuffer);
			throw error;
		}
		gl.bindBuffer(gl.ARRAY_BUFFER, arrayBuffer);
	}

	public function present():Void
	{
		if (back.resolveFramebuffer != null) RenderGl.withGlRenderState(state, resolveBack);
		front = back;
		back = spare;
		spare = front;
	}

	public function readBack(callback:Void->Void):Void
	{
		RenderGl.withGlRenderState(state, function():Void {
			if (back.resolveFramebuffer != null) resolveBack();
			gl.bindFramebuffer(gl.FRAMEBUFFER, cast (back.resolveFramebuffer == null ? back.framebuffer : back.resolveFramebuffer));
			callback();
		});
	}

	private function resolveBack():Void
	{
		RenderGl.beginGlRenderPass(state, back, {preserveColor: true, preserveDepth: true});
		RenderGl.endGlRenderPass(state);
	}

	public function dispose():Void
	{
		if (back != null) RenderGl.destroyGlRenderTarget(state, back);
		if (spare != null) RenderGl.destroyGlRenderTarget(state, spare);
		if (vertices != null) gl2.deleteVertexArray(vertices);
		vertices = null;
		front = back = spare = null;
	}
}
#end
