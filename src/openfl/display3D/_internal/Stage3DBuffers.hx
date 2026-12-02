package openfl.display3D._internal;

#if ((lime || (js && html5)) && !flash)
#if (js && flight_esm)
import flight.esm.RenderGl;
import flight.esm.render_gl.Contract as RenderGlContract;
import flight.esm.types.render_contract.Types.RenderTargetDescriptor;
import flight.esm.types.render_gl.Types.GlFullscreenProgram;
import flight.esm.types.render_gl.Types.GlRenderState;
import flight.esm.types.render_gl.Types.GlTextureRenderTarget as GlRenderTarget;
#else
import flight.RenderGl;
import flight.RenderGl as RenderGlContract;
import flight.types.GlFullscreenProgram;
import flight.types.GlRenderState;
import flight.types.GlRenderTarget;
#end
import openfl.display3D._internal.Stage3DGL.GLContext;
import openfl.display3D._internal.Stage3DGL.GLContext2;
import openfl.display3D._internal.Stage3DGL.GLBuffer;
import openfl.display3D._internal.Stage3DGL.GLVertexArrayObject;
import openfl.errors.Error;

@:noCompletion
class Stage3DBuffers
{
	public var front(default, null):GlRenderTarget;
	private var back:GlRenderTarget;
	private var spare:GlRenderTarget;
	private var state:GlRenderState;
	private var gl:GLContext;
	private var gl2:GLContext2;
	private var vertices:GLVertexArrayObject;
	private var compositeProgram:GlFullscreenProgram;

	public function new(state:GlRenderState, gl:GLContext, gl2:GLContext2, width:Int, height:Int, antiAlias:Int, depthStencil:Bool)
	{
		this.state = state;
		this.gl = gl;
		this.gl2 = gl2;
		var descriptor #if (js && flight_esm):RenderTargetDescriptor #end = {
			width: width,
			height: height,
			sampleCount: antiAlias,
			depth: depthStencil ? "depth-stencil" : "none"
		};
		try
		{
			RenderGl.withGlRenderState(state, function():Void {
				#if (js && flight_esm)
				back = RenderGl.createGlTextureRenderTarget(state, descriptor);
				spare = RenderGl.createGlTextureRenderTarget(state, descriptor);
				#else
				back = RenderGl.createGlRenderTarget(state, cast descriptor);
				spare = RenderGl.createGlRenderTarget(state, cast descriptor);
				#end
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

	/** Draws the presented layer into the browser window's active 2D pass. */
	public function composite(x:Int, y:Int, width:Int, height:Int):Void
	{
		if (front == null || width <= 0 || height <= 0) return;
		if (compositeProgram == null)
		{
			compositeProgram = RenderGlContract.compileGlFullscreenProgram(state.gl,
				"#version 300 es\nprecision highp float;\nin vec2 v_texCoord;\nuniform sampler2D u_texture0;\nout vec4 fragColor;\n"
				+ "void main() { fragColor = texture(u_texture0, vec2(v_texCoord.x, 1.0 - v_texCoord.y)); }");
		}
		RenderGl.withGlRenderState(state, function():Void {
			RenderGlContract.drawGlFullscreenPass(state, compositeProgram, [front.texture], null, function(_, _):Void {
				gl.viewport(x, y, width, height);
				gl.disable(gl.SCISSOR_TEST);
				gl.disable(gl.STENCIL_TEST);
				gl.colorMask(true, true, true, true);
				gl.blendEquation(gl.FUNC_ADD);
				gl.blendFunc(gl.ONE, gl.ZERO);
			});
		});
	}

	private function resolveBack():Void
	{
		#if (js && flight_esm)
		RenderGl.endGlRenderPass(RenderGl.beginGlRenderPass(state, back));
		#else
		RenderGl.beginGlRenderPass(state, back, {preserveColor: true, preserveDepth: true});
		RenderGl.endGlRenderPass(state);
		#end
	}

	public function dispose():Void
	{
		if (compositeProgram != null) gl.deleteProgram(cast compositeProgram.program);
		compositeProgram = null;
		#if (js && flight_esm)
		if (back != null) RenderGl.destroyGlTextureRenderTarget(back);
		if (spare != null) RenderGl.destroyGlTextureRenderTarget(spare);
		#else
		if (back != null) RenderGl.destroyGlRenderTarget(state, back);
		if (spare != null) RenderGl.destroyGlRenderTarget(state, spare);
		#end
		if (vertices != null) gl2.deleteVertexArray(vertices);
		vertices = null;
		front = back = spare = null;
	}
}
#end
