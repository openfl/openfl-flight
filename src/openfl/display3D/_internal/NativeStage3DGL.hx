package openfl.display3D._internal;

#if (openfl_flight_native_host && (hl || cpp) && !lime)
import flight.HostSdl.makeSdlHostGlContextCurrent;
import haxe.io.Bytes;
import openfl.display._internal.FlightDesktopHost;

/** Raw GL commands on Flight's current SDL context. Resource names belong to that context. **/
@:noCompletion
@:access(openfl.display._internal.FlightDesktopHost)
@:build(openfl.display3D._internal.NativeStage3DGLBuild.link())
class NativeStage3DGL
{
	private final host:FlightDesktopHost;

	public function new(host:FlightDesktopHost)
	{
		this.host = host;
		makeCurrent();
		if (!NativeGLAbi.load()) throw new haxe.Exception("Could not load the Stage3D OpenGL commands.");
	}

	public function makeCurrent():Void
	{
		if (host == null || host.sdlWindow == null || !makeSdlHostGlContextCurrent(host.sdlWindow))
			throw new haxe.Exception("Could not activate the Flight SDL OpenGL context.");
	}

	public inline function shaderSource(shader:Int, source:String):Void
	{
		final text = Bytes.ofString(source);
		NativeGLAbi.shaderSource(shader, pointer(text), text.length);
	}

	public inline function bindAttribLocation(program:Int, index:Int, name:String):Void
	{
		final text = Bytes.ofString(name + "\x00");
		NativeGLAbi.bindAttribLocation(program, index, pointer(text));
	}

	public inline function getUniformLocation(program:Int, name:String):Int
	{
		final text = Bytes.ofString(name + "\x00");
		return NativeGLAbi.getUniformLocation(program, pointer(text));
	}

	public inline function getShaderInfoLog(shader:Int):String
	{
		final buffer = Bytes.alloc(NativeGLAbi.get_shader_parameter(shader, 0x8B84));
		if (buffer.length == 0) return "";
		final length = NativeGLAbi.get_shader_log(shader, pointer(buffer), buffer.length);
		return buffer.getString(0, length);
	}

	public inline function getProgramInfoLog(program:Int):String
	{
		final buffer = Bytes.alloc(NativeGLAbi.get_program_parameter(program, 0x8B84));
		if (buffer.length == 0) return "";
		final length = NativeGLAbi.get_program_log(program, pointer(buffer), buffer.length);
		return buffer.getString(0, length);
	}

	public inline function bufferData(target:Int, data:Bytes, usage:Int):Void
	{
		NativeGLAbi.bufferData(target, data.length, pointer(data), usage);
	}

	public inline function bufferSubData(target:Int, offset:Int, data:Bytes):Void
	{
		NativeGLAbi.bufferSubData(target, offset, data.length, pointer(data));
	}

	public inline function texImage2D(target:Int, level:Int, internalFormat:Int, width:Int, height:Int, border:Int, format:Int, type:Int,
			pixels:Bytes):Void
	{
		NativeGLAbi.texImage2D(target, level, internalFormat, width, height, border, format, type, pixels == null ? null : pointer(pixels));
	}

	public inline function uniformMatrix4fv(location:Int, transpose:Bool, matrices:Bytes):Void
	{
		NativeGLAbi.uniformMatrix4fv(location, Std.int(matrices.length / 64), transpose, pointer(matrices));
	}

	public inline function readPixels(x:Int, y:Int, width:Int, height:Int, format:Int, type:Int, pixels:Bytes):Void
	{
		NativeGLAbi.readPixels(x, y, width, height, format, type, pointer(pixels));
	}

	public inline function createBuffer():Int return NativeGLAbi.create_buffer();
	public inline function deleteBuffer(buffer:Int):Void NativeGLAbi.delete_buffer(buffer);
	public inline function createVertexArray():Int return NativeGLAbi.create_vertexArray();
	public inline function deleteVertexArray(array:Int):Void NativeGLAbi.delete_vertexArray(array);
	public inline function createTexture():Int return NativeGLAbi.create_texture();
	public inline function deleteTexture(texture:Int):Void NativeGLAbi.delete_texture(texture);
	public inline function getShaderParameter(shader:Int, parameter:Int):Int return NativeGLAbi.get_shader_parameter(shader, parameter);
	public inline function getProgramParameter(program:Int, parameter:Int):Int return NativeGLAbi.get_program_parameter(program, parameter);

	private static inline function pointer(bytes:Bytes):NativeGLBytes
	{
		#if hl
		return bytes.getData().bytes;
		#else
		return cpp.Pointer.ofArray(bytes.getData()).raw;
		#end
	}

	public inline function getError():Int
	{
		return NativeGLAbi.getError();
	}

	public inline function createShader(type:Int):Int
	{
		return NativeGLAbi.createShader(type);
	}

	public inline function compileShader(shader:Int):Void
	{
		NativeGLAbi.compileShader(shader);
	}

	public inline function deleteShader(shader:Int):Void
	{
		NativeGLAbi.deleteShader(shader);
	}

	public inline function createProgram():Int
	{
		return NativeGLAbi.createProgram();
	}

	public inline function attachShader(program:Int, shader:Int):Void
	{
		NativeGLAbi.attachShader(program, shader);
	}

	public inline function linkProgram(program:Int):Void
	{
		NativeGLAbi.linkProgram(program);
	}

	public inline function useProgram(program:Int):Void
	{
		NativeGLAbi.useProgram(program);
	}

	public inline function deleteProgram(program:Int):Void
	{
		NativeGLAbi.deleteProgram(program);
	}

	public inline function uniform1i(location:Int, value:Int):Void
	{
		NativeGLAbi.uniform1i(location, value);
	}

	public inline function uniform4f(location:Int, x:Float, y:Float, z:Float, w:Float):Void
	{
		NativeGLAbi.uniform4f(location, x, y, z, w);
	}

	public inline function bindBuffer(target:Int, buffer:Int):Void
	{
		NativeGLAbi.bindBuffer(target, buffer);
	}

	public inline function bindVertexArray(array:Int):Void
	{
		NativeGLAbi.bindVertexArray(array);
	}

	public inline function enableVertexAttribArray(index:Int):Void
	{
		NativeGLAbi.enableVertexAttribArray(index);
	}

	public inline function disableVertexAttribArray(index:Int):Void
	{
		NativeGLAbi.disableVertexAttribArray(index);
	}

	public inline function vertexAttribPointer(index:Int, size:Int, type:Int, normalized:Bool, stride:Int, offset:Int):Void
	{
		NativeGLAbi.vertexAttribPointer(index, size, type, normalized, stride, offset);
	}

	public inline function drawElements(mode:Int, count:Int, type:Int, offset:Int):Void
	{
		NativeGLAbi.drawElements(mode, count, type, offset);
	}

	public inline function viewport(x:Int, y:Int, width:Int, height:Int):Void
	{
		NativeGLAbi.viewport(x, y, width, height);
	}

	public inline function clearColor(red:Float, green:Float, blue:Float, alpha:Float):Void
	{
		NativeGLAbi.clearColor(red, green, blue, alpha);
	}

	public inline function clear(mask:Int):Void
	{
		NativeGLAbi.clear(mask);
	}

	public inline function enable(capability:Int):Void
	{
		NativeGLAbi.enable(capability);
	}

	public inline function disable(capability:Int):Void
	{
		NativeGLAbi.disable(capability);
	}

	public inline function activeTexture(texture:Int):Void
	{
		NativeGLAbi.activeTexture(texture);
	}

	public inline function bindTexture(target:Int, texture:Int):Void
	{
		NativeGLAbi.bindTexture(target, texture);
	}

	public inline function texParameteri(target:Int, parameter:Int, value:Int):Void
	{
		NativeGLAbi.texParameteri(target, parameter, value);
	}

	public inline function generateMipmap(target:Int):Void
	{
		NativeGLAbi.generateMipmap(target);
	}

	public inline function bindFramebuffer(target:Int, framebuffer:Int):Void
	{
		NativeGLAbi.bindFramebuffer(target, framebuffer);
	}

	public inline function bindRenderbuffer(target:Int, renderbuffer:Int):Void
	{
		NativeGLAbi.bindRenderbuffer(target, renderbuffer);
	}

	public inline function renderbufferStorage(target:Int, format:Int, width:Int, height:Int):Void
	{
		NativeGLAbi.renderbufferStorage(target, format, width, height);
	}

	public inline function renderbufferStorageMultisample(target:Int, samples:Int, format:Int, width:Int, height:Int):Void
	{
		NativeGLAbi.renderbufferStorageMultisample(target, samples, format, width, height);
	}

	public inline function framebufferRenderbuffer(target:Int, attachment:Int, renderbufferTarget:Int, renderbuffer:Int):Void
	{
		NativeGLAbi.framebufferRenderbuffer(target, attachment, renderbufferTarget, renderbuffer);
	}

	public inline function checkFramebufferStatus(target:Int):Int
	{
		return NativeGLAbi.checkFramebufferStatus(target);
	}

	public inline function blitFramebuffer(srcLeft:Int, srcBottom:Int, srcRight:Int, srcTop:Int, dstLeft:Int, dstBottom:Int, dstRight:Int, dstTop:Int, mask:Int, filter:Int):Void
	{
		NativeGLAbi.blitFramebuffer(srcLeft, srcBottom, srcRight, srcTop, dstLeft, dstBottom, dstRight, dstTop, mask, filter);
	}

	public inline function isEnabled(capability:Int):Bool
	{
		return NativeGLAbi.isEnabled(capability);
	}

	public inline function createFramebuffer():Int
	{
		return NativeGLAbi.create_framebuffer();
	}

	public inline function deleteFramebuffer(framebuffer:Int):Void
	{
		NativeGLAbi.delete_framebuffer(framebuffer);
	}

	public inline function createRenderbuffer():Int
	{
		return NativeGLAbi.create_renderbuffer();
	}

	public inline function deleteRenderbuffer(renderbuffer:Int):Void
	{
		NativeGLAbi.delete_renderbuffer(renderbuffer);
	}

	public inline function getInteger(parameter:Int):Int
	{
		return NativeGLAbi.getInteger(parameter);
	}

	public function getViewport():Array<Int>
	{
		final viewport = Bytes.alloc(16);
		NativeGLAbi.getViewport(pointer(viewport));
		return [viewport.getInt32(0), viewport.getInt32(4), viewport.getInt32(8), viewport.getInt32(12)];
	}
}

private typedef NativeGLBytes = #if hl hl.Bytes #else cpp.RawPointer<cpp.UInt8> #end;

#if cpp
@:include("openfl_stage3d.h")
#end
@:unreflective
private extern class NativeGLAbi
{
	#if hl @:hlNative("openfl_stage3d", "load") #else @:native("openfl_stage3d_load") #end
	static function load():Bool;

	#if hl @:hlNative("openfl_stage3d", "shaderSource") #else @:native("openfl_stage3d_shaderSource") #end
	static function shaderSource(shader:Int, source:NativeGLBytes, length:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "bindAttribLocation") #else @:native("openfl_stage3d_bindAttribLocation") #end
	static function bindAttribLocation(program:Int, index:Int, name:NativeGLBytes):Void;

	#if hl @:hlNative("openfl_stage3d", "getUniformLocation") #else @:native("openfl_stage3d_getUniformLocation") #end
	static function getUniformLocation(program:Int, name:NativeGLBytes):Int;

	#if hl @:hlNative("openfl_stage3d", "bufferData") #else @:native("openfl_stage3d_bufferData") #end
	static function bufferData(target:Int, size:Int, data:NativeGLBytes, usage:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "bufferSubData") #else @:native("openfl_stage3d_bufferSubData") #end
	static function bufferSubData(target:Int, offset:Int, size:Int, data:NativeGLBytes):Void;

	#if hl @:hlNative("openfl_stage3d", "texImage2D") #else @:native("openfl_stage3d_texImage2D") #end
	static function texImage2D(target:Int, level:Int, internalFormat:Int, width:Int, height:Int, border:Int, format:Int, type:Int, pixels:NativeGLBytes):Void;

	#if hl @:hlNative("openfl_stage3d", "uniformMatrix4fv") #else @:native("openfl_stage3d_uniformMatrix4fv") #end
	static function uniformMatrix4fv(location:Int, count:Int, transpose:Bool, matrices:NativeGLBytes):Void;

	#if hl @:hlNative("openfl_stage3d", "readPixels") #else @:native("openfl_stage3d_readPixels") #end
	static function readPixels(x:Int, y:Int, width:Int, height:Int, format:Int, type:Int, pixels:NativeGLBytes):Void;

	#if hl @:hlNative("openfl_stage3d", "create_buffer") #else @:native("openfl_stage3d_create_buffer") #end
	static function create_buffer():Int;

	#if hl @:hlNative("openfl_stage3d", "delete_buffer") #else @:native("openfl_stage3d_delete_buffer") #end
	static function delete_buffer(buffer:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "create_vertexArray") #else @:native("openfl_stage3d_create_vertexArray") #end
	static function create_vertexArray():Int;

	#if hl @:hlNative("openfl_stage3d", "delete_vertexArray") #else @:native("openfl_stage3d_delete_vertexArray") #end
	static function delete_vertexArray(array:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "create_texture") #else @:native("openfl_stage3d_create_texture") #end
	static function create_texture():Int;

	#if hl @:hlNative("openfl_stage3d", "delete_texture") #else @:native("openfl_stage3d_delete_texture") #end
	static function delete_texture(texture:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "get_shader_parameter") #else @:native("openfl_stage3d_get_shader_parameter") #end
	static function get_shader_parameter(shader:Int, parameter:Int):Int;

	#if hl @:hlNative("openfl_stage3d", "get_program_parameter") #else @:native("openfl_stage3d_get_program_parameter") #end
	static function get_program_parameter(program:Int, parameter:Int):Int;

	#if hl @:hlNative("openfl_stage3d", "get_shader_log") #else @:native("openfl_stage3d_get_shader_log") #end
	static function get_shader_log(shader:Int, buffer:NativeGLBytes, capacity:Int):Int;

	#if hl @:hlNative("openfl_stage3d", "get_program_log") #else @:native("openfl_stage3d_get_program_log") #end
	static function get_program_log(program:Int, buffer:NativeGLBytes, capacity:Int):Int;

	#if hl @:hlNative("openfl_stage3d", "getError") #else @:native("openfl_stage3d_getError") #end
	static function getError():Int;

	#if hl @:hlNative("openfl_stage3d", "createShader") #else @:native("openfl_stage3d_createShader") #end
	static function createShader(type:Int):Int;

	#if hl @:hlNative("openfl_stage3d", "compileShader") #else @:native("openfl_stage3d_compileShader") #end
	static function compileShader(shader:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "deleteShader") #else @:native("openfl_stage3d_deleteShader") #end
	static function deleteShader(shader:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "createProgram") #else @:native("openfl_stage3d_createProgram") #end
	static function createProgram():Int;

	#if hl @:hlNative("openfl_stage3d", "attachShader") #else @:native("openfl_stage3d_attachShader") #end
	static function attachShader(program:Int, shader:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "linkProgram") #else @:native("openfl_stage3d_linkProgram") #end
	static function linkProgram(program:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "useProgram") #else @:native("openfl_stage3d_useProgram") #end
	static function useProgram(program:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "deleteProgram") #else @:native("openfl_stage3d_deleteProgram") #end
	static function deleteProgram(program:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "uniform1i") #else @:native("openfl_stage3d_uniform1i") #end
	static function uniform1i(location:Int, value:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "uniform4f") #else @:native("openfl_stage3d_uniform4f") #end
	static function uniform4f(location:Int, x:Float, y:Float, z:Float, w:Float):Void;

	#if hl @:hlNative("openfl_stage3d", "bindBuffer") #else @:native("openfl_stage3d_bindBuffer") #end
	static function bindBuffer(target:Int, buffer:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "bindVertexArray") #else @:native("openfl_stage3d_bindVertexArray") #end
	static function bindVertexArray(array:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "enableVertexAttribArray") #else @:native("openfl_stage3d_enableVertexAttribArray") #end
	static function enableVertexAttribArray(index:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "disableVertexAttribArray") #else @:native("openfl_stage3d_disableVertexAttribArray") #end
	static function disableVertexAttribArray(index:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "vertexAttribPointer") #else @:native("openfl_stage3d_vertexAttribPointer") #end
	static function vertexAttribPointer(index:Int, size:Int, type:Int, normalized:Bool, stride:Int, offset:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "drawElements") #else @:native("openfl_stage3d_drawElements") #end
	static function drawElements(mode:Int, count:Int, type:Int, offset:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "viewport") #else @:native("openfl_stage3d_viewport") #end
	static function viewport(x:Int, y:Int, width:Int, height:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "clearColor") #else @:native("openfl_stage3d_clearColor") #end
	static function clearColor(red:Float, green:Float, blue:Float, alpha:Float):Void;

	#if hl @:hlNative("openfl_stage3d", "clear") #else @:native("openfl_stage3d_clear") #end
	static function clear(mask:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "enable") #else @:native("openfl_stage3d_enable") #end
	static function enable(capability:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "disable") #else @:native("openfl_stage3d_disable") #end
	static function disable(capability:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "activeTexture") #else @:native("openfl_stage3d_activeTexture") #end
	static function activeTexture(texture:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "bindTexture") #else @:native("openfl_stage3d_bindTexture") #end
	static function bindTexture(target:Int, texture:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "texParameteri") #else @:native("openfl_stage3d_texParameteri") #end
	static function texParameteri(target:Int, parameter:Int, value:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "generateMipmap") #else @:native("openfl_stage3d_generateMipmap") #end
	static function generateMipmap(target:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "bindFramebuffer") #else @:native("openfl_stage3d_bindFramebuffer") #end
	static function bindFramebuffer(target:Int, framebuffer:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "bindRenderbuffer") #else @:native("openfl_stage3d_bindRenderbuffer") #end
	static function bindRenderbuffer(target:Int, renderbuffer:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "renderbufferStorage") #else @:native("openfl_stage3d_renderbufferStorage") #end
	static function renderbufferStorage(target:Int, format:Int, width:Int, height:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "renderbufferStorageMultisample") #else @:native("openfl_stage3d_renderbufferStorageMultisample") #end
	static function renderbufferStorageMultisample(target:Int, samples:Int, format:Int, width:Int, height:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "framebufferRenderbuffer") #else @:native("openfl_stage3d_framebufferRenderbuffer") #end
	static function framebufferRenderbuffer(target:Int, attachment:Int, renderbufferTarget:Int, renderbuffer:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "checkFramebufferStatus") #else @:native("openfl_stage3d_checkFramebufferStatus") #end
	static function checkFramebufferStatus(target:Int):Int;

	#if hl @:hlNative("openfl_stage3d", "blitFramebuffer") #else @:native("openfl_stage3d_blitFramebuffer") #end
	static function blitFramebuffer(srcLeft:Int, srcBottom:Int, srcRight:Int, srcTop:Int, dstLeft:Int, dstBottom:Int, dstRight:Int, dstTop:Int, mask:Int, filter:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "isEnabled") #else @:native("openfl_stage3d_isEnabled") #end
	static function isEnabled(capability:Int):Bool;

	#if hl @:hlNative("openfl_stage3d", "create_framebuffer") #else @:native("openfl_stage3d_create_framebuffer") #end
	static function create_framebuffer():Int;

	#if hl @:hlNative("openfl_stage3d", "delete_framebuffer") #else @:native("openfl_stage3d_delete_framebuffer") #end
	static function delete_framebuffer(framebuffer:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "create_renderbuffer") #else @:native("openfl_stage3d_create_renderbuffer") #end
	static function create_renderbuffer():Int;

	#if hl @:hlNative("openfl_stage3d", "delete_renderbuffer") #else @:native("openfl_stage3d_delete_renderbuffer") #end
	static function delete_renderbuffer(renderbuffer:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "getInteger") #else @:native("openfl_stage3d_getInteger") #end
	static function getInteger(parameter:Int):Int;

	#if hl @:hlNative("openfl_stage3d", "getViewport") #else @:native("openfl_stage3d_getViewport") #end
	static function getViewport(out:NativeGLBytes):Void;

}
#end
