package lime.graphics;

#if (openfl_flight_native_host && (hl || cpp))
import haxe.Int64;
import flighthost.NativeGLCommands;
import flighthost.NativeGLObject.NativeGLObjectType;
import lime.graphics.opengl.GL;
import lime.graphics.opengl.GL.GLObject;
import lime.graphics.opengl.GLActiveInfo;
import lime.graphics.opengl.GLContextAttributes;
import lime.graphics.opengl.GLBuffer;
import lime.graphics.opengl.GLFramebuffer;
import lime.graphics.opengl.GLProgram;
import lime.graphics.opengl.GLQuery;
import lime.graphics.opengl.GLRenderbuffer;
import lime.graphics.opengl.GLSampler;
import lime.graphics.opengl.GLShaderPrecisionFormat;
import lime.graphics.opengl.GLSync;
import lime.graphics.opengl.GLShader;
import lime.graphics.opengl.GLTransformFeedback;
import lime.graphics.opengl.GLTexture;
import lime.graphics.opengl.GLUniformLocation;
import lime.graphics.opengl.GLVertexArrayObject;
import haxe.io.Bytes;
import lime.utils.DataPointer;
import lime.utils.Float32Array;
import lime.utils.UInt32Array;
import lime.utils.Int32Array;
import lime.graphics.opengl.ext.NativeGLExtensions;

@:forward(MAX_TEXTURE_SIZE, MAX_VIEWPORT_DIMS, VIEWPORT, VENDOR, VERSION, RENDERER, SHADING_LANGUAGE_VERSION, COLOR_BUFFER_BIT, DEPTH_BUFFER_BIT,
	STENCIL_BUFFER_BIT, SCISSOR_TEST, ARRAY_BUFFER, ELEMENT_ARRAY_BUFFER, FRAMEBUFFER, RENDERBUFFER, TEXTURE_2D,
	COMPILE_STATUS, LINK_STATUS, VERTEX_SHADER, FRAGMENT_SHADER, STATIC_DRAW)
@:transitive
abstract OpenGLRenderContext(NativeGLCommands) from NativeGLCommands to NativeGLCommands
{
	private inline function commands():NativeGLCommands
	{
		this.makeCurrent();
		return this;
	}

	private inline function objectName(type:NativeGLObjectType, object:GLObject):Int
	{
		return this.objectName(type, GLObject.unwrap(object));
	}

	public inline function getInteger(pname:Int):Int
	{
		return commands().getInteger(pname);
	}

	public inline function getError():Int
	{
		return commands().getError();
	}

	public inline function clear(mask:Int):Void
	{
		commands().clear(mask);
	}

	public inline function clearColor(red:Float, green:Float, blue:Float, alpha:Float):Void
	{
		commands().clearColor(red, green, blue, alpha);
	}

	public inline function finish():Void
	{
		commands().finish();
	}

	public inline function hint(target:Int, mode:Int):Void
	{
		commands().hint(target, mode);
	}

	public inline function lineWidth(width:Float):Void
	{
		commands().lineWidth(width);
	}

	public inline function pixelStorei(pname:Int, param:Int):Void
	{
		commands().pixelStorei(pname, param);
	}

	public inline function texParameterf(target:Int, pname:Int, param:Float):Void
	{
		commands().texParameterf(target, pname, param);
	}

	public inline function getTexParameterf(target:Int, pname:Int):Float
	{
		return commands().getTexParameterf(target, pname);
	}

	public inline function getTexParameteri(target:Int, pname:Int):Int
	{
		return commands().getTexParameteri(target, pname);
	}

	public inline function flush():Void
	{
		commands().flush();
	}

	public inline function viewport(x:Int, y:Int, width:Int, height:Int):Void
	{
		commands().viewport(x, y, width, height);
	}

	public inline function scissor(x:Int, y:Int, width:Int, height:Int):Void
	{
		commands().scissor(x, y, width, height);
	}

	public inline function enable(cap:Int):Void
	{
		commands().enable(cap);
	}

	public inline function disable(cap:Int):Void
	{
		commands().disable(cap);
	}

	public inline function isEnabled(cap:Int):Bool
	{
		return commands().isEnabled(cap);
	}

	public inline function activeTexture(texture:Int):Void
	{
		commands().activeTexture(texture);
	}

	public inline function blendEquation(mode:Int):Void
	{
		commands().blendEquation(mode);
	}

	public inline function blendFunc(sfactor:Int, dfactor:Int):Void
	{
		commands().blendFunc(sfactor, dfactor);
	}

	public inline function blendColor(red:Float, green:Float, blue:Float, alpha:Float):Void
	{
		commands().blendColor(red, green, blue, alpha);
	}

	public inline function blendEquationSeparate(modeRGB:Int, modeAlpha:Int):Void
	{
		commands().blendEquationSeparate(modeRGB, modeAlpha);
	}

	public inline function blendFuncSeparate(srcRGB:Int, dstRGB:Int, srcAlpha:Int, dstAlpha:Int):Void
	{
		commands().blendFuncSeparate(srcRGB, dstRGB, srcAlpha, dstAlpha);
	}

	public inline function clearDepthf(depth:Float):Void
	{
		commands().clearDepth(depth);
	}

	public inline function depthRangef(zNear:Float, zFar:Float):Void
	{
		commands().depthRange(zNear, zFar);
	}

	public inline function clearDepth(depth:Float):Void
	{
		commands().clearDepth(depth);
	}

	public inline function clearStencil(s:Int):Void
	{
		commands().clearStencil(s);
	}

	public inline function colorMask(red:Bool, green:Bool, blue:Bool, alpha:Bool):Void
	{
		commands().colorMask(red, green, blue, alpha);
	}

	public inline function cullFace(mode:Int):Void
	{
		commands().cullFace(mode);
	}

	public inline function depthFunc(func:Int):Void
	{
		commands().depthFunc(func);
	}

	public inline function depthMask(flag:Bool):Void
	{
		commands().depthMask(flag);
	}

	public inline function disableVertexAttribArray(index:Int):Void
	{
		commands().disableVertexAttribArray(index);
	}

	public function vertexAttribPointer(index:Int, size:Int, type:Int, normalized:Bool, stride:Int, offset:DataPointer):Void
	{
		commands().vertexAttribPointer(index, size, type, normalized, stride, vertexBufferOffset(offset));
	}

	public function vertexAttribIPointer(index:Int, size:Int, type:Int, stride:Int, offset:DataPointer):Void
	{
		commands().vertexAttribIPointer(index, size, type, stride, vertexBufferOffset(offset));
	}

	public function vertexAttribDivisor(index:Int, divisor:Int):Void
	{
		commands().vertexAttribDivisor(index, divisor);
	}

	public function drawArrays(mode:Int, first:Int, count:Int):Void
	{
		commands().drawArrays(mode, first, count);
	}

	public function drawArraysInstanced(mode:Int, first:Int, count:Int, instanceCount:Int):Void
	{
		commands().drawArraysInstanced(mode, first, count, instanceCount);
	}

	public function drawElements(mode:Int, count:Int, type:Int, offset:DataPointer):Void
	{
		commands().drawElements(mode, count, type, vertexBufferOffset(offset));
	}

	public function drawElementsInstanced(mode:Int, count:Int, type:Int, offset:DataPointer, instanceCount:Int):Void
	{
		commands().drawElementsInstanced(mode, count, type, vertexBufferOffset(offset), instanceCount);
	}

	public function drawRangeElements(mode:Int, start:Int, end:Int, count:Int, type:Int, offset:DataPointer):Void
	{
		commands().drawRangeElements(mode, start, end, count, type, vertexBufferOffset(offset));
	}

	private static function vertexBufferOffset(pointer:DataPointer):Int
	{
		if (pointer?.bytes != null) throw new haxe.Exception("The active OpenGL context requires a bound buffer and a byte offset.");
		return pointer?.offset ?? 0;
	}

	public inline function enableVertexAttribArray(index:Int):Void
	{
		commands().enableVertexAttribArray(index);
	}

	public inline function frontFace(mode:Int):Void
	{
		commands().frontFace(mode);
	}

	public inline function generateMipmap(target:Int):Void
	{
		commands().generateMipmap(target);
	}

	public inline function stencilFunc(func:Int, ref:Int, mask:Int):Void
	{
		commands().stencilFunc(func, ref, mask);
	}

	public inline function stencilMask(mask:Int):Void
	{
		commands().stencilMask(mask);
	}

	public inline function stencilFuncSeparate(face:Int, func:Int, ref:Int, mask:Int):Void
	{
		commands().stencilFuncSeparate(face, func, ref, mask);
	}

	public inline function stencilMaskSeparate(face:Int, mask:Int):Void
	{
		commands().stencilMaskSeparate(face, mask);
	}

	public inline function stencilOp(fail:Int, zfail:Int, zpass:Int):Void
	{
		commands().stencilOp(fail, zfail, zpass);
	}

	public inline function stencilOpSeparate(face:Int, fail:Int, zfail:Int, zpass:Int):Void
	{
		commands().stencilOpSeparate(face, fail, zfail, zpass);
	}

	public inline function texParameteri(target:Int, pname:Int, param:Int):Void
	{
		commands().texParameteri(target, pname, param);
	}

	public function getTexParameter(target:Int, pname:Int):Dynamic
	{
		return switch (pname)
		{
			case GL.TEXTURE_MAX_LOD, GL.TEXTURE_MIN_LOD:
				getTexParameterf(target, pname);
			case GL.TEXTURE_IMMUTABLE_FORMAT:
				getTexParameteri(target, pname) != 0;
			default:
				getTexParameteri(target, pname);
		};
	}

	public function getParameter(pname:Int):Dynamic
	{
		final gl = commands();
		return switch (pname)
		{
			case GL.ARRAY_BUFFER_BINDING, GL.ELEMENT_ARRAY_BUFFER_BINDING, GL.TRANSFORM_FEEDBACK_BUFFER_BINDING:
				GLObject.wrap(gl.rememberObject(BUFFER, gl.getInteger(pname)));
			case GL.FRAMEBUFFER_BINDING:
				GLObject.wrap(gl.rememberObject(FRAMEBUFFER, gl.getInteger(pname)));
			case GL.RENDERBUFFER_BINDING:
				GLObject.wrap(gl.rememberObject(RENDERBUFFER, gl.getInteger(pname)));
			case GL.TEXTURE_BINDING_2D, GL.TEXTURE_BINDING_CUBE_MAP:
				GLObject.wrap(gl.rememberObject(TEXTURE, gl.getInteger(pname)));
			case GL.TRANSFORM_FEEDBACK_BINDING:
				GLObject.wrap(gl.rememberObject(TRANSFORM_FEEDBACK, gl.getInteger(pname)));
			case GL.CURRENT_PROGRAM:
				GLObject.wrap(gl.rememberObject(PROGRAM, gl.getInteger(pname)));
			case GL.BLEND, GL.CULL_FACE, GL.DEPTH_TEST, GL.DEPTH_WRITEMASK, GL.DITHER, GL.POLYGON_OFFSET_FILL, GL.SAMPLE_COVERAGE_INVERT,
					GL.SCISSOR_TEST, GL.STENCIL_TEST, GL.UNPACK_FLIP_Y_WEBGL, GL.UNPACK_PREMULTIPLY_ALPHA_WEBGL:
				gl.getBoolean(pname);
			case GL.COLOR_WRITEMASK:
				final mask = haxe.io.Bytes.alloc(4);
				gl.getBooleanv(pname, mask, 0);
				[for (index in 0...4) mask.get(index) != 0];
			case GL.LINE_WIDTH, GL.POLYGON_OFFSET_FACTOR, GL.POLYGON_OFFSET_UNITS, GL.SAMPLE_COVERAGE_VALUE:
				gl.getFloat(pname);
			case GL.ALIASED_LINE_WIDTH_RANGE, GL.ALIASED_POINT_SIZE_RANGE, GL.COLOR_CLEAR_VALUE:
				final result = new Float32Array(pname == GL.COLOR_CLEAR_VALUE ? 4 : 2);
				final output:DataPointer = result;
				gl.getFloatv(pname, output.bytes, output.offset);
				result;
			case GL.SCISSOR_BOX:
				final result = new Int32Array(4);
				final output:DataPointer = result;
				gl.getIntegerv(pname, output.bytes, output.offset);
				result;
			case GL.COMPRESSED_TEXTURE_FORMATS:
				final result = new UInt32Array(gl.getInteger(GL.NUM_COMPRESSED_TEXTURE_FORMATS));
				final output:DataPointer = result;
				gl.getIntegerv(pname, output.bytes, output.offset);
				result;
			case GL.MAX_VIEWPORT_DIMS, GL.VIEWPORT:
				new Int32Array((gl.getParameter(pname) : Array<Int>));
			case GL.BLEND_COLOR, GL.DEPTH_RANGE:
				new Float32Array((gl.getParameter(pname) : Array<Float>));
			default:
				gl.getParameter(pname);
		};
	}

	public function bindBuffer(target:Int, buffer:GLBuffer):Void
	{
		commands().bindBuffer(target, objectName(BUFFER, buffer));
	}

	public function bufferData(target:Int, size:Int, srcData:DataPointer, usage:Int):Void
	{
		commands().bufferDataRange(target, srcData?.bytes, usage, srcData?.offset ?? 0, size);
	}

	public function bufferSubData(target:Int, dstByteOffset:Int, size:Int, srcData:DataPointer):Void
	{
		commands().bufferSubDataRange(target, dstByteOffset, srcData?.bytes, srcData?.offset ?? 0, size);
	}

	public function getBufferSubData(target:Int, offset:DataPointer, size:Int, data:DataPointer):Void
	{
		if (offset?.bytes != null) throw new haxe.Exception("OpenGL buffer readback requires a byte offset.");
		commands().getBufferSubData(target, offset?.offset ?? 0, data?.bytes, data?.offset ?? 0, size);
	}

	public function getBufferParameter(target:Int, pname:Int):Dynamic
	{
		return getBufferParameteri(target, pname);
	}

	public function getBufferParameteri(target:Int, pname:Int):Int
	{
		return commands().getBufferParameter(target, pname);
	}

	public inline function blitFramebuffer(srcX0:Int, srcY0:Int, srcX1:Int, srcY1:Int, dstX0:Int, dstY0:Int, dstX1:Int, dstY1:Int,
			mask:Int, filter:Int):Void
	{
		commands().blitFramebuffer(srcX0, srcY0, srcX1, srcY1, dstX0, dstY0, dstX1, dstY1, mask, filter);
	}

	public inline function readBuffer(src:Int):Void
	{
		commands().readBuffer(src);
	}

	public inline function clearBufferfi(buffer:Int, drawbuffer:Int, depth:Float, stencil:Int):Void
	{
		commands().clearBufferfi(buffer, drawbuffer, depth, stencil);
	}

	public inline function drawBuffers(buffers:Array<Int>):Void
	{
		commands().drawBuffers(buffers);
	}

	public inline function clearBufferfv(buffer:Int, drawbuffer:Int, value:DataPointer):Void
	{
		commands().clearBufferfv(buffer, drawbuffer, value?.bytes, value?.offset ?? 0);
	}

	public inline function clearBufferiv(buffer:Int, drawbuffer:Int, value:DataPointer):Void
	{
		commands().clearBufferiv(buffer, drawbuffer, value?.bytes, value?.offset ?? 0);
	}

	public inline function clearBufferuiv(buffer:Int, drawbuffer:Int, value:DataPointer):Void
	{
		commands().clearBufferuiv(buffer, drawbuffer, value?.bytes, value?.offset ?? 0);
	}

	public function bindFramebuffer(target:Int, framebuffer:GLFramebuffer):Void
	{
		commands().bindFramebuffer(target, objectName(FRAMEBUFFER, framebuffer));
	}

	public function bindRenderbuffer(target:Int, renderbuffer:GLRenderbuffer):Void
	{
		commands().bindRenderbuffer(target, objectName(RENDERBUFFER, renderbuffer));
	}

	public function bindTexture(target:Int, texture:GLTexture):Void
	{
		commands().bindTexture(target, objectName(TEXTURE, texture));
	}

	public function bindVertexArray(vertexArray:GLVertexArrayObject):Void
	{
		commands().bindVertexArray(objectName(VERTEX_ARRAY_OBJECT, vertexArray));
	}

	public function framebufferRenderbuffer(target:Int, attachment:Int, renderbuffertarget:Int, renderbuffer:GLRenderbuffer):Void
	{
		commands().framebufferRenderbuffer(target, attachment, renderbuffertarget, objectName(RENDERBUFFER, renderbuffer));
	}

	public inline function readPixels(x:Int, y:Int, width:Int, height:Int, format:Int, type:Int, data:DataPointer):Void
	{
		readPixelsView(x, y, width, height, format, type, data, null);
	}

	@:allow(lime.graphics.WebGL2RenderContext)
	private inline function readPixelsView(x:Int, y:Int, width:Int, height:Int, format:Int, type:Int, data:DataPointer, available:Null<Int>):Void
	{
		commands().readPixelsRange(x, y, width, height, format, type, data?.bytes, data?.offset ?? 0, available);
	}

	public inline function texImage2D(target:Int, level:Int, internalformat:Int, width:Int, height:Int, border:Int, format:Int,
			type:Int, data:DataPointer):Void
	{
		uploadTexImage2D(target, level, internalformat, width, height, border, format, type, data, null);
	}

	@:allow(lime.graphics.WebGL2RenderContext)
	@:allow(lime.graphics.opengl.GL)
	private inline function uploadTexImage2D(target:Int, level:Int, internalformat:Int, width:Int, height:Int, border:Int,
			format:Int, type:Int, data:DataPointer, available:Null<Int>):Void
	{
		commands().texImage2DRange(target, level, internalformat, width, height, border, format, type, data?.bytes, data?.offset ?? 0, available);
	}

	public inline function texImage3D(target:Int, level:Int, internalformat:Int, width:Int, height:Int, depth:Int, border:Int,
			format:Int, type:Int, data:DataPointer):Void
	{
		uploadTexImage3D(target, level, internalformat, width, height, depth, border, format, type, data, null);
	}

	@:allow(lime.graphics.WebGL2RenderContext)
	@:allow(lime.graphics.opengl.GL)
	private inline function uploadTexImage3D(target:Int, level:Int, internalformat:Int, width:Int, height:Int, depth:Int,
			border:Int, format:Int, type:Int, data:DataPointer, available:Null<Int>):Void
	{
		commands().texImage3DRange(target, level, internalformat, width, height, depth, border, format, type, data?.bytes, data?.offset ?? 0, available);
	}

	public inline function texSubImage2D(target:Int, level:Int, xoffset:Int, yoffset:Int, width:Int, height:Int, format:Int,
			type:Int, data:DataPointer):Void
	{
		uploadTexSubImage2D(target, level, xoffset, yoffset, width, height, format, type, data, null);
	}

	@:allow(lime.graphics.WebGL2RenderContext)
	@:allow(lime.graphics.opengl.GL)
	private inline function uploadTexSubImage2D(target:Int, level:Int, xoffset:Int, yoffset:Int, width:Int, height:Int,
			format:Int, type:Int, data:DataPointer, available:Null<Int>):Void
	{
		commands().texSubImage2DRange(target, level, xoffset, yoffset, width, height, format, type, data?.bytes, data?.offset ?? 0, available);
	}

	public inline function texSubImage3D(target:Int, level:Int, xoffset:Int, yoffset:Int, zoffset:Int, width:Int, height:Int,
			depth:Int, format:Int, type:Int, data:DataPointer):Void
	{
		uploadTexSubImage3D(target, level, xoffset, yoffset, zoffset, width, height, depth, format, type, data, null);
	}

	@:allow(lime.graphics.WebGL2RenderContext)
	@:allow(lime.graphics.opengl.GL)
	private inline function uploadTexSubImage3D(target:Int, level:Int, xoffset:Int, yoffset:Int, zoffset:Int, width:Int,
			height:Int, depth:Int, format:Int, type:Int, data:DataPointer, available:Null<Int>):Void
	{
		commands().texSubImage3DRange(target, level, xoffset, yoffset, zoffset, width, height, depth, format, type, data?.bytes, data?.offset ?? 0, available);
	}

	public inline function texStorage2D(target:Int, level:Int, internalformat:Int, width:Int, height:Int):Void
	{
		commands().texStorage2D(target, level, internalformat, width, height);
	}

	public inline function texStorage3D(target:Int, level:Int, internalformat:Int, width:Int, height:Int, depth:Int):Void
	{
		commands().texStorage3D(target, level, internalformat, width, height, depth);
	}

	public inline function copyTexImage2D(target:Int, level:Int, internalformat:Int, x:Int, y:Int, width:Int, height:Int, border:Int):Void
	{
		commands().copyTexImage2D(target, level, internalformat, x, y, width, height, border);
	}

	public inline function copyTexSubImage2D(target:Int, level:Int, xoffset:Int, yoffset:Int, x:Int, y:Int, width:Int, height:Int):Void
	{
		commands().copyTexSubImage2D(target, level, xoffset, yoffset, x, y, width, height);
	}

	public inline function copyTexSubImage3D(target:Int, level:Int, xoffset:Int, yoffset:Int, zoffset:Int, x:Int, y:Int, width:Int, height:Int):Void
	{
		commands().copyTexSubImage3D(target, level, xoffset, yoffset, zoffset, x, y, width, height);
	}

	public inline function framebufferTextureLayer(target:Int, attachment:Int, texture:GLTexture, level:Int, layer:Int):Void
	{
		commands().framebufferTextureLayer(target, attachment, objectName(TEXTURE, texture), level, layer);
	}

	public function getFramebufferAttachmentParameter(target:Int, attachment:Int, pname:Int):Dynamic
	{
		final gl = commands();
		final value = gl.getFramebufferAttachmentParameteri(target, attachment, pname);
		if (pname == GL.FRAMEBUFFER_ATTACHMENT_OBJECT_NAME && value != 0)
		{
			return switch (gl.getFramebufferAttachmentParameteri(target, attachment, GL.FRAMEBUFFER_ATTACHMENT_OBJECT_TYPE))
			{
				case GL.TEXTURE: (GLObject.wrap(gl.rememberObject(TEXTURE, value)) : GLTexture);
				case GL.RENDERBUFFER: (GLObject.wrap(gl.rememberObject(RENDERBUFFER, value)) : GLRenderbuffer);
				default: value;
			};
		}
		return value;
	}

	public inline function getFramebufferAttachmentParameteri(target:Int, attachment:Int, pname:Int):Int
	{
		return commands().getFramebufferAttachmentParameteri(target, attachment, pname);
	}

	public inline function getFramebufferAttachmentParameteriv(target:Int, attachment:Int, pname:Int, params:DataPointer):Void
	{
		commands().getFramebufferAttachmentParameteriv(target, attachment, pname, params?.bytes, params?.offset ?? 0);
	}

	public function getRenderbufferParameter(target:Int, pname:Int):Dynamic
	{
		return getRenderbufferParameteri(target, pname);
	}

	public inline function getRenderbufferParameteri(target:Int, pname:Int):Int
	{
		return commands().getRenderbufferParameteri(target, pname);
	}

	public inline function getRenderbufferParameteriv(target:Int, pname:Int, params:DataPointer):Void
	{
		commands().getRenderbufferParameteriv(target, pname, params?.bytes, params?.offset ?? 0);
	}

	public function framebufferTexture2D(target:Int, attachment:Int, textarget:Int, texture:GLTexture, level:Int):Void
	{
		commands().framebufferTexture2D(target, attachment, textarget, objectName(TEXTURE, texture), level);
	}

	public function checkFramebufferStatus(target:Int):Int
	{
		return commands().checkFramebufferStatus(target);
	}

	public function renderbufferStorage(target:Int, internalformat:Int, width:Int, height:Int):Void
	{
		commands().renderbufferStorage(target, internalformat, width, height);
	}

	public function renderbufferStorageMultisample(target:Int, samples:Int, internalformat:Int, width:Int, height:Int):Void
	{
		commands().renderbufferStorageMultisample(target, samples, internalformat, width, height);
	}

	public function shaderSource(shader:GLShader, source:String):Void
	{
		commands().shaderSource(objectName(SHADER, shader), source);
	}

	public function compileShader(shader:GLShader):Void
	{
		commands().compileShader(objectName(SHADER, shader));
	}

	private static function bufferOffset(value:DataPointer):Int
	{
		if (value?.bytes != null) throw new haxe.Exception("An OpenGL buffer offset must be numeric.");
		return value?.offset ?? 0;
	}

	public inline function beginTransformFeedback(primitiveNode:Int):Void
	{
		commands().beginTransformFeedback(primitiveNode);
	}

	public inline function endTransformFeedback():Void
	{
		commands().endTransformFeedback();
	}

	public inline function pauseTransformFeedback():Void
	{
		commands().pauseTransformFeedback();
	}

	public inline function resumeTransformFeedback():Void
	{
		commands().resumeTransformFeedback();
	}

	public inline function createTransformFeedback():GLTransformFeedback
	{
		return GLObject.wrap(this.createObject(TRANSFORM_FEEDBACK));
	}

	public inline function deleteTransformFeedback(transformFeedback:GLTransformFeedback):Void
	{
		this.deleteObject(TRANSFORM_FEEDBACK, GLObject.unwrap(transformFeedback));
	}

	public inline function isTransformFeedback(transformFeedback:GLTransformFeedback):Bool
	{
		return this.isObject(TRANSFORM_FEEDBACK, GLObject.unwrap(transformFeedback));
	}

	public inline function bindTransformFeedback(target:Int, transformFeedback:GLTransformFeedback):Void
	{
		commands().bindTransformFeedback(target, objectName(TRANSFORM_FEEDBACK, transformFeedback));
	}

	public inline function bindBufferBase(target:Int, index:Int, buffer:GLBuffer):Void
	{
		commands().bindBufferBase(target, index, objectName(BUFFER, buffer));
	}

	public inline function bindBufferRange(target:Int, index:Int, buffer:GLBuffer, offset:DataPointer, size:Int):Void
	{
		commands().bindBufferRange(target, index, objectName(BUFFER, buffer), bufferOffset(offset), size);
	}

	public inline function copyBufferSubData(readTarget:Int, writeTarget:Int, readOffset:DataPointer, writeOffset:DataPointer, size:Int):Void
	{
		commands().copyBufferSubData(readTarget, writeTarget, bufferOffset(readOffset), bufferOffset(writeOffset), size);
	}

	public inline function transformFeedbackVaryings(program:GLProgram, varyings:Array<String>, bufferMode:Int):Void
	{
		commands().transformFeedbackVaryings(objectName(PROGRAM, program), varyings, bufferMode);
	}

	public inline function vertexAttrib1f(index:Int, v0:Float):Void
	{
		commands().vertexAttrib1f(index, v0);
	}

	public inline function vertexAttrib1fv(index:Int, v:DataPointer):Void
	{
		commands().vertexAttrib1fv(index, v?.bytes, v?.offset ?? 0);
	}

	public inline function vertexAttrib2f(index:Int, v0:Float, v1:Float):Void
	{
		commands().vertexAttrib2f(index, v0, v1);
	}

	public inline function vertexAttrib2fv(index:Int, v:DataPointer):Void
	{
		commands().vertexAttrib2fv(index, v?.bytes, v?.offset ?? 0);
	}

	public inline function vertexAttrib3f(index:Int, v0:Float, v1:Float, v2:Float):Void
	{
		commands().vertexAttrib3f(index, v0, v1, v2);
	}

	public inline function vertexAttrib3fv(index:Int, v:DataPointer):Void
	{
		commands().vertexAttrib3fv(index, v?.bytes, v?.offset ?? 0);
	}

	public inline function vertexAttrib4f(index:Int, v0:Float, v1:Float, v2:Float, v3:Float):Void
	{
		commands().vertexAttrib4f(index, v0, v1, v2, v3);
	}

	public inline function vertexAttrib4fv(index:Int, v:DataPointer):Void
	{
		commands().vertexAttrib4fv(index, v?.bytes, v?.offset ?? 0);
	}

	public inline function vertexAttribI4i(index:Int, v0:Int, v1:Int, v2:Int, v3:Int):Void
	{
		commands().vertexAttribI4i(index, v0, v1, v2, v3);
	}

	public inline function vertexAttribI4iv(index:Int, v:DataPointer):Void
	{
		commands().vertexAttribI4iv(index, v?.bytes, v?.offset ?? 0);
	}

	public inline function vertexAttribI4ui(index:Int, v0:Int, v1:Int, v2:Int, v3:Int):Void
	{
		commands().vertexAttribI4ui(index, v0, v1, v2, v3);
	}

	public inline function vertexAttribI4uiv(index:Int, v:DataPointer):Void
	{
		commands().vertexAttribI4uiv(index, v?.bytes, v?.offset ?? 0);
	}

	public inline function getVertexAttribf(index:Int, pname:Int):Float
	{
		return commands().getVertexAttribf(index, pname);
	}

	public inline function getVertexAttribfv(index:Int, pname:Int, params:DataPointer):Void
	{
		commands().getVertexAttribfv(index, pname, params?.bytes, params?.offset ?? 0);
	}

	public inline function getVertexAttribi(index:Int, pname:Int):Int
	{
		return commands().getVertexAttribi(index, pname);
	}

	public inline function getVertexAttribiv(index:Int, pname:Int, params:DataPointer):Void
	{
		commands().getVertexAttribiv(index, pname, params?.bytes, params?.offset ?? 0);
	}

	public inline function getVertexAttribIi(index:Int, pname:Int):Int
	{
		return commands().getVertexAttribIi(index, pname);
	}

	public inline function getVertexAttribIiv(index:Int, pname:Int, params:DataPointer):Void
	{
		commands().getVertexAttribIiv(index, pname, params?.bytes, params?.offset ?? 0);
	}

	public inline function getVertexAttribIui(index:Int, pname:Int):Int
	{
		return commands().getVertexAttribIui(index, pname);
	}

	public inline function getVertexAttribIuiv(index:Int, pname:Int, params:DataPointer):Void
	{
		commands().getVertexAttribIuiv(index, pname, params?.bytes, params?.offset ?? 0);
	}

	public inline function getVertexAttrib(index:Int, pname:Int):Dynamic
	{
		return commands().getVertexAttribi(index, pname);
	}

	public inline function getVertexAttribPointerv(index:Int, pname:Int):DataPointer
	{
		return commands().getVertexAttribOffset(index, pname);
	}

	public inline function getTexParameterfv(target:Int, pname:Int, params:DataPointer):Void
	{
		commands().getTexParameterVector(target, pname, true, params?.bytes, params?.offset ?? 0);
	}

	public inline function getTexParameteriv(target:Int, pname:Int, params:DataPointer):Void
	{
		commands().getTexParameterVector(target, pname, false, params?.bytes, params?.offset ?? 0);
	}

	public inline function invalidateFramebuffer(target:Int, attachments:Array<Int>):Void
	{
		commands().invalidateFramebuffer(target, attachments);
	}

	public inline function invalidateSubFramebuffer(target:Int, attachments:Array<Int>, x:Int, y:Int, width:Int, height:Int):Void
	{
		commands().invalidateSubFramebuffer(target, attachments, x, y, width, height);
	}

	public inline function compressedTexImage2D(target:Int, level:Int, internalformat:Int, width:Int, height:Int, border:Int,
			imageSize:Int, data:DataPointer):Void
	{
		uploadCompressedTexImage2D(target, level, internalformat, width, height, border, imageSize, data, null);
	}

	@:allow(lime.graphics.WebGL2RenderContext)
	private inline function uploadCompressedTexImage2D(target:Int, level:Int, internalformat:Int, width:Int, height:Int,
			border:Int, imageSize:Int, data:DataPointer, available:Null<Int>):Void
	{
		commands().compressedTexImage2DRange(target, level, internalformat, width, height, border, imageSize, data?.bytes, data?.offset ?? 0, available);
	}

	public inline function compressedTexImage3D(target:Int, level:Int, internalformat:Int, width:Int, height:Int, depth:Int,
			border:Int, imageSize:Int, data:DataPointer):Void
	{
		uploadCompressedTexImage3D(target, level, internalformat, width, height, depth, border, imageSize, data, null);
	}

	@:allow(lime.graphics.WebGL2RenderContext)
	private inline function uploadCompressedTexImage3D(target:Int, level:Int, internalformat:Int, width:Int, height:Int,
			depth:Int, border:Int, imageSize:Int, data:DataPointer, available:Null<Int>):Void
	{
		commands().compressedTexImage3DRange(target, level, internalformat, width, height, depth, border, imageSize, data?.bytes, data?.offset ?? 0, available);
	}

	public inline function compressedTexSubImage2D(target:Int, level:Int, xoffset:Int, yoffset:Int, width:Int, height:Int,
			format:Int, imageSize:Int, data:DataPointer):Void
	{
		uploadCompressedTexSubImage2D(target, level, xoffset, yoffset, width, height, format, imageSize, data, null);
	}

	@:allow(lime.graphics.WebGL2RenderContext)
	private inline function uploadCompressedTexSubImage2D(target:Int, level:Int, xoffset:Int, yoffset:Int, width:Int, height:Int,
			format:Int, imageSize:Int, data:DataPointer, available:Null<Int>):Void
	{
		commands().compressedTexSubImage2DRange(target, level, xoffset, yoffset, width, height, format, imageSize, data?.bytes, data?.offset ?? 0, available);
	}

	public inline function compressedTexSubImage3D(target:Int, level:Int, xoffset:Int, yoffset:Int, zoffset:Int, width:Int,
			height:Int, depth:Int, format:Int, imageSize:Int, data:DataPointer):Void
	{
		uploadCompressedTexSubImage3D(target, level, xoffset, yoffset, zoffset, width, height, depth, format, imageSize, data, null);
	}

	@:allow(lime.graphics.WebGL2RenderContext)
	private inline function uploadCompressedTexSubImage3D(target:Int, level:Int, xoffset:Int, yoffset:Int, zoffset:Int, width:Int,
			height:Int, depth:Int, format:Int, imageSize:Int, data:DataPointer, available:Null<Int>):Void
	{
		commands().compressedTexSubImage3DRange(target, level, xoffset, yoffset, zoffset, width, height, depth, format, imageSize, data?.bytes, data?.offset ?? 0, available);
	}

	public inline function mapBufferRange(target:Int, offset:DataPointer, length:Int, access:Int):DataPointer
	{
		final bytes = commands().mapBufferRange(target, vertexBufferOffset(offset), length, access);
		return bytes == null ? null : (bytes : DataPointer);
	}

	public inline function unmapBuffer(target:Int):Bool
	{
		return commands().unmapBuffer(target);
	}

	public inline function getBufferPointerv(target:Int, pname:Int):DataPointer
	{
		final bytes = commands().getBufferPointerv(target, pname);
		return bytes == null ? null : (bytes : DataPointer);
	}

	public inline function getBufferParameteriv(target:Int, pname:Int, params:DataPointer):Void
	{
		commands().getBufferParameteriv(target, pname, params?.bytes, params?.offset ?? 0);
	}

	public inline function getBufferParameteri64v(target:Int, pname:Int, params:DataPointer):Void
	{
		commands().getBufferParameteri64v(target, pname, params?.bytes, params?.offset ?? 0);
	}

	public inline function getProgramBinary(program:GLProgram, binaryFormat:Int):Bytes
	{
		return commands().getProgramBinary(objectName(PROGRAM, program), binaryFormat);
	}

	public inline function programBinary(program:GLProgram, binaryFormat:Int, binary:DataPointer, length:Int):Void
	{
		commands().programBinary(objectName(PROGRAM, program), binaryFormat, binary?.bytes, binary?.offset ?? 0, length);
	}

	public inline function programParameteri(program:GLProgram, pname:Int, value:Int):Void
	{
		commands().programParameteri(objectName(PROGRAM, program), pname, value);
	}

	public inline function shaderBinary(shaders:Array<GLShader>, binaryformat:Int, binary:DataPointer, length:Int):Void
	{
		commands().shaderBinary([for (shader in shaders) objectName(SHADER, shader)], binaryformat, binary?.bytes, binary?.offset ?? 0, length);
	}

	public inline function getUniformf(program:GLProgram, location:GLUniformLocation):Float
	{
		return commands().getUniformf(objectName(PROGRAM, program), location);
	}

	public inline function getUniformfv(program:GLProgram, location:GLUniformLocation, params:DataPointer):Void
	{
		commands().getUniformfv(objectName(PROGRAM, program), location, params?.bytes, params?.offset ?? 0);
	}

	public inline function getUniformi(program:GLProgram, location:GLUniformLocation):Int
	{
		return commands().getUniformi(objectName(PROGRAM, program), location);
	}

	public inline function getUniformiv(program:GLProgram, location:GLUniformLocation, params:DataPointer):Void
	{
		commands().getUniformiv(objectName(PROGRAM, program), location, params?.bytes, params?.offset ?? 0);
	}

	public inline function getUniformui(program:GLProgram, location:GLUniformLocation):Int
	{
		return commands().getUniformui(objectName(PROGRAM, program), location);
	}

	public inline function getUniformuiv(program:GLProgram, location:GLUniformLocation, params:DataPointer):Void
	{
		commands().getUniformuiv(objectName(PROGRAM, program), location, params?.bytes, params?.offset ?? 0);
	}

	public function getUniform(program:GLProgram, location:GLUniformLocation):Dynamic
	{
		final data = commands().getUniformValues(objectName(PROGRAM, program), location);
		if (data == null) return null;
		final values = data.values;
		final count = values.length >> 2;
		switch (data.kind)
		{
			case FLOAT:
				if (count == 1) return values.getFloat(0);
				return new Float32Array(values);
			case UNSIGNED:
				if (count == 1) return (values.getInt32(0) : UInt);
				return new UInt32Array(values);
			case BOOLEAN:
				if (count == 1) return values.getInt32(0) != 0;
				return [for (index in 0...count) values.getInt32(index * 4) != 0];
			case INTEGER:
				if (count == 1) return values.getInt32(0);
				return new Int32Array(values);
		}
	}

	public inline function getActiveUniformBlockName(program:GLProgram, uniformBlockIndex:Int):String
	{
		return commands().getActiveUniformBlockName(objectName(PROGRAM, program), uniformBlockIndex);
	}

	public inline function getActiveUniformBlocki(program:GLProgram, uniformBlockIndex:Int, pname:Int):Int
	{
		return commands().getActiveUniformBlocki(objectName(PROGRAM, program), uniformBlockIndex, pname);
	}

	public inline function getActiveUniformBlockiv(program:GLProgram, uniformBlockIndex:Int, pname:Int, params:DataPointer):Void
	{
		commands().getActiveUniformBlockiv(objectName(PROGRAM, program), uniformBlockIndex, pname, params?.bytes, params?.offset ?? 0);
	}

	public inline function getActiveUniformsiv(program:GLProgram, uniformIndices:Array<Int>, pname:Int, params:DataPointer):Void
	{
		commands().getActiveUniformsiv(objectName(PROGRAM, program), uniformIndices, pname, params?.bytes, params?.offset ?? 0);
	}

	public function getActiveUniforms(program:GLProgram, uniformIndices:Array<Int>, pname:Int):Dynamic
	{
		final values = commands().getActiveUniforms(objectName(PROGRAM, program), uniformIndices, pname);
		if (pname == GL.UNIFORM_IS_ROW_MAJOR) return [for (value in values) value != 0];
		return values;
	}

	public function getActiveUniformBlockParameter(program:GLProgram, uniformBlockIndex:Int, pname:Int):Dynamic
	{
		final backend = commands();
		final id = objectName(PROGRAM, program);
		if (pname == GL.UNIFORM_BLOCK_ACTIVE_UNIFORM_INDICES)
		{
			final values = new UInt32Array(backend.getActiveUniformBlocki(id, uniformBlockIndex, GL.UNIFORM_BLOCK_ACTIVE_UNIFORMS));
			final data:DataPointer = values;
			backend.getActiveUniformBlockiv(id, uniformBlockIndex, pname, data.bytes, data.offset);
			return values;
		}
		final value = backend.getActiveUniformBlocki(id, uniformBlockIndex, pname);
		return switch (pname)
		{
			case GL.UNIFORM_BLOCK_REFERENCED_BY_VERTEX_SHADER, GL.UNIFORM_BLOCK_REFERENCED_BY_FRAGMENT_SHADER: value != 0;
			default: value;
		};
	}

	public inline function getUniformBlockIndex(program:GLProgram, uniformBlockName:String):Int
	{
		return commands().getUniformBlockIndex(objectName(PROGRAM, program), uniformBlockName);
	}

	public inline function getUniformIndices(program:GLProgram, uniformNames:Array<String>):Array<Int>
	{
		return commands().getUniformIndices(objectName(PROGRAM, program), uniformNames);
	}

	public inline function uniformBlockBinding(program:GLProgram, uniformBlockIndex:Int, uniformBlockBinding:Int):Void
	{
		commands().uniformBlockBinding(objectName(PROGRAM, program), uniformBlockIndex, uniformBlockBinding);
	}

	public inline function getBoolean(pname:Int):Bool
	{
		return commands().getBoolean(pname);
	}

	public inline function getBooleanv(pname:Int, params:DataPointer):Void
	{
		commands().getBooleanv(pname, params?.bytes, params?.offset ?? 0);
	}

	public inline function getFloat(pname:Int):Float
	{
		return commands().getFloat(pname);
	}

	public inline function getFloatv(pname:Int, params:DataPointer):Void
	{
		commands().getFloatv(pname, params?.bytes, params?.offset ?? 0);
	}

	public inline function getInteger64(pname:Int):Int64
	{
		return commands().getInteger64(pname);
	}

	public inline function getInteger64i(pname:Int):Int64
	{
		return commands().getIndexedInteger64(pname, 0);
	}

	public inline function getIntegerv(pname:Int, params:DataPointer):Void
	{
		commands().getIntegerv(pname, params?.bytes, params?.offset ?? 0);
	}

	public inline function getInteger64v(pname:Int, params:DataPointer):Void
	{
		commands().getInteger64v(pname, params?.bytes, params?.offset ?? 0);
	}

	public inline function getIntegeri_v(pname:Int, index:Int, params:DataPointer):Void
	{
		commands().getIntegeri_v(pname, index, params?.bytes, params?.offset ?? 0);
	}

	public inline function getInteger64i_v(pname:Int, index:Int, params:DataPointer):Void
	{
		commands().getInteger64i_v(pname, index, params?.bytes, params?.offset ?? 0);
	}

	public function getIndexedParameter(target:Int, index:Int):Dynamic
	{
		final backend = commands();
		return switch (target)
		{
			case GL.UNIFORM_BUFFER_BINDING, GL.TRANSFORM_FEEDBACK_BUFFER_BINDING:
				GLObject.wrap(backend.rememberObject(BUFFER, backend.getIndexedInteger(target, index)));
			case GL.UNIFORM_BUFFER_START, GL.UNIFORM_BUFFER_SIZE, GL.TRANSFORM_FEEDBACK_BUFFER_START, GL.TRANSFORM_FEEDBACK_BUFFER_SIZE:
				backend.getIndexedInteger64(target, index);
			default:
				null;
		};
	}

	public inline function getString(name:Int):String
	{
		return commands().getString(name);
	}

	public inline function getStringi(name:Int, index:Int):String
	{
		return commands().getStringi(name, index);
	}

	public inline function getFragDataLocation(program:GLProgram, name:String):Int
	{
		return commands().getFragDataLocation(objectName(PROGRAM, program), name);
	}

	public inline function getInternalformati(target:Int, internalformat:Int, pname:Int):Int
	{
		return commands().getInternalformati(target, internalformat, pname);
	}

	public inline function getInternalformativ(target:Int, internalformat:Int, pname:Int, bufSize:Int, params:DataPointer):Void
	{
		commands().getInternalformativ(target, internalformat, pname, bufSize, params?.bytes, params?.offset ?? 0);
	}

	public function getInternalformatParameter(target:Int, internalformat:Int, pname:Int):Dynamic
	{
		if (pname != GL.SAMPLES) return getInternalformati(target, internalformat, pname);
		final backend = commands();
		final count = backend.getInternalformati(target, internalformat, 0x9380); // NUM_SAMPLE_COUNTS
		final samples = new Int32Array(count);
		final pointer:DataPointer = samples;
		backend.getInternalformativ(target, internalformat, pname, count, pointer.bytes, pointer.offset);
		return samples;
	}

	public inline function getTransformFeedbackVarying(program:GLProgram, index:Int):GLActiveInfo
	{
		return commands().getTransformFeedbackVarying(objectName(PROGRAM, program), index);
	}

	public inline function fenceSync(condition:Int, flags:Int):GLSync
	{
		return GLSync.wrap(commands().fenceSync(condition, flags));
	}

	public inline function deleteSync(sync:GLSync):Void
	{
		commands().deleteSync(sync.unwrap());
	}

	public inline function isSync(sync:GLSync):Bool
	{
		return commands().isSync(sync.unwrap());
	}

	public inline function clientWaitSync(sync:GLSync, flags:Int, timeout:Int64):Int
	{
		return commands().clientWaitSync(sync.unwrap(), flags, timeout);
	}

	public inline function waitSync(sync:GLSync, flags:Int, timeout:Int64):Void
	{
		commands().waitSync(sync.unwrap(), flags, timeout);
	}

	public inline function getSyncParameter(sync:GLSync, pname:Int):Dynamic
	{
		return commands().getSyncParameteri(sync.unwrap(), pname);
	}

	public inline function getSyncParameteri(sync:GLSync, pname:Int):Int
	{
		return commands().getSyncParameteri(sync.unwrap(), pname);
	}

	public inline function getSyncParameteriv(sync:GLSync, pname:Int, params:DataPointer):Void
	{
		commands().getSyncParameteriv(sync.unwrap(), pname, params?.bytes, params?.offset ?? 0);
	}

	public inline function getShaderSource(shader:GLShader):String
	{
		return commands().getShaderSource(objectName(SHADER, shader));
	}

	public inline function getShaderPrecisionFormat(shadertype:Int, precisiontype:Int):GLShaderPrecisionFormat
	{
		return commands().getShaderPrecisionFormat(shadertype, precisiontype);
	}

	public inline function getShaderiv(shader:GLShader, pname:Int, params:DataPointer):Void
	{
		commands().getShaderiv(objectName(SHADER, shader), pname, params?.bytes, params?.offset ?? 0);
	}

	public inline function getProgramiv(program:GLProgram, pname:Int, params:DataPointer):Void
	{
		commands().getProgramiv(objectName(PROGRAM, program), pname, params?.bytes, params?.offset ?? 0);
	}

	public inline function validateProgram(program:GLProgram):Void
	{
		commands().validateProgram(objectName(PROGRAM, program));
	}

	public inline function polygonOffset(factor:Float, units:Float):Void
	{
		commands().polygonOffset(factor, units);
	}

	public inline function sampleCoverage(value:Float, invert:Bool):Void
	{
		commands().sampleCoverage(value, invert);
	}

	public inline function releaseShaderCompiler():Void
	{
		commands().releaseShaderCompiler();
	}

	public function getShaderParameter(shader:GLShader, pname:Int):Dynamic
	{
		return getShaderi(shader, pname);
	}

	public function getShaderi(shader:GLShader, pname:Int):Int
	{
		return commands().getShaderParameter(objectName(SHADER, shader), pname);
	}

	public function getShaderInfoLog(shader:GLShader):String
	{
		return commands().getShaderInfoLog(objectName(SHADER, shader));
	}

	public function attachShader(program:GLProgram, shader:GLShader):Void
	{
		commands().attachShader(objectName(PROGRAM, program), objectName(SHADER, shader));
	}

	public function detachShader(program:GLProgram, shader:GLShader):Void
	{
		commands().detachShader(objectName(PROGRAM, program), objectName(SHADER, shader));
	}

	public function getAttachedShaders(program:GLProgram):Array<GLShader>
	{
		return [for (id in commands().getAttachedShaders(objectName(PROGRAM, program))) GLObject.wrap(this.rememberObject(SHADER, id))];
	}

	public function bindAttribLocation(program:GLProgram, index:Int, name:String):Void
	{
		commands().bindAttribLocation(objectName(PROGRAM, program), index, name);
	}

	public function linkProgram(program:GLProgram):Void
	{
		commands().linkProgram(objectName(PROGRAM, program));
	}

	public function useProgram(program:GLProgram):Void
	{
		commands().useProgram(objectName(PROGRAM, program));
	}

	public function getProgramParameter(program:GLProgram, pname:Int):Dynamic
	{
		return getProgrami(program, pname);
	}

	public function getProgrami(program:GLProgram, pname:Int):Int
	{
		return commands().getProgramParameter(objectName(PROGRAM, program), pname);
	}

	public function getProgramInfoLog(program:GLProgram):String
	{
		return commands().getProgramInfoLog(objectName(PROGRAM, program));
	}

	public function getAttribLocation(program:GLProgram, name:String):Int
	{
		return commands().getAttribLocation(objectName(PROGRAM, program), name);
	}

	public function getUniformLocation(program:GLProgram, name:String):GLUniformLocation
	{
		return commands().getUniformLocation(objectName(PROGRAM, program), name);
	}

	public function getActiveAttrib(program:GLProgram, index:Int):GLActiveInfo
	{
		return commands().getActiveAttrib(objectName(PROGRAM, program), index);
	}

	public function getActiveUniform(program:GLProgram, index:Int):GLActiveInfo
	{
		return commands().getActiveUniform(objectName(PROGRAM, program), index);
	}

	public function uniform1i(location:GLUniformLocation, x:Int):Void
	{
		commands().uniform1i(location, x);
	}

	public function uniform4f(location:GLUniformLocation, x:Float, y:Float, z:Float, w:Float):Void
	{
		commands().uniform4f(location, x, y, z, w);
	}

	public function uniform1f(location:GLUniformLocation, v0:Float):Void
	{
		commands().uniform1f(location, v0);
	}

	public function uniform2f(location:GLUniformLocation, v0:Float, v1:Float):Void
	{
		commands().uniform2f(location, v0, v1);
	}

	public function uniform3f(location:GLUniformLocation, v0:Float, v1:Float, v2:Float):Void
	{
		commands().uniform3f(location, v0, v1, v2);
	}

	public function uniform2i(location:GLUniformLocation, x:Int, y:Int):Void
	{
		commands().uniform2i(location, x, y);
	}

	public function uniform3i(location:GLUniformLocation, v0:Int, v1:Int, v2:Int):Void
	{
		commands().uniform3i(location, v0, v1, v2);
	}

	public function uniform4i(location:GLUniformLocation, v0:Int, v1:Int, v2:Int, v3:Int):Void
	{
		commands().uniform4i(location, v0, v1, v2, v3);
	}

	public function uniform1ui(location:GLUniformLocation, v0:Int):Void
	{
		commands().uniform1ui(location, v0);
	}

	public function uniform2ui(location:GLUniformLocation, x:Int, y:Int):Void
	{
		commands().uniform2ui(location, x, y);
	}

	public function uniform3ui(location:GLUniformLocation, v0:Int, v1:Int, v2:Int):Void
	{
		commands().uniform3ui(location, v0, v1, v2);
	}

	public function uniform4ui(location:GLUniformLocation, v0:Int, v1:Int, v2:Int, v3:Int):Void
	{
		commands().uniform4ui(location, v0, v1, v2, v3);
	}

	public inline function uniform1fv(location:GLUniformLocation, count:Int, v:DataPointer):Void
	{
		commands().uniform1fv(location, count, v?.bytes, v?.offset ?? 0);
	}

	public inline function uniform1iv(location:GLUniformLocation, count:Int, v:DataPointer):Void
	{
		commands().uniform1iv(location, count, v?.bytes, v?.offset ?? 0);
	}

	public inline function uniform1uiv(location:GLUniformLocation, count:Int, v:DataPointer):Void
	{
		commands().uniform1uiv(location, count, v?.bytes, v?.offset ?? 0);
	}

	public inline function uniform2fv(location:GLUniformLocation, count:Int, v:DataPointer):Void
	{
		commands().uniform2fv(location, count, v?.bytes, v?.offset ?? 0);
	}

	public inline function uniform2iv(location:GLUniformLocation, count:Int, v:DataPointer):Void
	{
		commands().uniform2iv(location, count, v?.bytes, v?.offset ?? 0);
	}

	public inline function uniform2uiv(location:GLUniformLocation, count:Int, v:DataPointer):Void
	{
		commands().uniform2uiv(location, count, v?.bytes, v?.offset ?? 0);
	}

	public inline function uniform3fv(location:GLUniformLocation, count:Int, v:DataPointer):Void
	{
		commands().uniform3fv(location, count, v?.bytes, v?.offset ?? 0);
	}

	public inline function uniform3iv(location:GLUniformLocation, count:Int, v:DataPointer):Void
	{
		commands().uniform3iv(location, count, v?.bytes, v?.offset ?? 0);
	}

	public inline function uniform3uiv(location:GLUniformLocation, count:Int, v:DataPointer):Void
	{
		commands().uniform3uiv(location, count, v?.bytes, v?.offset ?? 0);
	}

	public inline function uniform4fv(location:GLUniformLocation, count:Int, v:DataPointer):Void
	{
		commands().uniform4fvRange(location, count, v?.bytes, v?.offset ?? 0);
	}

	public inline function uniform4iv(location:GLUniformLocation, count:Int, v:DataPointer):Void
	{
		commands().uniform4iv(location, count, v?.bytes, v?.offset ?? 0);
	}

	public inline function uniform4uiv(location:GLUniformLocation, count:Int, v:DataPointer):Void
	{
		commands().uniform4uiv(location, count, v?.bytes, v?.offset ?? 0);
	}

	public inline function uniformMatrix2fv(location:GLUniformLocation, count:Int, transpose:Bool, v:DataPointer):Void
	{
		commands().uniformMatrix2fv(location, count, transpose, v?.bytes, v?.offset ?? 0);
	}

	public inline function uniformMatrix2x3fv(location:GLUniformLocation, count:Int, transpose:Bool, v:DataPointer):Void
	{
		commands().uniformMatrix2x3fv(location, count, transpose, v?.bytes, v?.offset ?? 0);
	}

	public inline function uniformMatrix2x4fv(location:GLUniformLocation, count:Int, transpose:Bool, v:DataPointer):Void
	{
		commands().uniformMatrix2x4fv(location, count, transpose, v?.bytes, v?.offset ?? 0);
	}

	public inline function uniformMatrix3fv(location:GLUniformLocation, count:Int, transpose:Bool, v:DataPointer):Void
	{
		commands().uniformMatrix3fv(location, count, transpose, v?.bytes, v?.offset ?? 0);
	}

	public inline function uniformMatrix3x2fv(location:GLUniformLocation, count:Int, transpose:Bool, v:DataPointer):Void
	{
		commands().uniformMatrix3x2fv(location, count, transpose, v?.bytes, v?.offset ?? 0);
	}

	public inline function uniformMatrix3x4fv(location:GLUniformLocation, count:Int, transpose:Bool, v:DataPointer):Void
	{
		commands().uniformMatrix3x4fv(location, count, transpose, v?.bytes, v?.offset ?? 0);
	}

	public inline function uniformMatrix4fv(location:GLUniformLocation, count:Int, transpose:Bool, v:DataPointer):Void
	{
		commands().uniformMatrix4fvRange(location, count, transpose, v?.bytes, v?.offset ?? 0);
	}

	public inline function uniformMatrix4x2fv(location:GLUniformLocation, count:Int, transpose:Bool, v:DataPointer):Void
	{
		commands().uniformMatrix4x2fv(location, count, transpose, v?.bytes, v?.offset ?? 0);
	}

	public inline function uniformMatrix4x3fv(location:GLUniformLocation, count:Int, transpose:Bool, v:DataPointer):Void
	{
		commands().uniformMatrix4x3fv(location, count, transpose, v?.bytes, v?.offset ?? 0);
	}

	public function getContextAttributes():GLContextAttributes
	{
		return this.isClosed() ? null : this.getContextAttributes();
	}

	public inline function isContextLost():Bool
	{
		return this.isClosed();
	}

	public function getSupportedExtensions():Array<String>
	{
		return commands().getSupportedExtensions();
	}

	public function createBuffer():GLBuffer
	{
		return GLObject.wrap(this.createObject(BUFFER));
	}

	public function createFramebuffer():GLFramebuffer
	{
		return GLObject.wrap(this.createObject(FRAMEBUFFER));
	}

	public function createProgram():GLProgram
	{
		return GLObject.wrap(this.createObject(PROGRAM));
	}

	public function createRenderbuffer():GLRenderbuffer
	{
		return GLObject.wrap(this.createObject(RENDERBUFFER));
	}

	public function createShader(type:Int):GLShader
	{
		return GLObject.wrap(this.createObject(SHADER, type));
	}

	public function createTexture():GLTexture
	{
		return GLObject.wrap(this.createObject(TEXTURE));
	}

	public function createVertexArray():GLVertexArrayObject
	{
		return GLObject.wrap(this.createObject(VERTEX_ARRAY_OBJECT));
	}

	public function deleteBuffer(buffer:GLBuffer):Void
	{
		this.deleteObject(BUFFER, GLObject.unwrap(buffer));
	}

	public function deleteFramebuffer(framebuffer:GLFramebuffer):Void
	{
		this.deleteObject(FRAMEBUFFER, GLObject.unwrap(framebuffer));
	}

	public function deleteProgram(program:GLProgram):Void
	{
		this.deleteObject(PROGRAM, GLObject.unwrap(program));
	}

	public function deleteRenderbuffer(renderbuffer:GLRenderbuffer):Void
	{
		this.deleteObject(RENDERBUFFER, GLObject.unwrap(renderbuffer));
	}

	public function deleteShader(shader:GLShader):Void
	{
		this.deleteObject(SHADER, GLObject.unwrap(shader));
	}

	public function deleteTexture(texture:GLTexture):Void
	{
		this.deleteObject(TEXTURE, GLObject.unwrap(texture));
	}

	public function deleteVertexArray(vertexArray:GLVertexArrayObject):Void
	{
		this.deleteObject(VERTEX_ARRAY_OBJECT, GLObject.unwrap(vertexArray));
	}

	public function isBuffer(buffer:GLBuffer):Bool
	{
		return this.isObject(BUFFER, GLObject.unwrap(buffer));
	}

	public function isFramebuffer(framebuffer:GLFramebuffer):Bool
	{
		return this.isObject(FRAMEBUFFER, GLObject.unwrap(framebuffer));
	}

	public function isProgram(program:GLProgram):Bool
	{
		return this.isObject(PROGRAM, GLObject.unwrap(program));
	}

	public function isRenderbuffer(renderbuffer:GLRenderbuffer):Bool
	{
		return this.isObject(RENDERBUFFER, GLObject.unwrap(renderbuffer));
	}

	public function isShader(shader:GLShader):Bool
	{
		return this.isObject(SHADER, GLObject.unwrap(shader));
	}

	public function isTexture(texture:GLTexture):Bool
	{
		return this.isObject(TEXTURE, GLObject.unwrap(texture));
	}

	public function isVertexArray(vertexArray:GLVertexArrayObject):Bool
	{
		return this.isObject(VERTEX_ARRAY_OBJECT, GLObject.unwrap(vertexArray));
	}

	public inline function createQuery():GLQuery
	{
		return GLObject.wrap(commands().createObject(QUERY));
	}

	public inline function deleteQuery(query:GLQuery):Void
	{
		commands().deleteObject(QUERY, GLObject.unwrap(query));
	}

	public inline function isQuery(query:GLQuery):Bool
	{
		return commands().isObject(QUERY, GLObject.unwrap(query));
	}

	public inline function beginQuery(target:Int, query:GLQuery):Void
	{
		commands().beginQuery(target, GLObject.unwrap(query));
	}

	public inline function endQuery(target:Int):Void
	{
		commands().endQuery(target);
	}

	public inline function getQuery(target:Int, pname:Int):GLQuery
	{
		final gl = commands();
		return GLObject.wrap(gl.rememberObject(QUERY, gl.getQueryi(target, pname)));
	}

	public inline function getQueryParameter(query:GLQuery, pname:Int):Dynamic
	{
		// Lime 8.3.2 returns native query results through the typed methods.
		return null;
	}

	public inline function getQueryi(target:Int, pname:Int):Int
	{
		return commands().getQueryi(target, pname);
	}

	public inline function getQueryiv(target:Int, pname:Int, params:DataPointer):Void
	{
		commands().getQueryiv(target, pname, params?.bytes, params?.offset ?? 0);
	}

	public inline function getQueryObjectui(query:GLQuery, pname:Int):Int
	{
		return commands().getQueryObjectui(GLObject.unwrap(query), pname);
	}

	public inline function getQueryObjectuiv(query:GLQuery, pname:Int, params:DataPointer):Void
	{
		commands().getQueryObjectuiv(GLObject.unwrap(query), pname, params?.bytes, params?.offset ?? 0);
	}

	public inline function createSampler():GLSampler
	{
		return GLObject.wrap(commands().createObject(SAMPLER));
	}

	public inline function deleteSampler(sampler:GLSampler):Void
	{
		commands().deleteObject(SAMPLER, GLObject.unwrap(sampler));
	}

	public inline function isSampler(sampler:GLSampler):Bool
	{
		return commands().isObject(SAMPLER, GLObject.unwrap(sampler));
	}

	public inline function bindSampler(unit:Int, sampler:GLSampler):Void
	{
		final gl = commands();
		gl.bindSampler(unit, gl.objectName(SAMPLER, GLObject.unwrap(sampler)));
	}

	public inline function samplerParameterf(sampler:GLSampler, pname:Int, param:Float):Void
	{
		final gl = commands();
		gl.samplerParameterf(gl.objectName(SAMPLER, GLObject.unwrap(sampler)), pname, param);
	}

	public inline function samplerParameteri(sampler:GLSampler, pname:Int, param:Int):Void
	{
		final gl = commands();
		gl.samplerParameteri(gl.objectName(SAMPLER, GLObject.unwrap(sampler)), pname, param);
	}

	public inline function getSamplerParameter(sampler:GLSampler, pname:Int):Dynamic
	{
		// Lime 8.3.2 reserves native sampler queries for the typed methods.
		return null;
	}

	public inline function getSamplerParameterf(sampler:GLSampler, pname:Int):Float
	{
		final gl = commands();
		return gl.getSamplerParameterf(gl.objectName(SAMPLER, GLObject.unwrap(sampler)), pname);
	}

	public inline function getSamplerParameteri(sampler:GLSampler, pname:Int):Int
	{
		final gl = commands();
		return gl.getSamplerParameteri(gl.objectName(SAMPLER, GLObject.unwrap(sampler)), pname);
	}

	public inline function getSamplerParameterfv(sampler:GLSampler, pname:Int, params:DataPointer):Void
	{
		final gl = commands();
		gl.getSamplerParameterVector(gl.objectName(SAMPLER, GLObject.unwrap(sampler)), pname, params?.bytes, params?.offset ?? 0, true);
	}

	public inline function getSamplerParameteriv(sampler:GLSampler, pname:Int, params:DataPointer):Void
	{
		final gl = commands();
		gl.getSamplerParameterVector(gl.objectName(SAMPLER, GLObject.unwrap(sampler)), pname, params?.bytes, params?.offset ?? 0, false);
	}

	public function getExtension(name:String):Dynamic
	{
		final gl = commands();
		return gl.getExtensionObject(name, () -> NativeGLExtensions.create(name, this) ?? gl.getExtension(name));
	}

	@:from private static function fromRenderContext(context:RenderContext):OpenGLRenderContext
	{
		return context.gl;
	}

	@:from private static function fromGL(gl:Class<lime.graphics.opengl.GL>):OpenGLRenderContext
	{
		return lime.graphics.opengl.GL.context;
	}
}
#else
@:forward()
@:transitive
abstract OpenGLRenderContext(Dynamic) from Dynamic to Dynamic
{
	@:from private static function fromRenderContext(context:RenderContext):OpenGLRenderContext return null;
}
#end
