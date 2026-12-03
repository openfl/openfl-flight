package openfl.display3D._internal;

#if ((lime || (js && html5) || (openfl_flight_native_host && (hl || cpp))) && !flash)
#if (openfl_flight_native_host && (hl || cpp) && !lime)
import openfl.display3D._internal.NativeStage3DBufferBackend.NativeStage3DBufferTarget as GlRenderTarget;
#elseif (js && flight_esm)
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
#if (openfl_flight_native_host && (hl || cpp) && !lime)
private typedef Stage3DBufferBackend = NativeStage3DBufferBackend;
#else
import openfl.display3D._internal.Stage3DGL.GLContext;
import openfl.display3D._internal.Stage3DGL.GLContext2;
import openfl.display3D._internal.Stage3DGL.GLBuffer;
import openfl.display3D._internal.Stage3DGL.GLVertexArrayObject;
import openfl.errors.Error;
private typedef Stage3DBufferBackend = FlightStage3DBufferBackend;
#end

/** Owns the back/front swap and uses the current host's GL render targets. **/
@:noCompletion
class Stage3DBuffers
{
	public var front(default, null):GlRenderTarget;
	private var back:GlRenderTarget;
	private var spare:GlRenderTarget;
	private final backend:Stage3DBufferBackend;

	#if (openfl_flight_native_host && (hl || cpp) && !lime)
	public function new(gl:NativeStage3DGL, width:Int, height:Int, antiAlias:Int, depthStencil:Bool)
	#else
	public function new(state:GlRenderState, gl:GLContext, gl2:GLContext2, width:Int, height:Int, antiAlias:Int, depthStencil:Bool)
	#end
	{
		#if (openfl_flight_native_host && (hl || cpp) && !lime)
		backend = new NativeStage3DBufferBackend(gl);
		#else
		backend = new FlightStage3DBufferBackend(state, gl, gl2);
		#end
		try
		{
			back = backend.allocate(width, height, antiAlias, depthStencil);
			spare = backend.allocate(width, height, antiAlias, depthStencil);
		}
		catch (error:Dynamic)
		{
			dispose();
			throw error;
		}
	}

	public function draw(callback:Void->Void):Void
	{
		backend.draw(back, callback);
	}

	public function present():Void
	{
		backend.resolve(back);
		front = back;
		back = spare;
		spare = front;
	}

	public function readBack(callback:Void->Void):Void
	{
		backend.resolve(back);
		backend.read(back, callback);
	}

	/** Draws the presented layer into the current 2D pass using lower-left coordinates. **/
	public function composite(x:Int, y:Int, width:Int, height:Int):Void
	{
		if (front != null && width > 0 && height > 0) backend.composite(front, x, y, width, height);
	}

	public function dispose():Void
	{
		if (back != null) backend.release(back);
		if (spare != null) backend.release(spare);
		backend.dispose();
		front = back = spare = null;
	}
}

#if !(openfl_flight_native_host && (hl || cpp) && !lime)
private class FlightStage3DBufferBackend
{
	private final state:GlRenderState;
	private final gl:GLContext;
	private final gl2:GLContext2;
	private var vertices:GLVertexArrayObject;
	private var compositeProgram:GlFullscreenProgram;

	public function new(state:GlRenderState, gl:GLContext, gl2:GLContext2)
	{
		this.state = state;
		this.gl = gl;
		this.gl2 = gl2;
		if (gl2 != null) vertices = gl2.createVertexArray();
	}

	public function allocate(width:Int, height:Int, antiAlias:Int, depthStencil:Bool):GlRenderTarget
	{
		var descriptor #if (js && flight_esm):RenderTargetDescriptor #end = {
			width: width,
			height: height,
			sampleCount: antiAlias,
			depth: depthStencil ? "depth-stencil" : "none"
		};
		var target:GlRenderTarget = null;
		RenderGl.withGlRenderState(state, function():Void {
			#if (js && flight_esm)
			target = RenderGl.createGlTextureRenderTarget(state, descriptor);
			#else
			target = RenderGl.createGlRenderTarget(state, cast descriptor);
			#end
		});
		if (target == null) throw new Error("Unable to allocate Stage3D back buffers");
		return target;
	}

	public function draw(target:GlRenderTarget, callback:Void->Void):Void
	{
		var arrayBuffer:GLBuffer = gl.getParameter(gl.ARRAY_BUFFER_BINDING);
		try
		{
			RenderGl.withGlRenderState(state, function():Void {
				gl.bindFramebuffer(gl.FRAMEBUFFER, cast target.framebuffer);
				gl.viewport(0, 0, Std.int(target.width), Std.int(target.height));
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

	public function resolve(target:GlRenderTarget):Void
	{
		if (target.resolveFramebuffer == null) return;
		RenderGl.withGlRenderState(state, function():Void {
			#if (js && flight_esm)
			RenderGl.endGlRenderPass(RenderGl.beginGlRenderPass(state, target));
			#else
			RenderGl.beginGlRenderPass(state, target, {preserveColor: true, preserveDepth: true});
			RenderGl.endGlRenderPass(state);
			#end
		});
	}

	public function read(target:GlRenderTarget, callback:Void->Void):Void
	{
		RenderGl.withGlRenderState(state, function():Void {
			gl.bindFramebuffer(gl.FRAMEBUFFER, cast (target.resolveFramebuffer == null ? target.framebuffer : target.resolveFramebuffer));
			callback();
		});
	}

	public function composite(target:GlRenderTarget, x:Int, y:Int, width:Int, height:Int):Void
	{
		if (compositeProgram == null)
		{
			compositeProgram = RenderGlContract.compileGlFullscreenProgram(state.gl,
				"#version 300 es\nprecision highp float;\nin vec2 v_texCoord;\nuniform sampler2D u_texture0;\nout vec4 fragColor;\n"
				+ "void main() { fragColor = texture(u_texture0, vec2(v_texCoord.x, 1.0 - v_texCoord.y)); }");
		}
		RenderGl.withGlRenderState(state, function():Void {
			RenderGlContract.drawGlFullscreenPass(state, compositeProgram, [target.texture], null, function(_, _):Void {
				gl.viewport(x, y, width, height);
				gl.disable(gl.SCISSOR_TEST);
				gl.disable(gl.STENCIL_TEST);
				gl.colorMask(true, true, true, true);
				gl.blendEquation(gl.FUNC_ADD);
				gl.blendFunc(gl.ONE, gl.ZERO);
			});
		});
	}

	public function release(target:GlRenderTarget):Void
	{
		#if (js && flight_esm)
		RenderGl.destroyGlTextureRenderTarget(target);
		#else
		RenderGl.destroyGlRenderTarget(state, target);
		#end
	}

	public function dispose():Void
	{
		if (compositeProgram != null) gl.deleteProgram(cast compositeProgram.program);
		if (vertices != null) gl2.deleteVertexArray(vertices);
		compositeProgram = null;
		vertices = null;
	}
}
#end
#end
