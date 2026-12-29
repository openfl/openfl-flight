package lime._internal.flight;

#if (openfl_flight_native_host && (hl || cpp))
import lime._internal.flight.NativeGLSync.NativeGLSyncAddress;
import haxe.Int64;
import haxe.io.Bytes;
import lime._internal.flight.NativeGLObject.NativeGLObjectType;

private enum abstract StateKind(Int) to Int
{
	var BOOLEAN = 0;
	var FLOAT = 1;
	var INTEGER = 2;
	var INTEGER64 = 3;
	var INDEXED_INTEGER = 4;
	var INDEXED_INTEGER64 = 5;

	public inline function indexed():Bool return this == INDEXED_INTEGER || this == INDEXED_INTEGER64;
}

@:noCompletion
enum abstract NativeGLUniformKind(Int) to Int
{
	var FLOAT = 0;
	var INTEGER = 1;
	var UNSIGNED = 2;
	var BOOLEAN = 3;
}

/** Raw GL commands on Flight's current SDL context. Resource names belong to that context. **/
@:noCompletion
@:keep
@:build(lime._internal.flight.NativeBindingBuild.link("native/stage3d", "openfl_stage3d"))
class NativeGLCommands
{
	public final ACTIVE_ATTRIBUTES:Int = 0x8B89;
	public final ACTIVE_TEXTURE:Int = 0x84E0;
	public final ACTIVE_UNIFORMS:Int = 0x8B86;
	public final ALWAYS:Int = 0x0207;
	public final ARRAY_BUFFER:Int = 0x8892;
	public final ARRAY_BUFFER_BINDING:Int = 0x8894;
	public final BACK:Int = 0x0405;
	public final BLEND:Int = 0x0BE2;
	public final CCW:Int = 0x0901;
	public final CLAMP_TO_EDGE:Int = 0x812F;
	public final COLOR_ATTACHMENT0:Int = 0x8CE0;
	public final COLOR_BUFFER_BIT:Int = 0x00004000;
	public final COMPILE_STATUS:Int = 0x8B81;
	public final CULL_FACE:Int = 0x0B44;
	public final DECR:Int = 0x1E03;
	public final DECR_WRAP:Int = 0x8508;
	public final DEPTH_BUFFER_BIT:Int = 0x00000100;
	public final DEPTH_STENCIL:Int = 0x84F9;
	public final DEPTH_STENCIL_ATTACHMENT:Int = 0x821A;
	public final DEPTH_TEST:Int = 0x0B71;
	public final DST_ALPHA:Int = 0x0304;
	public final DST_COLOR:Int = 0x0306;
	public final DYNAMIC_DRAW:Int = 0x88E8;
	public final ELEMENT_ARRAY_BUFFER:Int = 0x8893;
	public final ELEMENT_ARRAY_BUFFER_BINDING:Int = 0x8895;
	public final EQUAL:Int = 0x0202;
	public final FLOAT:Int = 0x1406;
	public final FLOAT_MAT4:Int = 0x8B5C;
	public final FRAGMENT_SHADER:Int = 0x8B30;
	public final FRAMEBUFFER:Int = 0x8D40;
	public final FRAMEBUFFER_BINDING:Int = 0x8CA6;
	public final FRAMEBUFFER_COMPLETE:Int = 0x8CD5;
	public final FRONT:Int = 0x0404;
	public final FRONT_AND_BACK:Int = 0x0408;
	public final FUNC_ADD:Int = 0x8006;
	public final GEQUAL:Int = 0x0206;
	public final GREATER:Int = 0x0204;
	public final INCR:Int = 0x1E02;
	public final INCR_WRAP:Int = 0x8507;
	public final INVERT:Int = 0x150A;
	public final KEEP:Int = 0x1E00;
	public final LEQUAL:Int = 0x0203;
	public final LESS:Int = 0x0201;
	public final LINEAR:Int = 0x2601;
	public final LINEAR_MIPMAP_LINEAR:Int = 0x2703;
	public final LINEAR_MIPMAP_NEAREST:Int = 0x2701;
	public final LINK_STATUS:Int = 0x8B82;
	public final MAX_TEXTURE_SIZE:Int = 0x0D33;
	public final MAX_VERTEX_ATTRIBS:Int = 0x8869;
	public final MAX_VIEWPORT_DIMS:Int = 0x0D3A;
	public final NEAREST:Int = 0x2600;
	public final NEAREST_MIPMAP_LINEAR:Int = 0x2702;
	public final NEAREST_MIPMAP_NEAREST:Int = 0x2700;
	public final NEVER:Int = 0x0200;
	public final NONE:Int = 0;
	public final NOTEQUAL:Int = 0x0205;
	public final NO_ERROR:Int = 0;
	public final ONE:Int = 1;
	public final ONE_MINUS_DST_ALPHA:Int = 0x0305;
	public final ONE_MINUS_DST_COLOR:Int = 0x0307;
	public final ONE_MINUS_SRC_ALPHA:Int = 0x0303;
	public final ONE_MINUS_SRC_COLOR:Int = 0x0301;
	public final RENDERBUFFER:Int = 0x8D41;
	public final RENDERBUFFER_BINDING:Int = 0x8CA7;
	public final RENDERER:Int = 0x1F01;
	public final REPEAT:Int = 0x2901;
	public final REPLACE:Int = 0x1E01;
	public final RGBA:Int = 0x1908;
	public final SAMPLER_2D:Int = 0x8B5E;
	public final SAMPLER_CUBE:Int = 0x8B60;
	public final SAMPLES:Int = 0x80A9;
	public final SCISSOR_TEST:Int = 0x0C11;
	public final SHADING_LANGUAGE_VERSION:Int = 0x8B8C;
	public final SRC_ALPHA:Int = 0x0302;
	public final SRC_COLOR:Int = 0x0300;
	public final STATIC_DRAW:Int = 0x88E4;
	public final STENCIL_BUFFER_BIT:Int = 0x00000400;
	public final STENCIL_TEST:Int = 0x0B90;
	public final TEXTURE0:Int = 0x84C0;
	public final TEXTURE_2D:Int = 0x0DE1;
	public final TEXTURE_BINDING_2D:Int = 0x8069;
	public final TEXTURE_BINDING_CUBE_MAP:Int = 0x8514;
	public final TEXTURE_CUBE_MAP:Int = 0x8513;
	public final TEXTURE_CUBE_MAP_POSITIVE_X:Int = 0x8515;
	public final TEXTURE_MAG_FILTER:Int = 0x2800;
	public final TEXTURE_MIN_FILTER:Int = 0x2801;
	public final TEXTURE_WRAP_S:Int = 0x2802;
	public final TEXTURE_WRAP_T:Int = 0x2803;
	public final TRIANGLES:Int = 0x0004;
	public final UNSIGNED_BYTE:Int = 0x1401;
	public final UNSIGNED_SHORT:Int = 0x1403;
	public final VENDOR:Int = 0x1F00;
	public final VERSION:Int = 0x1F02;
	public final VERTEX_SHADER:Int = 0x8B31;
	public final VIEWPORT:Int = 0x0BA2;
	public final ZERO:Int = 0;

	private final selectContext:Void->Bool;
	private var extensionObjects:Map<String, Dynamic>;
	private var objects:Map<Int, Map<Int, NativeGLObject>>;
	private var deferredObjects:Array<NativeGLObject>;
	private var hasDeferredPrograms = false;
	private var queryBufferSupported:Null<Bool>;
	private var closed = false;
	private var bufferMappings:Map<Int, Bytes>;
	private final contextAttributes:NativeGLContextAttributes;

	public function new(selectContext:Void->Bool)
	{
		this.selectContext = selectContext;
		makeCurrent();
		if (!NativeGLAbi.load()) throw new haxe.Exception("Could not load the Flight OpenGL commands.");
		final capabilities = NativeGLAbi.getContextCapabilities();
		contextAttributes = {
			alpha: (capabilities & 1) != 0,
			depth: (capabilities & 2) != 0,
			stencil: (capabilities & 4) != 0,
			antialias: (capabilities & 8) != 0,
			premultipliedAlpha: false,
			preserveDrawingBuffer: false
		};
	}

	public inline function getContextAttributes():NativeGLContextAttributes return Reflect.copy(contextAttributes);

	public function makeCurrent():Void
	{
		if (closed || !selectContext())
			throw new haxe.Exception("Could not activate the Flight SDL OpenGL context.");
	}

	public inline function isClosed():Bool return closed;

	public function close():Void
	{
		if (bufferMappings != null)
		{
			for (bytes in bufferMappings) detachBufferMapping(bytes);
			bufferMappings = null;
		}
		closed = true;
		objects = null;
		deferredObjects = null;
		hasDeferredPrograms = false;
		extensionObjects = null;
	}

	public function createObject(type:NativeGLObjectType, parameter:Int = 0):NativeGLObject
	{
		makeCurrent();
		final id = switch (type)
		{
			case NativeGLObjectType.BUFFER: createBuffer();
			case NativeGLObjectType.FRAMEBUFFER: createFramebuffer();
			case NativeGLObjectType.PROGRAM: createProgram();
			case NativeGLObjectType.QUERY: NativeGLAbi.createQuery();
			case NativeGLObjectType.RENDERBUFFER: createRenderbuffer();
			case NativeGLObjectType.SAMPLER: NativeGLAbi.createSampler();
			case NativeGLObjectType.SHADER: createShader(parameter);
			case NativeGLObjectType.TEXTURE: createTexture();
			case NativeGLObjectType.TRANSFORM_FEEDBACK: NativeGLAbi.createTransformFeedback();
			case NativeGLObjectType.VERTEX_ARRAY_OBJECT: createVertexArray();
		};
		return rememberObject(type, id, true);
	}

	public function rememberObject(type:NativeGLObjectType, id:Null<Int>, fresh:Bool = false):NativeGLObject
	{
		if (id == null || id == 0 || closed) return null;
		if (objects == null) objects = [];
		var names = objects.get(type);
		if (names == null)
		{
			names = [];
			objects.set(type, names);
		}
		final existing = names.get(id);
		if (!fresh && existing != null) return existing;
		final object = new NativeGLObject(this, type, id);
		names.set(id, object);
		return object;
	}

	public function objectName(type:NativeGLObjectType, object:NativeGLObject):Int
	{
		if (object == null) return 0;
		checkOwner(type, object);
		if (!isCurrentObject(object)) throw new haxe.Exception("The OpenGL object has been deleted.");
		return object.id;
	}

	public function deleteObject(type:NativeGLObjectType, object:NativeGLObject):Void
	{
		if (object == null) return;
		checkOwner(type, object);
		if (!isCurrentObject(object) || object.deletionRequested) return;
		makeCurrent();
		switch (type)
		{
			case NativeGLObjectType.BUFFER: deleteBuffer(object.id);
			case NativeGLObjectType.FRAMEBUFFER: deleteFramebuffer(object.id);
			case NativeGLObjectType.PROGRAM: deleteProgram(object.id);
			case NativeGLObjectType.QUERY:
				NativeGLAbi.deleteQuery(object.id);
				forgetObject(type, object.id);
			case NativeGLObjectType.RENDERBUFFER: deleteRenderbuffer(object.id);
			case NativeGLObjectType.SAMPLER:
				NativeGLAbi.deleteSampler(object.id);
				forgetObject(type, object.id);
			case NativeGLObjectType.SHADER: deleteShader(object.id);
			case NativeGLObjectType.TEXTURE: deleteTexture(object.id);
			case NativeGLObjectType.TRANSFORM_FEEDBACK:
				NativeGLAbi.deleteTransformFeedback(object.id);
				forgetObject(type, object.id);
			case NativeGLObjectType.VERTEX_ARRAY_OBJECT: deleteVertexArray(object.id);
		}
	}

	public function isObject(type:NativeGLObjectType, object:NativeGLObject):Bool
	{
		if (object == null || object.owner != this || object.type != type || !isCurrentObject(object)) return false;
		makeCurrent();
		return isObjectName(type, object.id);
	}

	/**
		Whether the object is one in this context: its own, or another context's of a kind GL shares between contexts
		made to share (buffers, textures, renderbuffers, programs, shaders and samplers), found by its name here.
		Framebuffers, vertex arrays, queries and transform feedbacks stay in the context that made them.
	**/
	public function isObjectHere(type:NativeGLObjectType, object:NativeGLObject):Bool
	{
		if (object == null || object.type != type || closed) return false;
		if (object.owner == this) return isObject(type, object);
		if (object.owner.isClosed() || !object.owner.isCurrentObject(object)) return false;
		final shared = switch (type)
		{
			case NativeGLObjectType.BUFFER, NativeGLObjectType.TEXTURE, NativeGLObjectType.RENDERBUFFER, NativeGLObjectType.PROGRAM,
				NativeGLObjectType.SHADER, NativeGLObjectType.SAMPLER: true;
			default: false;
		};
		if (!shared) return false;
		makeCurrent();
		return isObjectName(type, object.id);
	}

	private function checkOwner(type:NativeGLObjectType, object:NativeGLObject):Void
	{
		if (object.owner != this) throw new haxe.Exception("The OpenGL object belongs to a different context.");
		if (object.type != type) throw new haxe.Exception("The OpenGL object has the wrong resource type.");
	}

	private inline function isCurrentObject(object:NativeGLObject):Bool
	{
		return objects?.get(object.type)?.get(object.id) == object;
	}

	private function isObjectName(type:NativeGLObjectType, id:Int):Bool
	{
		return switch (type)
		{
			case NativeGLObjectType.BUFFER: NativeGLAbi.isBuffer(id);
			case NativeGLObjectType.FRAMEBUFFER: NativeGLAbi.isFramebuffer(id);
			case NativeGLObjectType.PROGRAM: NativeGLAbi.isProgram(id);
			case NativeGLObjectType.QUERY: NativeGLAbi.isQuery(id);
			case NativeGLObjectType.RENDERBUFFER: NativeGLAbi.isRenderbuffer(id);
			case NativeGLObjectType.SAMPLER: NativeGLAbi.isSampler(id);
			case NativeGLObjectType.SHADER: NativeGLAbi.isShader(id);
			case NativeGLObjectType.TEXTURE: NativeGLAbi.isTexture(id);
			case NativeGLObjectType.TRANSFORM_FEEDBACK: NativeGLAbi.isTransformFeedback(id);
			case NativeGLObjectType.VERTEX_ARRAY_OBJECT: NativeGLAbi.isVertexArray(id);
		};
	}

	private inline function forgetObject(type:NativeGLObjectType, id:Int):Void
	{
		objects?.get(type)?.remove(id);
	}

	private function requestObjectDeletion(type:NativeGLObjectType, id:Int):Void
	{
		final object = objects?.get(type)?.get(id);
		if (object != null && !object.deletionRequested)
		{
			object.deletionRequested = true;
			if (deferredObjects == null) deferredObjects = [];
			deferredObjects.push(object);
		}
		collectDeletedObjects();
	}

	private function collectDeletedObjects():Void
	{
		if (deferredObjects == null || deferredObjects.length == 0) return;
		var keep = 0;
		hasDeferredPrograms = false;
		for (object in deferredObjects)
		{
			if (!isCurrentObject(object)) continue;
			if (isObjectName(object.type, object.id))
			{
				deferredObjects[keep++] = object;
				if (object.type == NativeGLObjectType.PROGRAM) hasDeferredPrograms = true;
			}
			else
			{
				forgetObject(object.type, object.id);
				object.refs = null;
			}
		}
		deferredObjects.resize(keep);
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

	public function getShaderSource(shader:Int):String
	{
		final capacity = NativeGLAbi.get_shader_parameter(shader, 0x8B88); // SHADER_SOURCE_LENGTH
		if (capacity <= 0) return "";
		final buffer = Bytes.alloc(capacity);
		final length = NativeGLAbi.get_shader_source_log(shader, pointer(buffer), capacity);
		return buffer.getString(0, length);
	}

	public function getShaderPrecisionFormat(shadertype:Int, precisiontype:Int):{rangeMin:Int, rangeMax:Int, precision:Int}
	{
		final result = Bytes.alloc(12);
		if (!NativeGLAbi.getShaderPrecisionFormat(shadertype, precisiontype, pointer(result))) return null;
		return {rangeMin: result.getInt32(0), rangeMax: result.getInt32(4), precision: result.getInt32(8)};
	}

	public function getShaderiv(shader:Int, pname:Int, bytes:Bytes, offset:Int):Void
	{
		if (bytes == null || offset < 0 || offset > bytes.length - 4) throw haxe.io.Error.OutsideBounds;
		NativeGLAbi.getShaderiv(shader, pname, pointer(bytes, offset));
	}

	public function getProgramiv(program:Int, pname:Int, bytes:Bytes, offset:Int):Void
	{
		if (bytes == null || offset < 0 || offset > bytes.length - 4) throw haxe.io.Error.OutsideBounds;
		NativeGLAbi.getProgramiv(program, pname, pointer(bytes, offset));
	}

	public inline function validateProgram(program:Int):Void
	{
		NativeGLAbi.validateProgram(program);
	}

	public inline function polygonOffset(factor:Float, units:Float):Void
	{
		NativeGLAbi.polygonOffset(factor, units);
	}

	public inline function sampleCoverage(value:Float, invert:Bool):Void
	{
		NativeGLAbi.sampleCoverage(value, invert);
	}

	public inline function releaseShaderCompiler():Void
	{
		NativeGLAbi.releaseShaderCompiler();
	}

	public inline function beginTransformFeedback(primitiveMode:Int):Void
	{
		NativeGLAbi.beginTransformFeedback(primitiveMode);
	}

	public inline function endTransformFeedback():Void
	{
		NativeGLAbi.endTransformFeedback();
	}

	public function bindTransformFeedback(target:Int, name:Int):Void
	{
		if (!NativeGLAbi.bindTransformFeedback(target, name)) throw new haxe.Exception("OpenGL transform feedback objects are unavailable.");
	}

	public function pauseTransformFeedback():Void
	{
		if (!NativeGLAbi.pauseTransformFeedback()) throw new haxe.Exception("OpenGL transform feedback pause is unavailable.");
	}

	public function resumeTransformFeedback():Void
	{
		if (!NativeGLAbi.resumeTransformFeedback()) throw new haxe.Exception("OpenGL transform feedback resume is unavailable.");
	}

	public inline function bindBufferBase(target:Int, index:Int, buffer:Int):Void
	{
		NativeGLAbi.bindBufferBase(target, index, buffer);
	}

	public inline function bindBufferRange(target:Int, index:Int, buffer:Int, offset:Int, size:Int):Void
	{
		NativeGLAbi.bindBufferRange(target, index, buffer, offset, size);
	}

	public inline function copyBufferSubData(readTarget:Int, writeTarget:Int, readOffset:Int, writeOffset:Int, size:Int):Void
	{
		NativeGLAbi.copyBufferSubData(readTarget, writeTarget, readOffset, writeOffset, size);
	}

	public function transformFeedbackVaryings(program:Int, varyings:Array<String>, bufferMode:Int):Void
	{
		final data = packGLNames(varyings);
		if (!NativeGLAbi.transformFeedbackVaryings(program, varyings.length, data.length == 0 ? null : pointer(data), data.length, bufferMode))
			throw new haxe.Exception("Could not pass transform feedback varying names to the driver.");
	}

	public inline function getString(name:Int):String
	{
		return contextString(name, null);
	}

	public inline function getStringi(name:Int, index:Int):String
	{
		return contextString(name, index);
	}

	private function contextString(name:Int, index:Null<Int>):String
	{
		final length = index == null ? NativeGLAbi.getString(name, null, 0) : NativeGLAbi.getStringi(name, index, null, 0);
		if (length <= 0) return length == 0 ? "" : null;
		final bytes = Bytes.alloc(length);
		final written = index == null ? NativeGLAbi.getString(name, pointer(bytes), length) : NativeGLAbi.getStringi(name, index, pointer(bytes), length);
		return bytes.getString(0, written);
	}

	public inline function getFragDataLocation(program:Int, name:String):Int
	{
		return NativeGLAbi.getFragDataLocation(program, pointer(Bytes.ofString(name + "\x00")));
	}

	public function getInternalformati(target:Int, internalformat:Int, pname:Int):Int
	{
		final value = Bytes.alloc(4);
		getInternalformativ(target, internalformat, pname, 1, value, 0);
		return value.getInt32(0);
	}

	public function getInternalformativ(target:Int, internalformat:Int, pname:Int, count:Int, data:Bytes, offset:Int):Void
	{
		final length = data?.length ?? 0;
		if (count < 0 || offset < 0 || offset > length || count > ((length - offset) >> 2))
			throw haxe.io.Error.OutsideBounds;
		if (!NativeGLAbi.getInternalformativ(target, internalformat, pname, count, count == 0 ? null : pointer(data, offset)))
			throw new haxe.Exception("OpenGL internal format queries are unavailable.");
	}

	private static function packGLNames(values:Array<String>):Bytes
	{
		final names = new haxe.io.BytesBuffer();
		for (name in values)
		{
			if (name == null || name.indexOf("\x00") >= 0) throw new haxe.Exception("Invalid OpenGL name.");
			names.addString(name);
			names.addByte(0);
		}
		return names.getBytes();
	}

	public function getUniformIndices(program:Int, names:Array<String>):Array<Int>
	{
		if (names.length == 0) return [];
		if (names.length > 0x1fffffff) throw haxe.io.Error.OutsideBounds;
		final data = packGLNames(names);
		final values = Bytes.alloc(names.length * 4);
		values.fill(0, values.length, 0xff);
		if (!NativeGLAbi.getUniformIndices(program, names.length, pointer(data), data.length, pointer(values)))
			throw new haxe.Exception("Could not query OpenGL uniform indices.");
		return [for (index in 0...names.length) values.getInt32(index * 4)];
	}

	public function getActiveUniforms(program:Int, indices:Array<Int>, pname:Int):Array<Int>
	{
		if (indices.length > 0x1fffffff) throw haxe.io.Error.OutsideBounds;
		final values = Bytes.alloc(indices.length * 4);
		getActiveUniformsiv(program, indices, pname, values, 0);
		return [for (index in 0...indices.length) values.getInt32(index * 4)];
	}

	public function getActiveUniformsiv(program:Int, indices:Array<Int>, pname:Int, out:Bytes, offset:Int):Void
	{
		if (indices.length == 0) return;
		if (out == null || offset < 0 || offset > out.length || indices.length > ((out.length - offset) >> 2))
			throw haxe.io.Error.OutsideBounds;
		final ids = Bytes.alloc(indices.length * 4);
		for (index in 0...indices.length)
			ids.setInt32(index * 4, indices[index]);
		if (!NativeGLAbi.getActiveUniformsiv(program, indices.length, pointer(ids), pname, pointer(out, offset)))
			throw new haxe.Exception("Could not query OpenGL uniform parameters.");
	}

	public function getUniformf(program:Int, location:Int):Float
	{
		final value = Bytes.alloc(4);
		NativeGLAbi.readUniform(program, location, NativeGLUniformKind.FLOAT, 1, pointer(value));
		return value.getFloat(0);
	}

	public inline function getUniformfv(program:Int, location:Int, bytes:Bytes, offset:Int):Void
	{
		readUniform(program, location, NativeGLUniformKind.FLOAT, bytes, offset);
	}

	public function getUniformi(program:Int, location:Int):Int
	{
		final value = Bytes.alloc(4);
		NativeGLAbi.readUniform(program, location, NativeGLUniformKind.INTEGER, 1, pointer(value));
		return value.getInt32(0);
	}

	public inline function getUniformiv(program:Int, location:Int, bytes:Bytes, offset:Int):Void
	{
		readUniform(program, location, NativeGLUniformKind.INTEGER, bytes, offset);
	}

	public function getUniformui(program:Int, location:Int):Int
	{
		final value = Bytes.alloc(4);
		NativeGLAbi.readUniform(program, location, NativeGLUniformKind.UNSIGNED, 1, pointer(value));
		return value.getInt32(0);
	}

	public inline function getUniformuiv(program:Int, location:Int, bytes:Bytes, offset:Int):Void
	{
		readUniform(program, location, NativeGLUniformKind.UNSIGNED, bytes, offset);
	}

	public function getUniformValues(program:Int, location:Int):{kind:NativeGLUniformKind, values:Bytes}
	{
		final type = NativeGLAbi.getUniformType(program, location);
		if (type == 0) return null;
		final kind = uniformKind(type);
		final count = uniformCount(type);
		final values = Bytes.alloc(count * 4);
		NativeGLAbi.readUniform(program, location, kind, count, pointer(values));
		return {kind: kind, values: values};
	}

	private function readUniform(program:Int, location:Int, kind:NativeGLUniformKind, bytes:Bytes, offset:Int):Void
	{
		final count = uniformCount(NativeGLAbi.getUniformType(program, location));
		if (bytes == null || offset < 0 || offset > bytes.length - count * 4) throw haxe.io.Error.OutsideBounds;
		NativeGLAbi.readUniform(program, location, kind, count, pointer(bytes, offset));
	}

	private static function uniformCount(type:Int):Int
	{
		return switch (type)
		{
			case 0x8B50, 0x8B53, 0x8B57, 0x8DC6, 0x8FFC: 2; // Two-component vectors
			case 0x8B51, 0x8B54, 0x8B58, 0x8DC7, 0x8FFD: 3; // Three-component vectors
			case 0x8B52, 0x8B55, 0x8B59, 0x8DC8, 0x8FFE, 0x8B5A, 0x8F46: 4; // Four-component vectors and 2x2 matrices
			case 0x8B65, 0x8B67, 0x8F49, 0x8F4B: 6; // 2x3 or 3x2
			case 0x8B66, 0x8B69, 0x8F4A, 0x8F4D: 8; // 2x4 or 4x2
			case 0x8B5B, 0x8F47: 9; // 3x3
			case 0x8B68, 0x8B6A, 0x8F4C, 0x8F4E: 12; // 3x4 or 4x3
			case 0x8B5C, 0x8F48: 16; // 4x4
			default: 1;
		};
	}

	private static function uniformKind(type:Int):NativeGLUniformKind
	{
		if (type >= 0x8B56 && type <= 0x8B59) return NativeGLUniformKind.BOOLEAN;
		if (type == 0x1405 || type >= 0x8DC6 && type <= 0x8DC8) return NativeGLUniformKind.UNSIGNED;
		if (type == 0x1406 || type == 0x140A || type >= 0x8B50 && type <= 0x8B52 || type >= 0x8B5A && type <= 0x8B5C
			|| type >= 0x8B65 && type <= 0x8B6A || type >= 0x8F46 && type <= 0x8F4E || type >= 0x8FFC && type <= 0x8FFE)
			return NativeGLUniformKind.FLOAT;
		return NativeGLUniformKind.INTEGER;
	}

	public function getProgramBinary(program:Int, binaryFormat:Int):Bytes
	{
		final capacity = getProgramParameter(program, 0x8741); // PROGRAM_BINARY_LENGTH
		if (capacity <= 0) return Bytes.alloc(0);
		final binary = Bytes.alloc(capacity);
		final length = NativeGLAbi.getProgramBinary(program, binaryFormat, pointer(binary), capacity);
		if (length < 0) throw new haxe.Exception("OpenGL program binary queries are unavailable.");
		return length == capacity ? binary : binary.sub(0, length);
	}

	public function programBinary(program:Int, binaryFormat:Int, bytes:Bytes, offset:Int, length:Int):Void
	{
		final binary = binaryPointer(bytes, offset, length);
		if (!NativeGLAbi.programBinary(program, binaryFormat, binary, length))
			throw new haxe.Exception("OpenGL program binary loads are unavailable.");
	}

	public function programParameteri(program:Int, pname:Int, value:Int):Void
	{
		if (!NativeGLAbi.programParameteri(program, pname, value))
			throw new haxe.Exception("OpenGL program parameters are unavailable.");
	}

	public function shaderBinary(shaders:Array<Int>, binaryformat:Int, bytes:Bytes, offset:Int, length:Int):Void
	{
		final binary = binaryPointer(bytes, offset, length);
		final names = packInts(shaders);
		if (!NativeGLAbi.shaderBinary(shaders.length, names == null ? null : pointer(names), binaryformat, binary, length))
			throw new haxe.Exception("OpenGL shader binary loads are unavailable.");
	}

	private static function binaryPointer(bytes:Bytes, offset:Int, length:Int):NativeGLBytes
	{
		if (offset < 0 || length < 0 || offset > (bytes?.length ?? 0) - length) throw haxe.io.Error.OutsideBounds;
		return length == 0 ? null : pointer(bytes, offset);
	}

	public function getActiveUniformBlockName(program:Int, block:Int):String
	{
		final capacity = getActiveUniformBlocki(program, block, 0x8A41); // UNIFORM_BLOCK_NAME_LENGTH
		if (capacity <= 0) return null;
		final text = Bytes.alloc(capacity);
		return text.getString(0, NativeGLAbi.getActiveUniformBlockName(program, block, pointer(text), capacity));
	}

	public function getActiveUniformBlocki(program:Int, block:Int, pname:Int):Int
	{
		final count = NativeGLAbi.getUniformBlockCount(program, block, pname);
		if (count <= 0) return 0;
		final values = Bytes.alloc(count * 4);
		getActiveUniformBlockiv(program, block, pname, values, 0);
		return values.getInt32(0);
	}

	public function getActiveUniformBlockiv(program:Int, block:Int, pname:Int, out:Bytes, offset:Int):Void
	{
		final length = out?.length ?? 0;
		if (offset < 0 || offset > length || !NativeGLAbi.readUniformBlock(program, block, pname,
			offset == length ? null : pointer(out, offset), (length - offset) >> 2))
			throw haxe.io.Error.OutsideBounds;
	}

	public inline function getUniformBlockIndex(program:Int, name:String):Int
	{
		return NativeGLAbi.getUniformBlockIndex(program, pointer(Bytes.ofString(name + "\x00")));
	}

	public inline function uniformBlockBinding(program:Int, block:Int, binding:Int):Void
	{
		NativeGLAbi.uniformBlockBinding(program, block, binding);
	}

	public function getTransformFeedbackVarying(program:Int, index:Int):NativeGLActiveInfo
	{
		final capacity = getProgramParameter(program, 0x8C76); // TRANSFORM_FEEDBACK_VARYING_MAX_LENGTH
		if (capacity <= 0) return null;
		final name = Bytes.alloc(capacity);
		final typeAndSize = Bytes.alloc(8);
		final length = NativeGLAbi.getTransformFeedbackVarying(program, index, pointer(typeAndSize), pointer(name), capacity);
		return length == 0 ? null : {name: name.getString(0, length), type: typeAndSize.getInt32(0), size: typeAndSize.getInt32(4)};
	}

	public function fenceSync(condition:Int, flags:Int):NativeGLSync
	{
		final address = NativeGLAbi.fenceSync(condition, flags);
		if (address == null) return null;
		final sync = new NativeGLSync(this);
		sync.address = address;
		return sync;
	}

	public function deleteSync(sync:NativeGLSync):Void
	{
		if (sync == null) return;
		checkSyncOwner(sync);
		if (sync.address == null) return;
		NativeGLAbi.deleteSync(sync.address);
		sync.address = null;
	}

	public inline function isSync(sync:NativeGLSync):Bool
	{
		return sync != null && sync.owner == this && sync.address != null && NativeGLAbi.isSync(sync.address);
	}

	public inline function clientWaitSync(sync:NativeGLSync, flags:Int, timeout:Int64):Int
	{
		return NativeGLAbi.clientWaitSync(syncAddress(sync), flags, timeout.high, timeout.low);
	}

	public inline function waitSync(sync:NativeGLSync, flags:Int, timeout:Int64):Void
	{
		NativeGLAbi.waitSync(syncAddress(sync), flags, timeout.high, timeout.low);
	}

	public inline function getSyncParameteri(sync:NativeGLSync, pname:Int):Int
	{
		return NativeGLAbi.getSyncParameteri(syncAddress(sync), pname, 0);
	}

	public function getSyncParameteriv(sync:NativeGLSync, pname:Int, bytes:Bytes, offset:Int):Void
	{
		if (bytes == null || offset < 0 || offset > bytes.length - 4) throw haxe.io.Error.OutsideBounds;
		bytes.setInt32(offset, NativeGLAbi.getSyncParameteri(syncAddress(sync), pname, bytes.getInt32(offset)));
	}

	private function checkSyncOwner(sync:NativeGLSync):Void
	{
		if (this != sync.owner) throw new haxe.Exception("The OpenGL fence belongs to a different context.");
	}

	private function syncAddress(sync:NativeGLSync):NativeGLSyncAddress
	{
		if (sync == null) return null;
		checkSyncOwner(sync);
		return sync.address;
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
		checkBufferStorage(target);
	}

	public inline function bufferDataRange(target:Int, data:Bytes, usage:Int, offset:Int, length:Int):Void
	{
		if (offset < 0 || length < 0 || (data == null ? offset != 0 : offset > data.length - length)) throw haxe.io.Error.OutsideBounds;
		NativeGLAbi.bufferData(target, length, data == null || length == 0 ? null : pointer(data, offset), usage);
		checkBufferStorage(target);
	}

	public inline function bufferSubData(target:Int, offset:Int, data:Bytes):Void
	{
		NativeGLAbi.bufferSubData(target, offset, data.length, pointer(data));
	}

	public function bufferSubDataRange(target:Int, bufferOffset:Int, data:Bytes, offset:Int, length:Int):Void
	{
		if (bufferOffset < 0 || offset < 0 || length < 0 || offset > (data?.length ?? 0) - length) throw haxe.io.Error.OutsideBounds;
		if (length > 0) NativeGLAbi.bufferSubData(target, bufferOffset, length, pointer(data, offset));
	}

	public function getBufferSubData(target:Int, bufferOffset:Int, data:Bytes, offset:Int, length:Int):Void
	{
		if (bufferOffset < 0 || offset < 0 || length < 0 || data == null || offset > data.length - length) throw haxe.io.Error.OutsideBounds;
		if (length > 0) NativeGLAbi.getBufferSubData(target, bufferOffset, length, pointer(data, offset));
	}

	public inline function texImage2D(target:Int, level:Int, internalFormat:Int, width:Int, height:Int, border:Int, format:Int, type:Int,
			pixels:Bytes):Void
	{
		NativeGLAbi.texImage2D(target, level, internalFormat, width, height, border, format, type, pixels == null ? null : pointer(pixels));
	}

	public function texImage2DRange(target:Int, level:Int, internalformat:Int, width:Int, height:Int, border:Int, format:Int,
			type:Int, pixels:Bytes, offset:Int, ?available:Int):Void
	{
		final source = unpackPointer(width, height, null, format, type, pixels, offset, available, true);
		NativeGLAbi.texImage2DRange(target, level, internalformat, width, height, border, format, type, source, offset);
	}

	public function texImage3DRange(target:Int, level:Int, internalformat:Int, width:Int, height:Int, depth:Int, border:Int,
			format:Int, type:Int, pixels:Bytes, offset:Int, ?available:Int):Void
	{
		final source = unpackPointer(width, height, depth, format, type, pixels, offset, available, true);
		NativeGLAbi.texImage3D(target, level, internalformat, width, height, depth, border, format, type, source, offset);
	}

	public function texSubImage2DRange(target:Int, level:Int, xoffset:Int, yoffset:Int, width:Int, height:Int, format:Int,
			type:Int, pixels:Bytes, offset:Int, ?available:Int):Void
	{
		final source = unpackPointer(width, height, null, format, type, pixels, offset, available, false);
		NativeGLAbi.texSubImage2D(target, level, xoffset, yoffset, width, height, format, type, source, offset);
	}

	public function texSubImage3DRange(target:Int, level:Int, xoffset:Int, yoffset:Int, zoffset:Int, width:Int, height:Int,
			depth:Int, format:Int, type:Int, pixels:Bytes, offset:Int, ?available:Int):Void
	{
		final source = unpackPointer(width, height, depth, format, type, pixels, offset, available, false);
		NativeGLAbi.texSubImage3D(target, level, xoffset, yoffset, zoffset, width, height, depth, format, type, source, offset);
	}


	private function unpackPointer(width:Int, height:Int, depth:Null<Int>, format:Int, type:Int, pixels:Bytes, offset:Int,
			available:Null<Int>, allocate:Bool):NativeGLBytes
	{
		final bufferBound = getInteger(0x88EF) != 0; // PIXEL_UNPACK_BUFFER_BINDING
		if (pixels == null)
		{
			final needsPixels = !allocate && width > 0 && height > 0 && (depth ?? 1) > 0;
			if (offset < 0 || !bufferBound && (offset != 0 || needsPixels)) throw haxe.io.Error.OutsideBounds;
			return null;
		}
		if (bufferBound) throw new haxe.Exception("A bound pixel unpack buffer requires a byte offset.");
		if (offset < 0 || offset > pixels.length) throw haxe.io.Error.OutsideBounds;
		if (width > 0 && height > 0 && (depth ?? 1) > 0)
		{
			final pixelBytes = pixelSize(format, type);
			final rowLength = getInteger(0x0CF2); // UNPACK_ROW_LENGTH
			final alignment = getInteger(0x0CF5); // UNPACK_ALIGNMENT
			final rowStride = pixelRowStride(width, pixelBytes, rowLength, alignment);
			final skipRows = getInteger(0x0CF3); // UNPACK_SKIP_ROWS
			final skipPixels = getInteger(0x0CF4); // UNPACK_SKIP_PIXELS
			var required = pixelRowEnd(width, height, pixelBytes, rowStride, skipRows, skipPixels);
			if (depth != null)
			{
				final imageHeight = getInteger(0x806E); // UNPACK_IMAGE_HEIGHT
				final skipImages = getInteger(0x806D); // UNPACK_SKIP_IMAGES
				final imageStride = rowStride * (imageHeight == 0 ? height : imageHeight);
				required += (skipImages + (depth : Float) - 1) * imageStride;
			}
			if (required > pixels.length - offset || available != null && required > available) throw haxe.io.Error.OutsideBounds;
		}
		return pointer(pixels, offset);
	}

	private static function pixelRowStride(width:Int, pixelBytes:Int, rowLength:Int, alignment:Int):Float
	{
		final rowBytes = (rowLength == 0 ? width : rowLength) * (pixelBytes : Float);
		return Math.fceil(rowBytes / alignment) * alignment;
	}

	private static function pixelRowEnd(width:Int, height:Int, pixelBytes:Int, rowStride:Float, skipRows:Int, skipPixels:Int):Float
	{
		return (skipRows + (height : Float) - 1) * rowStride + (skipPixels + (width : Float)) * pixelBytes;
	}

	private static function pixelSize(format:Int, type:Int):Int
	{
		// Packed types describe one entire pixel. Scalar types contribute one value per component.
		final scalar = switch (type)
		{
			case 0x8032, 0x8362: return 1; // Packed unsigned byte
			case 0x8033, 0x8034, 0x8363, 0x8364, 0x8365, 0x8366, 0x85BA, 0x85BB: return 2; // Packed unsigned short
			case 0x8035, 0x8036, 0x8367, 0x8368, 0x84FA, 0x8C3B, 0x8C3E: return 4; // Packed unsigned int
			case 0x8DAD: return 8; // FLOAT_32_UNSIGNED_INT_24_8_REV
			case 0x1400, 0x1401: 1; // BYTE, UNSIGNED_BYTE
			case 0x1402, 0x1403, 0x140B, 0x8D61: 2; // SHORT, UNSIGNED_SHORT, HALF_FLOAT, HALF_FLOAT_OES
			case 0x1404, 0x1405, 0x1406, 0x140C: 4; // INT, UNSIGNED_INT, FLOAT, FIXED
			default: throw new haxe.Exception("Unsupported OpenGL client pixel type.");
		};
		final components = switch (format)
		{
			case 0x1900, 0x1901, 0x1902, 0x1903, 0x1904, 0x1905, 0x1906, 0x1909, 0x8D94, 0x8D95, 0x8D96, 0x8D97: 1;
			case 0x190A, 0x8227, 0x8228: 2; // LUMINANCE_ALPHA, RG, RG_INTEGER
			case 0x1907, 0x80E0, 0x8D98, 0x8D9A: 3; // RGB, BGR, RGB_INTEGER, BGR_INTEGER
			case 0x1908, 0x8000, 0x80E1, 0x8D99, 0x8D9B: 4; // RGBA, ABGR_EXT, BGRA, RGBA_INTEGER, BGRA_INTEGER
			default: throw new haxe.Exception("Unsupported OpenGL client pixel format.");
		};
		return components * scalar;
	}

	public inline function uniformMatrix4fv(location:Int, transpose:Bool, matrices:Bytes):Void
	{
		NativeGLAbi.uniformMatrix4fv(location, Std.int(matrices.length / 64), transpose, pointer(matrices));
	}

	public inline function readPixels(x:Int, y:Int, width:Int, height:Int, format:Int, type:Int, pixels:Bytes, offset:Int = 0):Void
	{
		NativeGLAbi.readPixels(x, y, width, height, format, type, pointer(pixels, offset));
	}

	public function readPixelsRange(x:Int, y:Int, width:Int, height:Int, format:Int, type:Int, pixels:Bytes, offset:Int, available:Null<Int>):Void
	{
		final bufferBound = getInteger(0x88ED) != 0; // PIXEL_PACK_BUFFER_BINDING
		if (pixels == null)
		{
			if (offset < 0 || !bufferBound && (offset != 0 || width > 0 && height > 0)) throw haxe.io.Error.OutsideBounds;
			NativeGLAbi.readPixelsRange(x, y, width, height, format, type, null, offset);
			return;
		}
		if (bufferBound) throw new haxe.Exception("A bound pixel pack buffer requires a byte offset.");
		if (offset < 0 || offset > pixels.length) throw haxe.io.Error.OutsideBounds;
		if (width > 0 && height > 0)
		{
			final pixelBytes = pixelSize(format, type);
			final rowLength = getInteger(0x0D02); // PACK_ROW_LENGTH
			final alignment = getInteger(0x0D05); // PACK_ALIGNMENT
			final rowStride = pixelRowStride(width, pixelBytes, rowLength, alignment);
			final skipRows = getInteger(0x0D03); // PACK_SKIP_ROWS
			final skipPixels = getInteger(0x0D04); // PACK_SKIP_PIXELS
			final end = pixelRowEnd(width, height, pixelBytes, rowStride, skipRows, skipPixels);
			if (end > pixels.length - offset || available != null && end > available) throw haxe.io.Error.OutsideBounds;
		}
		NativeGLAbi.readPixelsRange(x, y, width, height, format, type, pointer(pixels, offset), offset);
	}

	public inline function createBuffer():Int return NativeGLAbi.create_buffer();
	public inline function deleteBuffer(buffer:Int):Void
	{
		invalidateBufferMapping(buffer);
		NativeGLAbi.delete_buffer(buffer);
		forgetObject(NativeGLObjectType.BUFFER, buffer);
	}
	public inline function createVertexArray():Int return NativeGLAbi.create_vertexArray();
	public inline function deleteVertexArray(array:Int):Void
	{
		NativeGLAbi.delete_vertexArray(array);
		forgetObject(NativeGLObjectType.VERTEX_ARRAY_OBJECT, array);
	}
	public inline function createTexture():Int return NativeGLAbi.create_texture();
	public inline function deleteTexture(texture:Int):Void
	{
		NativeGLAbi.delete_texture(texture);
		forgetObject(NativeGLObjectType.TEXTURE, texture);
	}
	public function mapBufferRange(target:Int, offset:Int, length:Int, access:Int):Bytes
	{
		final id = NativeGLAbi.bufferBinding(target);
		final address = NativeGLAbi.mapBufferRange(target, offset, length, access);
		if (address == null) return null;
		if (id == 0)
		{
			NativeGLAbi.unmapBuffer(target);
			throw new haxe.Exception("Could not resolve the mapped OpenGL buffer.");
		}
		return rememberBufferMapping(id, address, length);
	}

	public function unmapBuffer(target:Int):Bool
	{
		final id = NativeGLAbi.bufferBinding(target);
		final valid = NativeGLAbi.unmapBuffer(target);
		invalidateBufferMapping(id);
		return valid;
	}

	public function getBufferPointerv(target:Int, pname:Int):Bytes
	{
		final address = NativeGLAbi.getBufferPointerv(target, pname);
		if (pname != 0x88BD) return null; // BUFFER_MAP_POINTER
		final id = NativeGLAbi.bufferBinding(target);
		if (address == null)
		{
			invalidateBufferMapping(id);
			return null;
		}
		final old = bufferMappings?.get(id);
		if (old != null && pointer(old) == address) return old;
		if (id == 0) return null;
		final size = Bytes.alloc(8);
		NativeGLAbi.getBufferParameteri64v(target, 0x9120, pointer(size)); // BUFFER_MAP_LENGTH
		final length = size.getInt64(0);
		if (length.high != 0 || length.low <= 0) throw haxe.io.Error.OutsideBounds;
		return rememberBufferMapping(id, address, length.low);
	}

	public function getBufferParameteriv(target:Int, pname:Int, bytes:Bytes, offset:Int):Void
	{
		if (bytes == null || offset < 0 || offset > bytes.length - 4) throw haxe.io.Error.OutsideBounds;
		NativeGLAbi.getBufferParameteriv(target, pname, pointer(bytes, offset));
	}

	public function getBufferParameteri64v(target:Int, pname:Int, bytes:Bytes, offset:Int):Void
	{
		if (bytes == null || offset < 0 || offset > bytes.length - 8) throw haxe.io.Error.OutsideBounds;
		NativeGLAbi.getBufferParameteri64v(target, pname, pointer(bytes, offset));
	}

	private function rememberBufferMapping(id:Int, address:NativeGLBytes, length:Int):Bytes
	{
		invalidateBufferMapping(id);
		#if hl
		final bytes = @:privateAccess new Bytes(address, length);
		#else
		final bytes = Bytes.ofData(cpp.Pointer.fromRaw(address).toUnmanagedArray(length));
		#end
		if (bufferMappings == null) bufferMappings = [];
		bufferMappings.set(id, bytes);
		return bytes;
	}

	private function invalidateBufferMapping(id:Int):Void
	{
		final bytes = bufferMappings?.get(id);
		if (bytes == null) return;
		bufferMappings.remove(id);
		detachBufferMapping(bytes);
	}

	private static function detachBufferMapping(bytes:Bytes):Void
	{
		#if hl
		@:privateAccess bytes.b = new hl.Bytes(0);
		#else
		cpp.NativeArray.setUnmanagedData(bytes.getData(), null, 0);
		#end
		@:privateAccess bytes.length = 0;
	}

	private function checkBufferStorage(target:Int):Void
	{
		if (bufferMappings == null) return;
		final id = NativeGLAbi.bufferBinding(target);
		if (bufferMappings.exists(id) && NativeGLAbi.getBufferPointerv(target, 0x88BD) == null)
			invalidateBufferMapping(id);
	}

	public inline function getBufferParameter(target:Int, parameter:Int):Int return NativeGLAbi.get_buffer_parameter(target, parameter);
	public inline function getShaderParameter(shader:Int, parameter:Int):Int return NativeGLAbi.get_shader_parameter(shader, parameter);
	public inline function getProgramParameter(program:Int, parameter:Int):Int return NativeGLAbi.get_program_parameter(program, parameter);

	private static inline function pointer(bytes:Bytes, offset:Int = 0):NativeGLBytes
	{
		#if hl
		return bytes.getData().bytes.offset(offset);
		#else
		return cpp.Pointer.ofArray(bytes.getData()).add(offset).raw;
		#end
	}

	public inline function getError():Int
	{
		return NativeGLAbi.getError();
	}

	public inline function createShader(type:Int):Null<Int>
	{
		final shader = NativeGLAbi.createShader(type);
		return shader == 0 ? null : shader;
	}

	public inline function compileShader(shader:Int):Void
	{
		NativeGLAbi.compileShader(shader);
	}

	public inline function deleteShader(shader:Int):Void
	{
		NativeGLAbi.deleteShader(shader);
		requestObjectDeletion(NativeGLObjectType.SHADER, shader);
	}

	public inline function createProgram():Null<Int>
	{
		final program = NativeGLAbi.createProgram();
		return program == 0 ? null : program;
	}

	public inline function attachShader(program:Int, shader:Int):Void
	{
		NativeGLAbi.attachShader(program, shader);
		final parent = objects?.get(NativeGLObjectType.PROGRAM)?.get(program);
		final child = objects?.get(NativeGLObjectType.SHADER)?.get(shader);
		if (parent != null && child != null)
		{
			if (parent.refs == null) parent.refs = [child];
			else if (!parent.refs.contains(child)) parent.refs.push(child);
		}
	}

	public inline function detachShader(program:Int, shader:Int):Void
	{
		NativeGLAbi.detachShader(program, shader);
		final child = objects?.get(NativeGLObjectType.SHADER)?.get(shader);
		if (child != null) objects?.get(NativeGLObjectType.PROGRAM)?.get(program)?.refs?.remove(child);
		collectDeletedObjects();
	}

	public function getAttachedShaders(program:Int):Array<Int>
	{
		final capacity = getProgramParameter(program, 0x8B85); // ATTACHED_SHADERS
		if (capacity <= 0) return [];
		final names = Bytes.alloc(capacity * 4);
		final count = NativeGLAbi.getAttachedShaders(program, capacity, pointer(names));
		return [for (index in 0...count) names.getInt32(index * 4)];
	}

	public inline function linkProgram(program:Int):Void
	{
		NativeGLAbi.linkProgram(program);
	}

	public inline function useProgram(program:Null<Int>):Void
	{
		NativeGLAbi.useProgram(program ?? 0);
		if (hasDeferredPrograms) collectDeletedObjects();
	}

	public inline function deleteProgram(program:Int):Void
	{
		NativeGLAbi.deleteProgram(program);
		requestObjectDeletion(NativeGLObjectType.PROGRAM, program);
	}

	public inline function uniform1i(location:Int, value:Int):Void
	{
		NativeGLAbi.uniform1i(location, value);
	}

	public inline function uniform4f(location:Int, x:Float, y:Float, z:Float, w:Float):Void
	{
		NativeGLAbi.uniform4f(location, x, y, z, w);
	}

	public inline function uniform1f(location:Int, v0:Float):Void
	{
		NativeGLAbi.uniform1f(location, v0);
	}

	public inline function uniform2f(location:Int, v0:Float, v1:Float):Void
	{
		NativeGLAbi.uniform2f(location, v0, v1);
	}

	public inline function uniform3f(location:Int, v0:Float, v1:Float, v2:Float):Void
	{
		NativeGLAbi.uniform3f(location, v0, v1, v2);
	}

	public inline function uniform2i(location:Int, x:Int, y:Int):Void
	{
		NativeGLAbi.uniform2i(location, x, y);
	}

	public inline function uniform3i(location:Int, v0:Int, v1:Int, v2:Int):Void
	{
		NativeGLAbi.uniform3i(location, v0, v1, v2);
	}

	public inline function uniform4i(location:Int, v0:Int, v1:Int, v2:Int, v3:Int):Void
	{
		NativeGLAbi.uniform4i(location, v0, v1, v2, v3);
	}

	public inline function uniform1ui(location:Int, v0:Int):Void
	{
		NativeGLAbi.uniform1ui(location, v0);
	}

	public inline function uniform2ui(location:Int, x:Int, y:Int):Void
	{
		NativeGLAbi.uniform2ui(location, x, y);
	}

	public inline function uniform3ui(location:Int, v0:Int, v1:Int, v2:Int):Void
	{
		NativeGLAbi.uniform3ui(location, v0, v1, v2);
	}

	public inline function uniform4ui(location:Int, v0:Int, v1:Int, v2:Int, v3:Int):Void
	{
		NativeGLAbi.uniform4ui(location, v0, v1, v2, v3);
	}

	public inline function uniform1fv(location:Int, count:Int, bytes:Bytes, offset:Int):Void
	{
		NativeGLAbi.uniform1fv(location, count, inputPointer(bytes, offset, count, 4));
	}

	public inline function uniform1iv(location:Int, count:Int, bytes:Bytes, offset:Int):Void
	{
		NativeGLAbi.uniform1iv(location, count, inputPointer(bytes, offset, count, 4));
	}

	public inline function uniform1uiv(location:Int, count:Int, bytes:Bytes, offset:Int):Void
	{
		NativeGLAbi.uniform1uiv(location, count, inputPointer(bytes, offset, count, 4));
	}

	public inline function uniform2fv(location:Int, count:Int, bytes:Bytes, offset:Int):Void
	{
		NativeGLAbi.uniform2fv(location, count, inputPointer(bytes, offset, count, 8));
	}

	public inline function uniform2iv(location:Int, count:Int, bytes:Bytes, offset:Int):Void
	{
		NativeGLAbi.uniform2iv(location, count, inputPointer(bytes, offset, count, 8));
	}

	public inline function uniform2uiv(location:Int, count:Int, bytes:Bytes, offset:Int):Void
	{
		NativeGLAbi.uniform2uiv(location, count, inputPointer(bytes, offset, count, 8));
	}

	public inline function uniform3fv(location:Int, count:Int, bytes:Bytes, offset:Int):Void
	{
		NativeGLAbi.uniform3fv(location, count, inputPointer(bytes, offset, count, 12));
	}

	public inline function uniform3iv(location:Int, count:Int, bytes:Bytes, offset:Int):Void
	{
		NativeGLAbi.uniform3iv(location, count, inputPointer(bytes, offset, count, 12));
	}

	public inline function uniform3uiv(location:Int, count:Int, bytes:Bytes, offset:Int):Void
	{
		NativeGLAbi.uniform3uiv(location, count, inputPointer(bytes, offset, count, 12));
	}

	public inline function uniform4fvRange(location:Int, count:Int, bytes:Bytes, offset:Int):Void
	{
		NativeGLAbi.uniform4fv(location, count, inputPointer(bytes, offset, count, 16));
	}

	public inline function uniform4iv(location:Int, count:Int, bytes:Bytes, offset:Int):Void
	{
		NativeGLAbi.uniform4iv(location, count, inputPointer(bytes, offset, count, 16));
	}

	public inline function uniform4uiv(location:Int, count:Int, bytes:Bytes, offset:Int):Void
	{
		NativeGLAbi.uniform4uiv(location, count, inputPointer(bytes, offset, count, 16));
	}

	public inline function uniformMatrix2fv(location:Int, count:Int, transpose:Bool, bytes:Bytes, offset:Int):Void
	{
		NativeGLAbi.uniformMatrix2fv(location, count, transpose, inputPointer(bytes, offset, count, 16));
	}

	public inline function uniformMatrix2x3fv(location:Int, count:Int, transpose:Bool, bytes:Bytes, offset:Int):Void
	{
		NativeGLAbi.uniformMatrix2x3fv(location, count, transpose, inputPointer(bytes, offset, count, 24));
	}

	public inline function uniformMatrix2x4fv(location:Int, count:Int, transpose:Bool, bytes:Bytes, offset:Int):Void
	{
		NativeGLAbi.uniformMatrix2x4fv(location, count, transpose, inputPointer(bytes, offset, count, 32));
	}

	public inline function uniformMatrix3fv(location:Int, count:Int, transpose:Bool, bytes:Bytes, offset:Int):Void
	{
		NativeGLAbi.uniformMatrix3fv(location, count, transpose, inputPointer(bytes, offset, count, 36));
	}

	public inline function uniformMatrix3x2fv(location:Int, count:Int, transpose:Bool, bytes:Bytes, offset:Int):Void
	{
		NativeGLAbi.uniformMatrix3x2fv(location, count, transpose, inputPointer(bytes, offset, count, 24));
	}

	public inline function uniformMatrix3x4fv(location:Int, count:Int, transpose:Bool, bytes:Bytes, offset:Int):Void
	{
		NativeGLAbi.uniformMatrix3x4fv(location, count, transpose, inputPointer(bytes, offset, count, 48));
	}

	public inline function uniformMatrix4fvRange(location:Int, count:Int, transpose:Bool, bytes:Bytes, offset:Int):Void
	{
		NativeGLAbi.uniformMatrix4fv(location, count, transpose, inputPointer(bytes, offset, count, 64));
	}

	public inline function uniformMatrix4x2fv(location:Int, count:Int, transpose:Bool, bytes:Bytes, offset:Int):Void
	{
		NativeGLAbi.uniformMatrix4x2fv(location, count, transpose, inputPointer(bytes, offset, count, 32));
	}

	public inline function uniformMatrix4x3fv(location:Int, count:Int, transpose:Bool, bytes:Bytes, offset:Int):Void
	{
		NativeGLAbi.uniformMatrix4x3fv(location, count, transpose, inputPointer(bytes, offset, count, 48));
	}

	private static function inputPointer(bytes:Bytes, offset:Int, count:Int, stride:Int):NativeGLBytes
	{
		if (count <= 0) return null;
		if (bytes == null || offset < 0 || offset > bytes.length || count > Std.int((bytes.length - offset) / stride))
			throw haxe.io.Error.OutsideBounds;
		if ((offset & 3) != 0) return pointer(bytes.sub(offset, count * stride));
		return pointer(bytes, offset);
	}

	public inline function bindBuffer(target:Int, buffer:Null<Int>):Void
	{
		NativeGLAbi.bindBuffer(target, buffer ?? 0);
	}

	public inline function bindVertexArray(array:Null<Int>):Void
	{
		NativeGLAbi.bindVertexArray(array ?? 0);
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

	// Lime 8.4's OpenGL 4.3 vertex attribute binding and polygon mode: false where the context lacks the entry point
	public inline function polygonMode(face:Int, mode:Int):Bool
	{
		return NativeGLAbi.polygonMode(face, mode);
	}

	public inline function bindVertexBuffer(bindingindex:Int, buffer:Int, offset:Float, stride:Int):Bool
	{
		return NativeGLAbi.bindVertexBuffer(bindingindex, buffer, offset, stride);
	}

	public inline function vertexAttribFormat(attribindex:Int, size:Int, type:Int, normalized:Bool, relativeoffset:Int):Bool
	{
		return NativeGLAbi.vertexAttribFormat(attribindex, size, type, normalized, relativeoffset);
	}

	public inline function vertexAttribIFormat(attribindex:Int, size:Int, type:Int, relativeoffset:Int):Bool
	{
		return NativeGLAbi.vertexAttribIFormat(attribindex, size, type, relativeoffset);
	}

	public inline function vertexAttribLFormat(attribindex:Int, size:Int, type:Int, relativeoffset:Int):Bool
	{
		return NativeGLAbi.vertexAttribLFormat(attribindex, size, type, relativeoffset);
	}

	public inline function vertexAttribBinding(attribindex:Int, bindingindex:Int):Bool
	{
		return NativeGLAbi.vertexAttribBinding(attribindex, bindingindex);
	}

	public inline function vertexBindingDivisor(bindingindex:Int, divisor:Int):Bool
	{
		return NativeGLAbi.vertexBindingDivisor(bindingindex, divisor);
	}

	public inline function pointSize(size:Float):Bool
	{
		return NativeGLAbi.pointSize(size);
	}

	/** glCopyImageSubData's fifteen arguments, in its order **/
	public function copyImageSubData(args:Array<Int>):Bool
	{
		final packed = Bytes.alloc(args.length * 4);
		for (index in 0...args.length) packed.setInt32(index * 4, args[index]);
		return NativeGLAbi.copyImageSubData(pointer(packed));
	}

	public inline function vertexAttribIPointer(index:Int, size:Int, type:Int, stride:Int, offset:Int):Void
	{
		NativeGLAbi.vertexAttribIPointer(index, size, type, stride, offset);
	}

	public inline function vertexAttribDivisor(index:Int, divisor:Int):Void
	{
		if (!NativeGLAbi.vertexAttribDivisor(index, divisor))
			throw new haxe.Exception("OpenGL vertex attribute divisors are unavailable in this context.");
	}

	public inline function drawArrays(mode:Int, first:Int, count:Int):Void
	{
		NativeGLAbi.drawArrays(mode, first, count);
	}

	public inline function drawArraysInstanced(mode:Int, first:Int, count:Int, instanceCount:Int):Void
	{
		NativeGLAbi.drawArraysInstanced(mode, first, count, instanceCount);
	}

	public inline function drawElements(mode:Int, count:Int, type:Int, offset:Int):Void
	{
		NativeGLAbi.drawElements(mode, count, type, offset);
	}

	public inline function drawElementsInstanced(mode:Int, count:Int, type:Int, offset:Int, instanceCount:Int):Void
	{
		NativeGLAbi.drawElementsInstanced(mode, count, type, offset, instanceCount);
	}

	public inline function drawRangeElements(mode:Int, start:Int, end:Int, count:Int, type:Int, offset:Int):Void
	{
		NativeGLAbi.drawRangeElements(mode, start, end, count, type, offset);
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

	public inline function bindTexture(target:Int, texture:Null<Int>):Void
	{
		NativeGLAbi.bindTexture(target, texture ?? 0);
	}

	public inline function texParameteri(target:Int, parameter:Int, value:Int):Void
	{
		NativeGLAbi.texParameteri(target, parameter, value);
	}

	public inline function generateMipmap(target:Int):Void
	{
		NativeGLAbi.generateMipmap(target);
	}

	public inline function readBuffer(src:Int):Void
	{
		NativeGLAbi.readBuffer(src);
	}

	public inline function clearBufferfi(buffer:Int, drawbuffer:Int, depth:Float, stencil:Int):Void
	{
		NativeGLAbi.clearBufferfi(buffer, drawbuffer, depth, stencil);
	}

	public function invalidateFramebuffer(target:Int, attachments:Array<Int>):Void
	{
		final data = packInts(attachments);
		NativeGLAbi.invalidateFramebuffer(target, attachments.length, data == null ? null : pointer(data));
	}

	public function invalidateSubFramebuffer(target:Int, attachments:Array<Int>, x:Int, y:Int, width:Int, height:Int):Void
	{
		final data = packInts(attachments);
		NativeGLAbi.invalidateSubFramebuffer(target, attachments.length, data == null ? null : pointer(data), x, y, width, height);
	}

	private static function packInts(values:Array<Int>):Bytes
	{
		if (values.length == 0) return null;
		final bytes = Bytes.alloc(values.length * 4);
		for (index in 0...values.length)
			bytes.setInt32(index * 4, values[index]);
		return bytes;
	}

	public inline function drawBuffers(buffers:Array<Int>):Void
	{
		final values = packInts(buffers);
		NativeGLAbi.drawBuffers(buffers.length, values == null ? null : pointer(values));
	}

	public inline function clearBufferfv(buffer:Int, drawbuffer:Int, bytes:Bytes, offset:Int):Void
	{
		final stride = buffer == 0x1800 ? 16 : 4; // COLOR or one depth/stencil component
		NativeGLAbi.clearBufferfv(buffer, drawbuffer, inputPointer(bytes, offset, 1, stride));
	}

	public inline function clearBufferiv(buffer:Int, drawbuffer:Int, bytes:Bytes, offset:Int):Void
	{
		final stride = buffer == 0x1800 ? 16 : 4; // COLOR or one depth/stencil component
		NativeGLAbi.clearBufferiv(buffer, drawbuffer, inputPointer(bytes, offset, 1, stride));
	}

	public inline function clearBufferuiv(buffer:Int, drawbuffer:Int, bytes:Bytes, offset:Int):Void
	{
		final stride = buffer == 0x1800 ? 16 : 4; // COLOR or one depth/stencil component
		NativeGLAbi.clearBufferuiv(buffer, drawbuffer, inputPointer(bytes, offset, 1, stride));
	}

	public inline function bindFramebuffer(target:Int, framebuffer:Null<Int>):Void
	{
		NativeGLAbi.bindFramebuffer(target, framebuffer ?? 0);
	}

	public inline function bindRenderbuffer(target:Int, renderbuffer:Null<Int>):Void
	{
		NativeGLAbi.bindRenderbuffer(target, renderbuffer ?? 0);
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
		forgetObject(NativeGLObjectType.FRAMEBUFFER, framebuffer);
	}

	public inline function createRenderbuffer():Int
	{
		return NativeGLAbi.create_renderbuffer();
	}

	public inline function deleteRenderbuffer(renderbuffer:Int):Void
	{
		NativeGLAbi.delete_renderbuffer(renderbuffer);
		forgetObject(NativeGLObjectType.RENDERBUFFER, renderbuffer);
	}

	public inline function vertexAttrib1f(index:Int, v0:Float):Void
	{
		NativeGLAbi.vertexAttrib1f(index, v0);
	}

	public function vertexAttrib1fv(index:Int, bytes:Bytes, offset:Int):Void
	{
		if (bytes == null || offset < 0 || offset > bytes.length - 4) throw haxe.io.Error.OutsideBounds;
		vertexAttrib1f(index, bytes.getFloat(offset));
	}

	public inline function vertexAttrib2f(index:Int, v0:Float, v1:Float):Void
	{
		NativeGLAbi.vertexAttrib2f(index, v0, v1);
	}

	public function vertexAttrib2fv(index:Int, bytes:Bytes, offset:Int):Void
	{
		if (bytes == null || offset < 0 || offset > bytes.length - 8) throw haxe.io.Error.OutsideBounds;
		vertexAttrib2f(index, bytes.getFloat(offset), bytes.getFloat(offset + 4));
	}

	public inline function vertexAttrib3f(index:Int, v0:Float, v1:Float, v2:Float):Void
	{
		NativeGLAbi.vertexAttrib3f(index, v0, v1, v2);
	}

	public function vertexAttrib3fv(index:Int, bytes:Bytes, offset:Int):Void
	{
		if (bytes == null || offset < 0 || offset > bytes.length - 12) throw haxe.io.Error.OutsideBounds;
		vertexAttrib3f(index, bytes.getFloat(offset), bytes.getFloat(offset + 4), bytes.getFloat(offset + 8));
	}

	public inline function vertexAttrib4f(index:Int, v0:Float, v1:Float, v2:Float, v3:Float):Void
	{
		NativeGLAbi.vertexAttrib4f(index, v0, v1, v2, v3);
	}

	public function vertexAttrib4fv(index:Int, bytes:Bytes, offset:Int):Void
	{
		if (bytes == null || offset < 0 || offset > bytes.length - 16) throw haxe.io.Error.OutsideBounds;
		vertexAttrib4f(index, bytes.getFloat(offset), bytes.getFloat(offset + 4), bytes.getFloat(offset + 8), bytes.getFloat(offset + 12));
	}

	public inline function vertexAttribI4i(index:Int, v0:Int, v1:Int, v2:Int, v3:Int):Void
	{
		NativeGLAbi.vertexAttribI4i(index, v0, v1, v2, v3);
	}

	public function vertexAttribI4iv(index:Int, bytes:Bytes, offset:Int):Void
	{
		if (bytes == null || offset < 0 || offset > bytes.length - 16) throw haxe.io.Error.OutsideBounds;
		vertexAttribI4i(index, bytes.getInt32(offset), bytes.getInt32(offset + 4), bytes.getInt32(offset + 8), bytes.getInt32(offset + 12));
	}

	public inline function vertexAttribI4ui(index:Int, v0:Int, v1:Int, v2:Int, v3:Int):Void
	{
		NativeGLAbi.vertexAttribI4ui(index, v0, v1, v2, v3);
	}

	public function vertexAttribI4uiv(index:Int, bytes:Bytes, offset:Int):Void
	{
		if (bytes == null || offset < 0 || offset > bytes.length - 16) throw haxe.io.Error.OutsideBounds;
		vertexAttribI4ui(index, bytes.getInt32(offset), bytes.getInt32(offset + 4), bytes.getInt32(offset + 8), bytes.getInt32(offset + 12));
	}

	public function getVertexAttribf(index:Int, pname:Int):Float
	{
		final values = Bytes.alloc(vertexAttribSize(pname));
		NativeGLAbi.getVertexAttribValues(index, pname, 0, pointer(values));
		return values.getFloat(0);
	}

	public inline function getVertexAttribfv(index:Int, pname:Int, bytes:Bytes, offset:Int):Void
	{
		readVertexAttrib(index, pname, 0, bytes, offset);
	}

	public function getVertexAttribi(index:Int, pname:Int):Int
	{
		final values = Bytes.alloc(vertexAttribSize(pname));
		NativeGLAbi.getVertexAttribValues(index, pname, 1, pointer(values));
		return values.getInt32(0);
	}

	public inline function getVertexAttribiv(index:Int, pname:Int, bytes:Bytes, offset:Int):Void
	{
		readVertexAttrib(index, pname, 1, bytes, offset);
	}

	public function getVertexAttribIi(index:Int, pname:Int):Int
	{
		final values = Bytes.alloc(vertexAttribSize(pname));
		NativeGLAbi.getVertexAttribValues(index, pname, 2, pointer(values));
		return values.getInt32(0);
	}

	public inline function getVertexAttribIiv(index:Int, pname:Int, bytes:Bytes, offset:Int):Void
	{
		readVertexAttrib(index, pname, 2, bytes, offset);
	}

	public function getVertexAttribIui(index:Int, pname:Int):Int
	{
		final values = Bytes.alloc(vertexAttribSize(pname));
		NativeGLAbi.getVertexAttribValues(index, pname, 3, pointer(values));
		return values.getInt32(0);
	}

	public inline function getVertexAttribIuiv(index:Int, pname:Int, bytes:Bytes, offset:Int):Void
	{
		readVertexAttrib(index, pname, 3, bytes, offset);
	}

	private static inline function vertexAttribSize(pname:Int):Int
	{
		return pname == 0x8626 ? 16 : 4; // CURRENT_VERTEX_ATTRIB
	}

	private function readVertexAttrib(index:Int, pname:Int, kind:Int, bytes:Bytes, offset:Int):Void
	{
		if (bytes == null || offset < 0 || offset > bytes.length - vertexAttribSize(pname)) throw haxe.io.Error.OutsideBounds;
		NativeGLAbi.getVertexAttribValues(index, pname, kind, pointer(bytes, offset));
	}

	public function getVertexAttribOffset(index:Int, pname:Int):Int
	{
		final offset = NativeGLAbi.getVertexAttribOffset(index, pname);
		if (offset < 0) throw haxe.io.Error.OutsideBounds;
		return offset;
	}

	public function getBoolean(pname:Int):Bool
	{
		return stateScalar(pname, 0, StateKind.BOOLEAN, 1).get(0) != 0;
	}

	public inline function getBooleanv(pname:Int, bytes:Bytes, offset:Int):Void
	{
		readState(pname, 0, StateKind.BOOLEAN, bytes, offset);
	}

	public function getFloat(pname:Int):Float
	{
		return stateScalar(pname, 0, StateKind.FLOAT, 4).getFloat(0);
	}

	public inline function getFloatv(pname:Int, bytes:Bytes, offset:Int):Void
	{
		readState(pname, 0, StateKind.FLOAT, bytes, offset);
	}

	public function getInteger64(pname:Int):Int64
	{
		return stateScalar(pname, 0, StateKind.INTEGER64, 8).getInt64(0);
	}

	public function getIndexedInteger(pname:Int, index:Int):Int
	{
		return stateScalar(pname, index, StateKind.INDEXED_INTEGER, 4).getInt32(0);
	}

	public function getIndexedInteger64(pname:Int, index:Int):Int64
	{
		return stateScalar(pname, index, StateKind.INDEXED_INTEGER64, 8).getInt64(0);
	}

	public inline function getIntegerv(pname:Int, bytes:Bytes, offset:Int):Void
	{
		readState(pname, 0, StateKind.INTEGER, bytes, offset);
	}

	public inline function getInteger64v(pname:Int, bytes:Bytes, offset:Int):Void
	{
		readState(pname, 0, StateKind.INTEGER64, bytes, offset);
	}

	public inline function getIntegeri_v(pname:Int, index:Int, bytes:Bytes, offset:Int):Void
	{
		readState(pname, index, StateKind.INDEXED_INTEGER, bytes, offset);
	}

	public inline function getInteger64i_v(pname:Int, index:Int, bytes:Bytes, offset:Int):Void
	{
		readState(pname, index, StateKind.INDEXED_INTEGER64, bytes, offset);
	}

	private function stateScalar(pname:Int, index:Int, kind:StateKind, width:Int):Bytes
	{
		final count = NativeGLAbi.getStateCount(pname, kind.indexed());
		final value = Bytes.alloc((count <= 0 ? 1 : count) * width);
		if (count > 0) readState(pname, index, kind, value, 0);
		return value;
	}

	private function readState(pname:Int, index:Int, kind:StateKind, bytes:Bytes, offset:Int):Void
	{
		final size = bytes?.length ?? 0;
		if (offset < 0 || offset > size) throw haxe.io.Error.OutsideBounds;
		if (!NativeGLAbi.readState(pname, index, kind, offset == size ? null : pointer(bytes, offset), size - offset))
			throw haxe.io.Error.OutsideBounds;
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

	public inline function clearStencil(stencil:Int):Void
	{
		NativeGLAbi.clearStencil(stencil);
	}

	public inline function colorMask(red:Bool, green:Bool, blue:Bool, alpha:Bool):Void
	{
		NativeGLAbi.colorMask(red, green, blue, alpha);
	}

	public inline function depthMask(write:Bool):Void
	{
		NativeGLAbi.depthMask(write);
	}

	public inline function depthFunc(mode:Int):Void
	{
		NativeGLAbi.depthFunc(mode);
	}

	public inline function scissor(x:Int, y:Int, width:Int, height:Int):Void
	{
		NativeGLAbi.scissor(x, y, width, height);
	}

	public inline function stencilMask(mask:Int):Void
	{
		NativeGLAbi.stencilMask(mask);
	}

	public inline function stencilFunc(mode:Int, reference:Int, mask:Int):Void
	{
		NativeGLAbi.stencilFunc(mode, reference, mask);
	}

	public inline function stencilFuncSeparate(face:Int, func:Int, ref:Int, mask:Int):Void
	{
		NativeGLAbi.stencilFuncSeparate(face, func, ref, mask);
	}

	public inline function stencilMaskSeparate(face:Int, mask:Int):Void
	{
		NativeGLAbi.stencilMaskSeparate(face, mask);
	}

	public inline function stencilOp(fail:Int, zfail:Int, zpass:Int):Void
	{
		NativeGLAbi.stencilOp(fail, zfail, zpass);
	}

	public inline function stencilOpSeparate(face:Int, fail:Int, depthFail:Int, pass:Int):Void
	{
		NativeGLAbi.stencilOpSeparate(face, fail, depthFail, pass);
	}

	public inline function frontFace(mode:Int):Void
	{
		NativeGLAbi.frontFace(mode);
	}

	public inline function cullFace(mode:Int):Void
	{
		NativeGLAbi.cullFace(mode);
	}

	public inline function blendEquation(mode:Int):Void
	{
		NativeGLAbi.blendEquation(mode);
	}

	public inline function blendFunc(source:Int, destination:Int):Void
	{
		NativeGLAbi.blendFunc(source, destination);
	}

	public inline function blendColor(red:Float, green:Float, blue:Float, alpha:Float):Void
	{
		NativeGLAbi.blendColor(red, green, blue, alpha);
	}

	public inline function blendEquationSeparate(modeRGB:Int, modeAlpha:Int):Void
	{
		NativeGLAbi.blendEquationSeparate(modeRGB, modeAlpha);
	}

	public inline function blendFuncSeparate(srcRGB:Int, dstRGB:Int, srcAlpha:Int, dstAlpha:Int):Void
	{
		NativeGLAbi.blendFuncSeparate(srcRGB, dstRGB, srcAlpha, dstAlpha);
	}

	public inline function depthRange(zNear:Float, zFar:Float):Void
	{
		NativeGLAbi.depthRange(zNear, zFar);
	}

	public inline function clearDepth(depth:Float):Void
	{
		NativeGLAbi.clearDepth(depth);
	}

	public inline function texStorage2D(target:Int, level:Int, internalformat:Int, width:Int, height:Int):Void
	{
		if (!NativeGLAbi.texStorage2D(target, level, internalformat, width, height))
			throw new haxe.Exception("Immutable texture storage is unavailable on the current OpenGL context.");
	}

	public inline function texStorage3D(target:Int, level:Int, internalformat:Int, width:Int, height:Int, depth:Int):Void
	{
		if (!NativeGLAbi.texStorage3D(target, level, internalformat, width, height, depth))
			throw new haxe.Exception("Immutable texture storage is unavailable on the current OpenGL context.");
	}

	public inline function copyTexImage2D(target:Int, level:Int, internalformat:Int, x:Int, y:Int, width:Int, height:Int, border:Int):Void
	{
		NativeGLAbi.copyTexImage2D(target, level, internalformat, x, y, width, height, border);
	}

	public inline function copyTexSubImage2D(target:Int, level:Int, xoffset:Int, yoffset:Int, x:Int, y:Int, width:Int, height:Int):Void
	{
		NativeGLAbi.copyTexSubImage2D(target, level, xoffset, yoffset, x, y, width, height);
	}

	public inline function copyTexSubImage3D(target:Int, level:Int, xoffset:Int, yoffset:Int, zoffset:Int, x:Int, y:Int, width:Int, height:Int):Void
	{
		NativeGLAbi.copyTexSubImage3D(target, level, xoffset, yoffset, zoffset, x, y, width, height);
	}

	public inline function framebufferTextureLayer(target:Int, attachment:Int, texture:Int, level:Int, layer:Int):Void
	{
		NativeGLAbi.framebufferTextureLayer(target, attachment, texture, level, layer);
	}

	public inline function getFramebufferAttachmentParameteri(target:Int, attachment:Int, pname:Int):Int
	{
		return NativeGLAbi.getFramebufferAttachmentParameteri(target, attachment, pname, 0);
	}

	public function getFramebufferAttachmentParameteriv(target:Int, attachment:Int, pname:Int, bytes:Bytes, offset:Int):Void
	{
		if (bytes == null || offset < 0 || offset > bytes.length - 4) throw haxe.io.Error.OutsideBounds;
		bytes.setInt32(offset, NativeGLAbi.getFramebufferAttachmentParameteri(target, attachment, pname, bytes.getInt32(offset)));
	}

	public inline function getRenderbufferParameteri(target:Int, pname:Int):Int
	{
		return NativeGLAbi.getRenderbufferParameteri(target, pname, 0);
	}

	public function getRenderbufferParameteriv(target:Int, pname:Int, bytes:Bytes, offset:Int):Void
	{
		if (bytes == null || offset < 0 || offset > bytes.length - 4) throw haxe.io.Error.OutsideBounds;
		bytes.setInt32(offset, NativeGLAbi.getRenderbufferParameteri(target, pname, bytes.getInt32(offset)));
	}

	public inline function framebufferTexture2D(target:Int, attachment:Int, textureTarget:Int, texture:Int, level:Int):Void
	{
		NativeGLAbi.framebufferTexture2D(target, attachment, textureTarget, texture, level);
	}

	public inline function finish():Void
	{
		NativeGLAbi.finish();
	}

	public inline function hint(target:Int, mode:Int):Void
	{
		NativeGLAbi.hint(target, mode);
	}

	public inline function lineWidth(width:Float):Void
	{
		NativeGLAbi.lineWidth(width);
	}

	public inline function pixelStorei(pname:Int, param:Int):Void
	{
		NativeGLAbi.pixelStorei(pname, param);
	}

	public inline function texParameterf(target:Int, pname:Int, param:Float):Void
	{
		NativeGLAbi.texParameterf(target, pname, param);
	}

	public inline function getTexParameterf(target:Int, pname:Int):Float
	{
		return NativeGLAbi.getTexParameterf(target, pname);
	}

	public inline function bindSampler(unit:Int, sampler:Int):Void
	{
		NativeGLAbi.bindSampler(unit, sampler);
	}

	public inline function beginQuery(target:Int, query:NativeGLObject):Void
	{
		NativeGLAbi.beginQuery(target, objectName(QUERY, query));
	}

	public inline function endQuery(target:Int):Void
	{
		NativeGLAbi.endQuery(target);
	}

	public inline function getQueryi(target:Int, pname:Int):Int
	{
		return NativeGLAbi.getQueryi(target, pname, 0);
	}

	public function getQueryiv(target:Int, pname:Int, bytes:Bytes, offset:Int):Void
	{
		if (bytes == null || offset < 0 || offset > bytes.length - 4) throw haxe.io.Error.OutsideBounds;
		bytes.setInt32(offset, NativeGLAbi.getQueryi(target, pname, bytes.getInt32(offset)));
	}

	public inline function getQueryObjectui(query:NativeGLObject, pname:Int):Int
	{
		return NativeGLAbi.getQueryObjectui(objectName(QUERY, query), pname, 0, supportsQueryBuffer());
	}

	public function getQueryObjectuiv(query:NativeGLObject, pname:Int, bytes:Bytes, offset:Int):Void
	{
		if (bytes == null || offset < 0 || offset > bytes.length - 4) throw haxe.io.Error.OutsideBounds;
		final id = objectName(QUERY, query);
		bytes.setInt32(offset, NativeGLAbi.getQueryObjectui(id, pname, bytes.getInt32(offset), supportsQueryBuffer()));
	}

	private function supportsQueryBuffer():Bool
	{
		if (queryBufferSupported == null)
		{
			final version:String = getParameter(0x1F02); // VERSION
			if (StringTools.startsWith(version, "OpenGL ES"))
				queryBufferSupported = false;
			else
			{
				final major = getInteger(0x821B); // MAJOR_VERSION
				final minor = getInteger(0x821C); // MINOR_VERSION
				queryBufferSupported = major > 4 || (major == 4 && minor >= 4) || hasExtension("ARB_query_buffer_object")
					|| hasExtension("AMD_query_buffer_object");
			}
		}
		return queryBufferSupported;
	}

	public inline function samplerParameterf(sampler:Int, pname:Int, param:Float):Void
	{
		NativeGLAbi.samplerParameterf(sampler, pname, param);
	}

	public inline function samplerParameteri(sampler:Int, pname:Int, param:Int):Void
	{
		NativeGLAbi.samplerParameteri(sampler, pname, param);
	}

	public inline function getSamplerParameterf(sampler:Int, pname:Int):Float
	{
		return NativeGLAbi.getSamplerParameterf(sampler, pname);
	}

	public inline function getSamplerParameteri(sampler:Int, pname:Int):Int
	{
		return NativeGLAbi.getSamplerParameteri(sampler, pname);
	}

	public function getSamplerParameterVector(sampler:Int, pname:Int, bytes:Bytes, offset:Int, asFloat:Bool):Void
	{
		final length = pname == 0x1004 ? 16 : 4; // TEXTURE_BORDER_COLOR
		if (bytes == null || offset < 0 || offset > bytes.length - length) throw haxe.io.Error.OutsideBounds;
		if (asFloat) NativeGLAbi.getSamplerParameterfv(sampler, pname, pointer(bytes, offset));
		else NativeGLAbi.getSamplerParameteriv(sampler, pname, pointer(bytes, offset));
	}

	public function getTexParameterVector(target:Int, pname:Int, asFloat:Bool, bytes:Bytes, offset:Int):Void
	{
		final length = pname == 0x1004 || pname == 0x8E46 || pname == 0x8B9D ? 16 : 4;
		if (bytes == null || offset < 0 || offset > bytes.length - length) throw haxe.io.Error.OutsideBounds;
		NativeGLAbi.getTexParameterVector(target, pname, asFloat, pointer(bytes, offset));
	}

	public inline function getTexParameteri(target:Int, pname:Int):Int
	{
		return NativeGLAbi.getTexParameteri(target, pname);
	}

	public inline function flush():Void
	{
		NativeGLAbi.flush();
	}

	public function getParameter(parameter:Int):Dynamic
	{
		return switch (parameter)
		{
			case 0x1F00, 0x1F01, 0x1F02, 0x8B8C: // VENDOR, RENDERER, VERSION, SHADING_LANGUAGE_VERSION
				getString(parameter) ?? "";
			case 0x0D3A: // MAX_VIEWPORT_DIMS
				final out = Bytes.alloc(8);
				NativeGLAbi.getMaxViewportDimensions(pointer(out));
				[out.getInt32(0), out.getInt32(4)];
			case 0x0BA2: // VIEWPORT
				getViewport();
			case 0x0B73: // DEPTH_CLEAR_VALUE
				NativeGLAbi.getDepthClearValue();
			case 0x0B70: // DEPTH_RANGE
				final out = Bytes.alloc(8);
				NativeGLAbi.getDepthRange(pointer(out));
				[out.getFloat(0), out.getFloat(4)];
			case 0x8005: // BLEND_COLOR
				final out = Bytes.alloc(16);
				NativeGLAbi.getBlendColor(pointer(out));
				[for (channel in 0...4) out.getFloat(channel * 4)];
			case 0x0D52, 0x0D53, 0x0D54, 0x0D55, 0x0D56, 0x0D57: // RED_BITS to ALPHA_BITS, DEPTH_BITS, STENCIL_BITS
				framebufferBits(parameter);
			default:
				getInteger(parameter);
		};
	}

	/**
		The bits a channel has in the framebuffer drawn to, as Lime reads them from its compatibility context and WebGL
		answers them: Flight's context is a core one, where RED_BITS to STENCIL_BITS are no longer parameters, so they are
		read from the attachment of the bound draw framebuffer, the window's own where none is bound. 0 where there is no
		such attachment
	**/
	private function framebufferBits(parameter:Int):Int
	{
		final DRAW_FRAMEBUFFER = 0x8CA9;
		final windowFramebuffer = getInteger(0x8CA6) == 0; // DRAW_FRAMEBUFFER_BINDING
		final attachment = switch (parameter)
		{
			case 0x0D56: windowFramebuffer ? 0x1801 : 0x8D00; // DEPTH, DEPTH_ATTACHMENT
			case 0x0D57: windowFramebuffer ? 0x1802 : 0x8D20; // STENCIL, STENCIL_ATTACHMENT
			default:
				if (!windowFramebuffer) 0x8CE0; // COLOR_ATTACHMENT0
				else switch (getInteger(0x0C01)) // DRAW_BUFFER
				{
					case 0x0404, 0x0400: 0x0400; // FRONT, FRONT_LEFT
					default: 0x0402; // BACK_LEFT
				}
		};
		// FRAMEBUFFER_ATTACHMENT_OBJECT_TYPE: NONE has no size to ask for
		if (getFramebufferAttachmentParameteri(DRAW_FRAMEBUFFER, attachment, 0x8CD0) == 0) return 0;
		// FRAMEBUFFER_ATTACHMENT_RED_SIZE to ALPHA_SIZE, DEPTH_SIZE, STENCIL_SIZE follow the same order
		return getFramebufferAttachmentParameteri(DRAW_FRAMEBUFFER, attachment, 0x8212 + (parameter - 0x0D52));
	}

	public inline function getAttribLocation(program:Int, name:String):Int
	{
		final text = Bytes.ofString(name + "\x00");
		return NativeGLAbi.getAttribLocation(program, pointer(text));
	}

	public inline function uniform4fv(location:Int, values:Bytes):Void
	{
		NativeGLAbi.uniform4fv(location, values.length >> 4, pointer(values));
	}

	public function compressedTexImage2DRange(target:Int, level:Int, internalformat:Int, width:Int, height:Int, border:Int,
			imageSize:Int, pixels:Bytes, offset:Int, available:Null<Int>):Void
	{
		final length = compressedUploadLength(pixels, offset, available, imageSize, false, false);
		final source = pixels == null || length == 0 ? null : pointer(pixels, offset);
		if (!NativeGLAbi.compressedTexImage2DRange(target, level, internalformat, width, height, border, imageSize, source, pixels == null ? offset : 0, length))
			throw new haxe.Exception("Could not stage compressed OpenGL pixels.");
	}

	public function compressedTexImage3DRange(target:Int, level:Int, internalformat:Int, width:Int, height:Int, depth:Int,
			border:Int, imageSize:Int, pixels:Bytes, offset:Int, available:Null<Int>):Void
	{
		final length = compressedUploadLength(pixels, offset, available, imageSize, true, false);
		final source = pixels == null || length == 0 ? null : pointer(pixels, offset);
		if (!NativeGLAbi.compressedTexImage3DRange(target, level, internalformat, width, height, depth, border, imageSize, source, pixels == null ? offset : 0, length))
			throw new haxe.Exception("Could not stage compressed OpenGL pixels.");
	}

	public function compressedTexSubImage2DRange(target:Int, level:Int, xoffset:Int, yoffset:Int, width:Int, height:Int,
			format:Int, imageSize:Int, pixels:Bytes, offset:Int, available:Null<Int>):Void
	{
		final length = compressedUploadLength(pixels, offset, available, imageSize, false, width > 0 && height > 0);
		final source = pixels == null || length == 0 ? null : pointer(pixels, offset);
		if (!NativeGLAbi.compressedTexSubImage2DRange(target, level, xoffset, yoffset, width, height, format, imageSize, source, pixels == null ? offset : 0, length))
			throw new haxe.Exception("Could not stage compressed OpenGL pixels.");
	}

	public function compressedTexSubImage3DRange(target:Int, level:Int, xoffset:Int, yoffset:Int, zoffset:Int, width:Int,
			height:Int, depth:Int, format:Int, imageSize:Int, pixels:Bytes, offset:Int, available:Null<Int>):Void
	{
		final length = compressedUploadLength(pixels, offset, available, imageSize, true, width > 0 && height > 0 && depth > 0);
		final source = pixels == null || length == 0 ? null : pointer(pixels, offset);
		if (!NativeGLAbi.compressedTexSubImage3DRange(target, level, xoffset, yoffset, zoffset, width, height, depth, format, imageSize, source, pixels == null ? offset : 0, length))
			throw new haxe.Exception("Could not stage compressed OpenGL pixels.");
	}

	private function compressedUploadLength(pixels:Bytes, offset:Int, available:Null<Int>, imageSize:Int, volume:Bool,
			needsPixels:Bool):Int
	{
		final unpackBuffer = getInteger(0x88EF) != 0; // PIXEL_UNPACK_BUFFER_BINDING
		if (offset < 0 || imageSize < 0) throw haxe.io.Error.OutsideBounds;
		if (pixels == null)
		{
			if (!unpackBuffer && (offset != 0 || needsPixels)) throw haxe.io.Error.OutsideBounds;
			return 0;
		}
		if (unpackBuffer) throw new haxe.Exception("A bound pixel unpack buffer requires a byte offset.");
		final remaining = pixels.length - offset;
		final limit = available != null && available < remaining ? available : remaining;
		if (imageSize > limit) throw haxe.io.Error.OutsideBounds;
		final layout = getInteger(0x0CF2) != 0 || getInteger(0x0CF3) != 0 || getInteger(0x0CF4) != 0 // UNPACK_ROW_LENGTH, SKIP_ROWS, SKIP_PIXELS
			|| volume && (getInteger(0x806D) != 0 || getInteger(0x806E) != 0); // UNPACK_SKIP_IMAGES, UNPACK_IMAGE_HEIGHT
		return layout ? limit : imageSize;
	}

	public inline function compressedTexImage2D(target:Int, level:Int, format:Int, width:Int, height:Int, border:Int, pixels:Bytes):Void
	{
		NativeGLAbi.compressedTexImage2D(target, level, format, width, height, border, pixels.length, pointer(pixels));
	}

	public function getExtension(name:String):Dynamic
	{
		if (!hasExtension(name)) return null;
		return switch (name)
		{
			case "NVX_gpu_memory_info":
				{GPU_MEMORY_INFO_DEDICATED_VIDMEM_NVX: 0x9047, GPU_MEMORY_INFO_CURRENT_AVAILABLE_VIDMEM_NVX: 0x9049};
			case "EXT_bgra", "EXT_texture_format_BGRA8888", "APPLE_texture_format_BGRA8888":
				{BGRA_EXT: 0x80E1};
			case "EXT_texture_compression_s3tc":
				{COMPRESSED_RGB_S3TC_DXT1_EXT: 0x83F0, COMPRESSED_RGBA_S3TC_DXT1_EXT: 0x83F1, COMPRESSED_RGBA_S3TC_DXT3_EXT: 0x83F2,
					COMPRESSED_RGBA_S3TC_DXT5_EXT: 0x83F3};
			case "EXT_texture_filter_anisotropic":
				{TEXTURE_MAX_ANISOTROPY_EXT: 0x84FE, MAX_TEXTURE_MAX_ANISOTROPY_EXT: 0x84FF};
			case "OES_compressed_ETC1_RGB8_texture":
				{ETC1_RGB8_OES: 0x8D64};
			case "IMG_texture_compression_pvrtc":
				{COMPRESSED_RGB_PVRTC_4BPPV1_IMG: 0x8C00, COMPRESSED_RGBA_PVRTC_4BPPV1_IMG: 0x8C02};
			default:
				{};
		};
	}

	public function getExtensionObject(name:String, create:Void->Dynamic):Dynamic
	{
		if (name == null || name.length == 0) return null;
		if (extensionObjects != null && extensionObjects.exists(name)) return extensionObjects.get(name);
		if (!hasExtension(name)) return null;
		final extension = create();
		if (extensionObjects == null) extensionObjects = [];
		extensionObjects.set(name, extension);
		return extension;
	}

	private function hasExtension(name:String):Bool
	{
		if (name == null || name.length == 0) return false;
		return NativeGLAbi.hasExtension(pointer(Bytes.ofString("GL_" + name + "\x00")));
	}

	public function getSupportedExtensions():Array<String>
	{
		final result = [];
		final name = Bytes.alloc(256);
		for (index in 0...getInteger(0x821D))
		{
			final length = NativeGLAbi.getExtensionName(index, pointer(name), name.length);
			if (length == 0) continue;
			final value = name.getString(0, length);
			result.push(StringTools.startsWith(value, "GL_") ? value.substr(3) : value);
		}
		return result;
	}

	public inline function getActiveUniform(program:Int, index:Int):NativeGLActiveInfo
	{
		return getActiveInfo(true, program, index, 0x8B87);
	}

	public inline function getActiveAttrib(program:Int, index:Int):NativeGLActiveInfo
	{
		return getActiveInfo(false, program, index, 0x8B8A);
	}

	private function getActiveInfo(uniform:Bool, program:Int, index:Int, maximumLengthParameter:Int):NativeGLActiveInfo
	{
		final capacity = getProgramParameter(program, maximumLengthParameter);
		if (capacity <= 0) return null;
		final name = Bytes.alloc(capacity);
		final typeAndSize = Bytes.alloc(8);
		final length = NativeGLAbi.getActiveInfo(uniform, program, index, pointer(typeAndSize), pointer(name), capacity);
		return length == 0 ? null : {name: name.getString(0, length), type: typeAndSize.getInt32(0), size: typeAndSize.getInt32(4)};
	}
}

private typedef NativeGLContextAttributes =
{
	var alpha:Bool;
	var depth:Bool;
	var stencil:Bool;
	var antialias:Bool;
	var premultipliedAlpha:Bool;
	var preserveDrawingBuffer:Bool;
}

private typedef NativeGLActiveInfo =
{
	var name:String;
	var type:Int;
	var size:Int;
}

private typedef NativeGLBytes = #if hl hl.Bytes #else cpp.RawPointer<cpp.UInt8> #end;

#if cpp
@:include("openfl_stage3d.h")
#end
@:unreflective
private extern class NativeGLAbi
{
	#if hl @:hlNative("openfl_stage3d", "bufferBinding") #else @:native("openfl_stage3d_bufferBinding") #end
	static function bufferBinding(target:Int):Int;

	#if hl @:hlNative("openfl_stage3d", "mapBufferRange") #else @:native("openfl_stage3d_mapBufferRange") #end
	static function mapBufferRange(target:Int, offset:Int, length:Int, access:Int):NativeGLBytes;

	#if hl @:hlNative("openfl_stage3d", "unmapBuffer") #else @:native("openfl_stage3d_unmapBuffer") #end
	static function unmapBuffer(target:Int):Bool;

	#if hl @:hlNative("openfl_stage3d", "getBufferPointerv") #else @:native("openfl_stage3d_getBufferPointerv") #end
	static function getBufferPointerv(target:Int, pname:Int):NativeGLBytes;

	#if hl @:hlNative("openfl_stage3d", "getBufferParameteriv") #else @:native("openfl_stage3d_getBufferParameteriv") #end
	static function getBufferParameteriv(target:Int, pname:Int, out:NativeGLBytes):Void;

	#if hl @:hlNative("openfl_stage3d", "getBufferParameteri64v") #else @:native("openfl_stage3d_getBufferParameteri64v") #end
	static function getBufferParameteri64v(target:Int, pname:Int, out:NativeGLBytes):Void;

	#if hl @:hlNative("openfl_stage3d", "getBufferSubData") #else @:native("openfl_stage3d_getBufferSubData") #end
	static function getBufferSubData(target:Int, offset:Int, size:Int, data:NativeGLBytes):Void;

	#if hl @:hlNative("openfl_stage3d", "get_buffer_parameter") #else @:native("openfl_stage3d_get_buffer_parameter") #end
	static function get_buffer_parameter(target:Int, parameter:Int):Int;

	#if hl @:hlNative("openfl_stage3d", "detachShader") #else @:native("openfl_stage3d_detachShader") #end
	static function detachShader(program:Int, shader:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "getAttachedShaders") #else @:native("openfl_stage3d_getAttachedShaders") #end
	static function getAttachedShaders(program:Int, capacity:Int, out:NativeGLBytes):Int;

	#if hl @:hlNative("openfl_stage3d", "isBuffer") #else @:native("openfl_stage3d_isBuffer") #end
	static function isBuffer(id:Int):Bool;

	#if hl @:hlNative("openfl_stage3d", "isFramebuffer") #else @:native("openfl_stage3d_isFramebuffer") #end
	static function isFramebuffer(id:Int):Bool;

	#if hl @:hlNative("openfl_stage3d", "isProgram") #else @:native("openfl_stage3d_isProgram") #end
	static function isProgram(id:Int):Bool;

	#if hl @:hlNative("openfl_stage3d", "isRenderbuffer") #else @:native("openfl_stage3d_isRenderbuffer") #end
	static function isRenderbuffer(id:Int):Bool;

	#if hl @:hlNative("openfl_stage3d", "isShader") #else @:native("openfl_stage3d_isShader") #end
	static function isShader(id:Int):Bool;

	#if hl @:hlNative("openfl_stage3d", "isTexture") #else @:native("openfl_stage3d_isTexture") #end
	static function isTexture(id:Int):Bool;

	#if hl @:hlNative("openfl_stage3d", "isVertexArray") #else @:native("openfl_stage3d_isVertexArray") #end
	static function isVertexArray(id:Int):Bool;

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

	#if hl @:hlNative("openfl_stage3d", "texImage2DRange") #else @:native("openfl_stage3d_texImage2DRange") #end
	static function texImage2DRange(target:Int, level:Int, internalformat:Int, width:Int, height:Int, border:Int, format:Int,
			type:Int, pixels:NativeGLBytes, offset:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "texImage3D") #else @:native("openfl_stage3d_texImage3D") #end
	static function texImage3D(target:Int, level:Int, internalformat:Int, width:Int, height:Int, depth:Int, border:Int, format:Int, type:Int, pixels:NativeGLBytes, offset:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "texSubImage2D") #else @:native("openfl_stage3d_texSubImage2D") #end
	static function texSubImage2D(target:Int, level:Int, xoffset:Int, yoffset:Int, width:Int, height:Int, format:Int, type:Int, pixels:NativeGLBytes, offset:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "texSubImage3D") #else @:native("openfl_stage3d_texSubImage3D") #end
	static function texSubImage3D(target:Int, level:Int, xoffset:Int, yoffset:Int, zoffset:Int, width:Int, height:Int, depth:Int, format:Int, type:Int, pixels:NativeGLBytes, offset:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "texImage2D") #else @:native("openfl_stage3d_texImage2D") #end
	static function texImage2D(target:Int, level:Int, internalFormat:Int, width:Int, height:Int, border:Int, format:Int, type:Int, pixels:NativeGLBytes):Void;

	#if hl @:hlNative("openfl_stage3d", "uniformMatrix4fv") #else @:native("openfl_stage3d_uniformMatrix4fv") #end
	static function uniformMatrix4fv(location:Int, count:Int, transpose:Bool, matrices:NativeGLBytes):Void;

	#if hl @:hlNative("openfl_stage3d", "readPixels") #else @:native("openfl_stage3d_readPixels") #end
	static function readPixels(x:Int, y:Int, width:Int, height:Int, format:Int, type:Int, pixels:NativeGLBytes):Void;

	#if hl @:hlNative("openfl_stage3d", "readPixelsRange") #else @:native("openfl_stage3d_readPixelsRange") #end
	static function readPixelsRange(x:Int, y:Int, width:Int, height:Int, format:Int, type:Int, pixels:NativeGLBytes, offset:Int):Void;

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

	#if hl @:hlNative("openfl_stage3d", "uniform1fv") #else @:native("openfl_stage3d_uniform1fv") #end
	static function uniform1fv(location:Int, count:Int, values:NativeGLBytes):Void;

	#if hl @:hlNative("openfl_stage3d", "uniform1iv") #else @:native("openfl_stage3d_uniform1iv") #end
	static function uniform1iv(location:Int, count:Int, values:NativeGLBytes):Void;

	#if hl @:hlNative("openfl_stage3d", "uniform1uiv") #else @:native("openfl_stage3d_uniform1uiv") #end
	static function uniform1uiv(location:Int, count:Int, values:NativeGLBytes):Void;

	#if hl @:hlNative("openfl_stage3d", "uniform2fv") #else @:native("openfl_stage3d_uniform2fv") #end
	static function uniform2fv(location:Int, count:Int, values:NativeGLBytes):Void;

	#if hl @:hlNative("openfl_stage3d", "uniform2iv") #else @:native("openfl_stage3d_uniform2iv") #end
	static function uniform2iv(location:Int, count:Int, values:NativeGLBytes):Void;

	#if hl @:hlNative("openfl_stage3d", "uniform2uiv") #else @:native("openfl_stage3d_uniform2uiv") #end
	static function uniform2uiv(location:Int, count:Int, values:NativeGLBytes):Void;

	#if hl @:hlNative("openfl_stage3d", "uniform3fv") #else @:native("openfl_stage3d_uniform3fv") #end
	static function uniform3fv(location:Int, count:Int, values:NativeGLBytes):Void;

	#if hl @:hlNative("openfl_stage3d", "uniform3iv") #else @:native("openfl_stage3d_uniform3iv") #end
	static function uniform3iv(location:Int, count:Int, values:NativeGLBytes):Void;

	#if hl @:hlNative("openfl_stage3d", "uniform3uiv") #else @:native("openfl_stage3d_uniform3uiv") #end
	static function uniform3uiv(location:Int, count:Int, values:NativeGLBytes):Void;

	#if hl @:hlNative("openfl_stage3d", "uniform4iv") #else @:native("openfl_stage3d_uniform4iv") #end
	static function uniform4iv(location:Int, count:Int, values:NativeGLBytes):Void;

	#if hl @:hlNative("openfl_stage3d", "uniform4uiv") #else @:native("openfl_stage3d_uniform4uiv") #end
	static function uniform4uiv(location:Int, count:Int, values:NativeGLBytes):Void;

	#if hl @:hlNative("openfl_stage3d", "uniformMatrix2fv") #else @:native("openfl_stage3d_uniformMatrix2fv") #end
	static function uniformMatrix2fv(location:Int, count:Int, transpose:Bool, values:NativeGLBytes):Void;

	#if hl @:hlNative("openfl_stage3d", "uniformMatrix2x3fv") #else @:native("openfl_stage3d_uniformMatrix2x3fv") #end
	static function uniformMatrix2x3fv(location:Int, count:Int, transpose:Bool, values:NativeGLBytes):Void;

	#if hl @:hlNative("openfl_stage3d", "uniformMatrix2x4fv") #else @:native("openfl_stage3d_uniformMatrix2x4fv") #end
	static function uniformMatrix2x4fv(location:Int, count:Int, transpose:Bool, values:NativeGLBytes):Void;

	#if hl @:hlNative("openfl_stage3d", "uniformMatrix3fv") #else @:native("openfl_stage3d_uniformMatrix3fv") #end
	static function uniformMatrix3fv(location:Int, count:Int, transpose:Bool, values:NativeGLBytes):Void;

	#if hl @:hlNative("openfl_stage3d", "uniformMatrix3x2fv") #else @:native("openfl_stage3d_uniformMatrix3x2fv") #end
	static function uniformMatrix3x2fv(location:Int, count:Int, transpose:Bool, values:NativeGLBytes):Void;

	#if hl @:hlNative("openfl_stage3d", "uniformMatrix3x4fv") #else @:native("openfl_stage3d_uniformMatrix3x4fv") #end
	static function uniformMatrix3x4fv(location:Int, count:Int, transpose:Bool, values:NativeGLBytes):Void;

	#if hl @:hlNative("openfl_stage3d", "uniformMatrix4x2fv") #else @:native("openfl_stage3d_uniformMatrix4x2fv") #end
	static function uniformMatrix4x2fv(location:Int, count:Int, transpose:Bool, values:NativeGLBytes):Void;

	#if hl @:hlNative("openfl_stage3d", "uniformMatrix4x3fv") #else @:native("openfl_stage3d_uniformMatrix4x3fv") #end
	static function uniformMatrix4x3fv(location:Int, count:Int, transpose:Bool, values:NativeGLBytes):Void;

	#if hl @:hlNative("openfl_stage3d", "uniform1i") #else @:native("openfl_stage3d_uniform1i") #end
	static function uniform1i(location:Int, value:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "uniform4f") #else @:native("openfl_stage3d_uniform4f") #end
	static function uniform4f(location:Int, x:Float, y:Float, z:Float, w:Float):Void;

	#if hl @:hlNative("openfl_stage3d", "uniform1f") #else @:native("openfl_stage3d_uniform1f") #end
	static function uniform1f(location:Int, v0:Float):Void;

	#if hl @:hlNative("openfl_stage3d", "uniform2f") #else @:native("openfl_stage3d_uniform2f") #end
	static function uniform2f(location:Int, v0:Float, v1:Float):Void;

	#if hl @:hlNative("openfl_stage3d", "uniform3f") #else @:native("openfl_stage3d_uniform3f") #end
	static function uniform3f(location:Int, v0:Float, v1:Float, v2:Float):Void;

	#if hl @:hlNative("openfl_stage3d", "uniform2i") #else @:native("openfl_stage3d_uniform2i") #end
	static function uniform2i(location:Int, x:Int, y:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "uniform3i") #else @:native("openfl_stage3d_uniform3i") #end
	static function uniform3i(location:Int, v0:Int, v1:Int, v2:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "uniform4i") #else @:native("openfl_stage3d_uniform4i") #end
	static function uniform4i(location:Int, v0:Int, v1:Int, v2:Int, v3:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "uniform1ui") #else @:native("openfl_stage3d_uniform1ui") #end
	static function uniform1ui(location:Int, v0:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "uniform2ui") #else @:native("openfl_stage3d_uniform2ui") #end
	static function uniform2ui(location:Int, x:Int, y:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "uniform3ui") #else @:native("openfl_stage3d_uniform3ui") #end
	static function uniform3ui(location:Int, v0:Int, v1:Int, v2:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "uniform4ui") #else @:native("openfl_stage3d_uniform4ui") #end
	static function uniform4ui(location:Int, v0:Int, v1:Int, v2:Int, v3:Int):Void;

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

	#if hl @:hlNative("openfl_stage3d", "vertexAttribIPointer") #else @:native("openfl_stage3d_vertexAttribIPointer") #end
	static function vertexAttribIPointer(index:Int, size:Int, type:Int, stride:Int, offset:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "vertexAttribDivisor") #else @:native("openfl_stage3d_vertexAttribDivisor") #end
	static function vertexAttribDivisor(index:Int, divisor:Int):Bool;

	// OpenGL 4.3 vertex attribute binding and desktop polygon mode; each reports whether the context has it
	#if hl @:hlNative("openfl_stage3d", "polygonMode") #else @:native("openfl_stage3d_polygonMode") #end
	static function polygonMode(face:Int, mode:Int):Bool;

	#if hl @:hlNative("openfl_stage3d", "bindVertexBuffer") #else @:native("openfl_stage3d_bindVertexBuffer") #end
	static function bindVertexBuffer(bindingindex:Int, buffer:Int, offset:Float, stride:Int):Bool;

	#if hl @:hlNative("openfl_stage3d", "vertexAttribFormat") #else @:native("openfl_stage3d_vertexAttribFormat") #end
	static function vertexAttribFormat(attribindex:Int, size:Int, type:Int, normalized:Bool, relativeoffset:Int):Bool;

	#if hl @:hlNative("openfl_stage3d", "vertexAttribIFormat") #else @:native("openfl_stage3d_vertexAttribIFormat") #end
	static function vertexAttribIFormat(attribindex:Int, size:Int, type:Int, relativeoffset:Int):Bool;

	#if hl @:hlNative("openfl_stage3d", "vertexAttribLFormat") #else @:native("openfl_stage3d_vertexAttribLFormat") #end
	static function vertexAttribLFormat(attribindex:Int, size:Int, type:Int, relativeoffset:Int):Bool;

	#if hl @:hlNative("openfl_stage3d", "vertexAttribBinding") #else @:native("openfl_stage3d_vertexAttribBinding") #end
	static function vertexAttribBinding(attribindex:Int, bindingindex:Int):Bool;

	#if hl @:hlNative("openfl_stage3d", "vertexBindingDivisor") #else @:native("openfl_stage3d_vertexBindingDivisor") #end
	static function vertexBindingDivisor(bindingindex:Int, divisor:Int):Bool;

	#if hl @:hlNative("openfl_stage3d", "pointSize") #else @:native("openfl_stage3d_pointSize") #end
	static function pointSize(size:Float):Bool;

	#if hl @:hlNative("openfl_stage3d", "copyImageSubData") #else @:native("openfl_stage3d_copyImageSubData") #end
	static function copyImageSubData(args:NativeGLBytes):Bool;

	#if hl @:hlNative("openfl_stage3d", "drawArrays") #else @:native("openfl_stage3d_drawArrays") #end
	static function drawArrays(mode:Int, first:Int, count:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "drawArraysInstanced") #else @:native("openfl_stage3d_drawArraysInstanced") #end
	static function drawArraysInstanced(mode:Int, first:Int, count:Int, instanceCount:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "drawElements") #else @:native("openfl_stage3d_drawElements") #end
	static function drawElements(mode:Int, count:Int, type:Int, offset:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "drawElementsInstanced") #else @:native("openfl_stage3d_drawElementsInstanced") #end
	static function drawElementsInstanced(mode:Int, count:Int, type:Int, offset:Int, instanceCount:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "drawRangeElements") #else @:native("openfl_stage3d_drawRangeElements") #end
	static function drawRangeElements(mode:Int, start:Int, end:Int, count:Int, type:Int, offset:Int):Void;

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

	#if hl @:hlNative("openfl_stage3d", "readBuffer") #else @:native("openfl_stage3d_readBuffer") #end
	static function readBuffer(src:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "clearBufferfi") #else @:native("openfl_stage3d_clearBufferfi") #end
	static function clearBufferfi(buffer:Int, drawbuffer:Int, depth:Float, stencil:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "drawBuffers") #else @:native("openfl_stage3d_drawBuffers") #end
	static function drawBuffers(count:Int, buffers:NativeGLBytes):Void;

	#if hl @:hlNative("openfl_stage3d", "clearBufferfv") #else @:native("openfl_stage3d_clearBufferfv") #end
	static function clearBufferfv(buffer:Int, drawbuffer:Int, value:NativeGLBytes):Void;

	#if hl @:hlNative("openfl_stage3d", "clearBufferiv") #else @:native("openfl_stage3d_clearBufferiv") #end
	static function clearBufferiv(buffer:Int, drawbuffer:Int, value:NativeGLBytes):Void;

	#if hl @:hlNative("openfl_stage3d", "clearBufferuiv") #else @:native("openfl_stage3d_clearBufferuiv") #end
	static function clearBufferuiv(buffer:Int, drawbuffer:Int, value:NativeGLBytes):Void;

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

	#if hl @:hlNative("openfl_stage3d", "vertexAttrib1f") #else @:native("openfl_stage3d_vertexAttrib1f") #end
	static function vertexAttrib1f(index:Int, v0:Float):Void;

	#if hl @:hlNative("openfl_stage3d", "vertexAttrib2f") #else @:native("openfl_stage3d_vertexAttrib2f") #end
	static function vertexAttrib2f(index:Int, v0:Float, v1:Float):Void;

	#if hl @:hlNative("openfl_stage3d", "vertexAttrib3f") #else @:native("openfl_stage3d_vertexAttrib3f") #end
	static function vertexAttrib3f(index:Int, v0:Float, v1:Float, v2:Float):Void;

	#if hl @:hlNative("openfl_stage3d", "vertexAttrib4f") #else @:native("openfl_stage3d_vertexAttrib4f") #end
	static function vertexAttrib4f(index:Int, v0:Float, v1:Float, v2:Float, v3:Float):Void;

	#if hl @:hlNative("openfl_stage3d", "vertexAttribI4i") #else @:native("openfl_stage3d_vertexAttribI4i") #end
	static function vertexAttribI4i(index:Int, v0:Int, v1:Int, v2:Int, v3:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "vertexAttribI4ui") #else @:native("openfl_stage3d_vertexAttribI4ui") #end
	static function vertexAttribI4ui(index:Int, v0:Int, v1:Int, v2:Int, v3:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "getVertexAttribValues") #else @:native("openfl_stage3d_getVertexAttribValues") #end
	static function getVertexAttribValues(index:Int, pname:Int, kind:Int, out:NativeGLBytes):Void;

	#if hl @:hlNative("openfl_stage3d", "getVertexAttribOffset") #else @:native("openfl_stage3d_getVertexAttribOffset") #end
	static function getVertexAttribOffset(index:Int, pname:Int):Int;

	#if hl @:hlNative("openfl_stage3d", "getStateCount") #else @:native("openfl_stage3d_getStateCount") #end
	static function getStateCount(pname:Int, indexed:Bool):Int;

	#if hl @:hlNative("openfl_stage3d", "readState") #else @:native("openfl_stage3d_readState") #end
	static function readState(pname:Int, index:Int, kind:Int, out:NativeGLBytes, capacity:Int):Bool;

	#if hl @:hlNative("openfl_stage3d", "getInteger") #else @:native("openfl_stage3d_getInteger") #end
	static function getInteger(parameter:Int):Int;

	#if hl @:hlNative("openfl_stage3d", "getViewport") #else @:native("openfl_stage3d_getViewport") #end
	static function getViewport(out:NativeGLBytes):Void;

	#if hl @:hlNative("openfl_stage3d", "getBlendColor") #else @:native("openfl_stage3d_getBlendColor") #end
	static function getBlendColor(out:NativeGLBytes):Void;

	#if hl @:hlNative("openfl_stage3d", "clearStencil") #else @:native("openfl_stage3d_clearStencil") #end
	static function clearStencil(stencil:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "colorMask") #else @:native("openfl_stage3d_colorMask") #end
	static function colorMask(red:Bool, green:Bool, blue:Bool, alpha:Bool):Void;

	#if hl @:hlNative("openfl_stage3d", "depthMask") #else @:native("openfl_stage3d_depthMask") #end
	static function depthMask(write:Bool):Void;

	#if hl @:hlNative("openfl_stage3d", "depthFunc") #else @:native("openfl_stage3d_depthFunc") #end
	static function depthFunc(mode:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "scissor") #else @:native("openfl_stage3d_scissor") #end
	static function scissor(x:Int, y:Int, width:Int, height:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "stencilMask") #else @:native("openfl_stage3d_stencilMask") #end
	static function stencilMask(mask:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "stencilFunc") #else @:native("openfl_stage3d_stencilFunc") #end
	static function stencilFunc(mode:Int, reference:Int, mask:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "stencilFuncSeparate") #else @:native("openfl_stage3d_stencilFuncSeparate") #end
	static function stencilFuncSeparate(face:Int, func:Int, ref:Int, mask:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "stencilMaskSeparate") #else @:native("openfl_stage3d_stencilMaskSeparate") #end
	static function stencilMaskSeparate(face:Int, mask:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "stencilOp") #else @:native("openfl_stage3d_stencilOp") #end
	static function stencilOp(fail:Int, zfail:Int, zpass:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "depthRange") #else @:native("openfl_stage3d_depthRange") #end
	static function depthRange(zNear:Float, zFar:Float):Void;

	#if hl @:hlNative("openfl_stage3d", "getDepthClearValue") #else @:native("openfl_stage3d_getDepthClearValue") #end
	static function getDepthClearValue():Float;

	#if hl @:hlNative("openfl_stage3d", "getDepthRange") #else @:native("openfl_stage3d_getDepthRange") #end
	static function getDepthRange(out:NativeGLBytes):Void;

	#if hl @:hlNative("openfl_stage3d", "stencilOpSeparate") #else @:native("openfl_stage3d_stencilOpSeparate") #end
	static function stencilOpSeparate(face:Int, fail:Int, depthFail:Int, pass:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "frontFace") #else @:native("openfl_stage3d_frontFace") #end
	static function frontFace(mode:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "cullFace") #else @:native("openfl_stage3d_cullFace") #end
	static function cullFace(mode:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "blendEquation") #else @:native("openfl_stage3d_blendEquation") #end
	static function blendEquation(mode:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "blendFunc") #else @:native("openfl_stage3d_blendFunc") #end
	static function blendFunc(source:Int, destination:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "blendColor") #else @:native("openfl_stage3d_blendColor") #end
	static function blendColor(red:Float, green:Float, blue:Float, alpha:Float):Void;

	#if hl @:hlNative("openfl_stage3d", "blendEquationSeparate") #else @:native("openfl_stage3d_blendEquationSeparate") #end
	static function blendEquationSeparate(modeRGB:Int, modeAlpha:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "blendFuncSeparate") #else @:native("openfl_stage3d_blendFuncSeparate") #end
	static function blendFuncSeparate(srcRGB:Int, dstRGB:Int, srcAlpha:Int, dstAlpha:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "clearDepth") #else @:native("openfl_stage3d_clearDepth") #end
	static function clearDepth(depth:Float):Void;

	#if hl @:hlNative("openfl_stage3d", "texStorage2D") #else @:native("openfl_stage3d_texStorage2D") #end
	static function texStorage2D(target:Int, level:Int, internalformat:Int, width:Int, height:Int):Bool;

	#if hl @:hlNative("openfl_stage3d", "texStorage3D") #else @:native("openfl_stage3d_texStorage3D") #end
	static function texStorage3D(target:Int, level:Int, internalformat:Int, width:Int, height:Int, depth:Int):Bool;

	#if hl @:hlNative("openfl_stage3d", "copyTexImage2D") #else @:native("openfl_stage3d_copyTexImage2D") #end
	static function copyTexImage2D(target:Int, level:Int, internalformat:Int, x:Int, y:Int, width:Int, height:Int, border:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "copyTexSubImage2D") #else @:native("openfl_stage3d_copyTexSubImage2D") #end
	static function copyTexSubImage2D(target:Int, level:Int, xoffset:Int, yoffset:Int, x:Int, y:Int, width:Int, height:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "copyTexSubImage3D") #else @:native("openfl_stage3d_copyTexSubImage3D") #end
	static function copyTexSubImage3D(target:Int, level:Int, xoffset:Int, yoffset:Int, zoffset:Int, x:Int, y:Int, width:Int, height:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "framebufferTextureLayer") #else @:native("openfl_stage3d_framebufferTextureLayer") #end
	static function framebufferTextureLayer(target:Int, attachment:Int, texture:Int, level:Int, layer:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "getFramebufferAttachmentParameteri") #else @:native("openfl_stage3d_getFramebufferAttachmentParameteri") #end
	static function getFramebufferAttachmentParameteri(target:Int, attachment:Int, pname:Int, value:Int):Int;

	#if hl @:hlNative("openfl_stage3d", "getRenderbufferParameteri") #else @:native("openfl_stage3d_getRenderbufferParameteri") #end
	static function getRenderbufferParameteri(target:Int, pname:Int, value:Int):Int;

	#if hl @:hlNative("openfl_stage3d", "framebufferTexture2D") #else @:native("openfl_stage3d_framebufferTexture2D") #end
	static function framebufferTexture2D(target:Int, attachment:Int, textureTarget:Int, texture:Int, level:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "finish") #else @:native("openfl_stage3d_finish") #end
	static function finish():Void;

	#if hl @:hlNative("openfl_stage3d", "hint") #else @:native("openfl_stage3d_hint") #end
	static function hint(target:Int, mode:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "lineWidth") #else @:native("openfl_stage3d_lineWidth") #end
	static function lineWidth(width:Float):Void;

	#if hl @:hlNative("openfl_stage3d", "pixelStorei") #else @:native("openfl_stage3d_pixelStorei") #end
	static function pixelStorei(pname:Int, param:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "texParameterf") #else @:native("openfl_stage3d_texParameterf") #end
	static function texParameterf(target:Int, pname:Int, param:Float):Void;

	#if hl @:hlNative("openfl_stage3d", "getTexParameterf") #else @:native("openfl_stage3d_getTexParameterf") #end
	static function getTexParameterf(target:Int, pname:Int):Float;

	#if hl @:hlNative("openfl_stage3d", "create_query") #else @:native("openfl_stage3d_create_query") #end
	static function createQuery():Int;

	#if hl @:hlNative("openfl_stage3d", "delete_query") #else @:native("openfl_stage3d_delete_query") #end
	static function deleteQuery(query:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "isQuery") #else @:native("openfl_stage3d_isQuery") #end
	static function isQuery(query:Int):Bool;

	#if hl @:hlNative("openfl_stage3d", "beginQuery") #else @:native("openfl_stage3d_beginQuery") #end
	static function beginQuery(target:Int, query:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "endQuery") #else @:native("openfl_stage3d_endQuery") #end
	static function endQuery(target:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "getQueryi") #else @:native("openfl_stage3d_getQueryi") #end
	static function getQueryi(target:Int, pname:Int, value:Int):Int;

	#if hl @:hlNative("openfl_stage3d", "getQueryObjectui") #else @:native("openfl_stage3d_getQueryObjectui") #end
	static function getQueryObjectui(query:Int, pname:Int, value:Int, queryBufferSupported:Bool):Int;

	#if hl @:hlNative("openfl_stage3d", "create_sampler") #else @:native("openfl_stage3d_create_sampler") #end
	static function createSampler():Int;

	#if hl @:hlNative("openfl_stage3d", "delete_sampler") #else @:native("openfl_stage3d_delete_sampler") #end
	static function deleteSampler(sampler:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "isSampler") #else @:native("openfl_stage3d_isSampler") #end
	static function isSampler(sampler:Int):Bool;

	#if hl @:hlNative("openfl_stage3d", "bindSampler") #else @:native("openfl_stage3d_bindSampler") #end
	static function bindSampler(unit:Int, sampler:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "samplerParameterf") #else @:native("openfl_stage3d_samplerParameterf") #end
	static function samplerParameterf(sampler:Int, pname:Int, param:Float):Void;

	#if hl @:hlNative("openfl_stage3d", "samplerParameteri") #else @:native("openfl_stage3d_samplerParameteri") #end
	static function samplerParameteri(sampler:Int, pname:Int, param:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "getSamplerParameterf") #else @:native("openfl_stage3d_getSamplerParameterf") #end
	static function getSamplerParameterf(sampler:Int, pname:Int):Float;

	#if hl @:hlNative("openfl_stage3d", "getSamplerParameteri") #else @:native("openfl_stage3d_getSamplerParameteri") #end
	static function getSamplerParameteri(sampler:Int, pname:Int):Int;

	#if hl @:hlNative("openfl_stage3d", "getSamplerParameterfv") #else @:native("openfl_stage3d_getSamplerParameterfv") #end
	static function getSamplerParameterfv(sampler:Int, pname:Int, out:NativeGLBytes):Void;

	#if hl @:hlNative("openfl_stage3d", "getSamplerParameteriv") #else @:native("openfl_stage3d_getSamplerParameteriv") #end
	static function getSamplerParameteriv(sampler:Int, pname:Int, out:NativeGLBytes):Void;

	#if hl @:hlNative("openfl_stage3d", "getTexParameteri") #else @:native("openfl_stage3d_getTexParameteri") #end
	static function getTexParameteri(target:Int, pname:Int):Int;

	#if hl @:hlNative("openfl_stage3d", "flush") #else @:native("openfl_stage3d_flush") #end
	static function flush():Void;

	#if hl @:hlNative("openfl_stage3d", "uniform4fv") #else @:native("openfl_stage3d_uniform4fv") #end
	static function uniform4fv(location:Int, count:Int, values:NativeGLBytes):Void;

	#if hl @:hlNative("openfl_stage3d", "getAttribLocation") #else @:native("openfl_stage3d_getAttribLocation") #end
	static function getAttribLocation(program:Int, name:NativeGLBytes):Int;

	#if hl @:hlNative("openfl_stage3d", "get_shader_source_log") #else @:native("openfl_stage3d_get_shader_source_log") #end
	static function get_shader_source_log(shader:Int, out:NativeGLBytes, capacity:Int):Int;

	#if hl @:hlNative("openfl_stage3d", "getShaderPrecisionFormat") #else @:native("openfl_stage3d_getShaderPrecisionFormat") #end
	static function getShaderPrecisionFormat(shadertype:Int, precisiontype:Int, out:NativeGLBytes):Bool;

	#if hl @:hlNative("openfl_stage3d", "createTransformFeedback") #else @:native("openfl_stage3d_createTransformFeedback") #end
	static function createTransformFeedback():Int;

	#if hl @:hlNative("openfl_stage3d", "deleteTransformFeedback") #else @:native("openfl_stage3d_deleteTransformFeedback") #end
	static function deleteTransformFeedback(id:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "isTransformFeedback") #else @:native("openfl_stage3d_isTransformFeedback") #end
	static function isTransformFeedback(id:Int):Bool;

	#if hl @:hlNative("openfl_stage3d", "bindTransformFeedback") #else @:native("openfl_stage3d_bindTransformFeedback") #end
	static function bindTransformFeedback(target:Int, id:Int):Bool;

	#if hl @:hlNative("openfl_stage3d", "beginTransformFeedback") #else @:native("openfl_stage3d_beginTransformFeedback") #end
	static function beginTransformFeedback(primitiveMode:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "endTransformFeedback") #else @:native("openfl_stage3d_endTransformFeedback") #end
	static function endTransformFeedback():Void;

	#if hl @:hlNative("openfl_stage3d", "pauseTransformFeedback") #else @:native("openfl_stage3d_pauseTransformFeedback") #end
	static function pauseTransformFeedback():Bool;

	#if hl @:hlNative("openfl_stage3d", "resumeTransformFeedback") #else @:native("openfl_stage3d_resumeTransformFeedback") #end
	static function resumeTransformFeedback():Bool;

	#if hl @:hlNative("openfl_stage3d", "bindBufferBase") #else @:native("openfl_stage3d_bindBufferBase") #end
	static function bindBufferBase(target:Int, index:Int, buffer:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "bindBufferRange") #else @:native("openfl_stage3d_bindBufferRange") #end
	static function bindBufferRange(target:Int, index:Int, buffer:Int, offset:Int, size:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "copyBufferSubData") #else @:native("openfl_stage3d_copyBufferSubData") #end
	static function copyBufferSubData(readTarget:Int, writeTarget:Int, readOffset:Int, writeOffset:Int, size:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "transformFeedbackVaryings") #else @:native("openfl_stage3d_transformFeedbackVaryings") #end
	static function transformFeedbackVaryings(program:Int, count:Int, names:NativeGLBytes, length:Int, bufferMode:Int):Bool;

	#if hl @:hlNative("openfl_stage3d", "getTransformFeedbackVarying") #else @:native("openfl_stage3d_getTransformFeedbackVarying") #end
	static function getTransformFeedbackVarying(program:Int, index:Int, typeAndSize:NativeGLBytes, name:NativeGLBytes, capacity:Int):Int;

	#if hl @:hlNative("openfl_stage3d", "getUniformIndices") #else @:native("openfl_stage3d_getUniformIndices") #end
	static function getUniformIndices(program:Int, count:Int, data:NativeGLBytes, length:Int, out:NativeGLBytes):Bool;

	#if hl @:hlNative("openfl_stage3d", "getActiveUniformsiv") #else @:native("openfl_stage3d_getActiveUniformsiv") #end
	static function getActiveUniformsiv(program:Int, count:Int, ids:NativeGLBytes, pname:Int, out:NativeGLBytes):Bool;

	#if hl @:hlNative("openfl_stage3d", "getUniformType") #else @:native("openfl_stage3d_getUniformType") #end
	static function getUniformType(program:Int, location:Int):Int;

	#if hl @:hlNative("openfl_stage3d", "readUniform") #else @:native("openfl_stage3d_readUniform") #end
	static function readUniform(program:Int, location:Int, kind:Int, count:Int, out:NativeGLBytes):Void;

	#if hl @:hlNative("openfl_stage3d", "getProgramBinary") #else @:native("openfl_stage3d_getProgramBinary") #end
	static function getProgramBinary(program:Int, format:Int, out:NativeGLBytes, capacity:Int):Int;

	#if hl @:hlNative("openfl_stage3d", "programBinary") #else @:native("openfl_stage3d_programBinary") #end
	static function programBinary(program:Int, format:Int, binary:NativeGLBytes, length:Int):Bool;

	#if hl @:hlNative("openfl_stage3d", "programParameteri") #else @:native("openfl_stage3d_programParameteri") #end
	static function programParameteri(program:Int, pname:Int, value:Int):Bool;

	#if hl @:hlNative("openfl_stage3d", "shaderBinary") #else @:native("openfl_stage3d_shaderBinary") #end
	static function shaderBinary(count:Int, shaders:NativeGLBytes, format:Int, binary:NativeGLBytes, length:Int):Bool;

	#if hl @:hlNative("openfl_stage3d", "getUniformBlockCount") #else @:native("openfl_stage3d_getUniformBlockCount") #end
	static function getUniformBlockCount(program:Int, block:Int, pname:Int):Int;

	#if hl @:hlNative("openfl_stage3d", "readUniformBlock") #else @:native("openfl_stage3d_readUniformBlock") #end
	static function readUniformBlock(program:Int, block:Int, pname:Int, out:NativeGLBytes, capacity:Int):Bool;

	#if hl @:hlNative("openfl_stage3d", "getActiveUniformBlockName") #else @:native("openfl_stage3d_getActiveUniformBlockName") #end
	static function getActiveUniformBlockName(program:Int, block:Int, out:NativeGLBytes, capacity:Int):Int;

	#if hl @:hlNative("openfl_stage3d", "uniformBlockBinding") #else @:native("openfl_stage3d_uniformBlockBinding") #end
	static function uniformBlockBinding(program:Int, block:Int, binding:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "getUniformBlockIndex") #else @:native("openfl_stage3d_getUniformBlockIndex") #end
	static function getUniformBlockIndex(program:Int, name:NativeGLBytes):Int;

	#if hl @:hlNative("openfl_stage3d", "fenceSync") #else @:native("openfl_stage3d_fenceSync") #end
	static function fenceSync(condition:Int, flags:Int):NativeGLSyncAddress;

	#if hl @:hlNative("openfl_stage3d", "deleteSync") #else @:native("openfl_stage3d_deleteSync") #end
	static function deleteSync(sync:NativeGLSyncAddress):Void;

	#if hl @:hlNative("openfl_stage3d", "isSync") #else @:native("openfl_stage3d_isSync") #end
	static function isSync(sync:NativeGLSyncAddress):Bool;

	#if hl @:hlNative("openfl_stage3d", "clientWaitSync") #else @:native("openfl_stage3d_clientWaitSync") #end
	static function clientWaitSync(sync:NativeGLSyncAddress, flags:Int, timeoutHigh:Int, timeoutLow:Int):Int;

	#if hl @:hlNative("openfl_stage3d", "waitSync") #else @:native("openfl_stage3d_waitSync") #end
	static function waitSync(sync:NativeGLSyncAddress, flags:Int, timeoutHigh:Int, timeoutLow:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "getStringi") #else @:native("openfl_stage3d_getStringi") #end
	static function getStringi(name:Int, index:Int, out:NativeGLBytes, capacity:Int):Int;

	#if hl @:hlNative("openfl_stage3d", "getFragDataLocation") #else @:native("openfl_stage3d_getFragDataLocation") #end
	static function getFragDataLocation(program:Int, name:NativeGLBytes):Int;

	#if hl @:hlNative("openfl_stage3d", "getContextCapabilities") #else @:native("openfl_stage3d_getContextCapabilities") #end
	static function getContextCapabilities():Int;

	#if hl @:hlNative("openfl_stage3d", "compressedTexImage2DRange") #else @:native("openfl_stage3d_compressedTexImage2DRange") #end
	static function compressedTexImage2DRange(target:Int, level:Int, internalformat:Int, width:Int, height:Int, border:Int,
			imageSize:Int, pixels:NativeGLBytes, offset:Int, length:Int):Bool;

	#if hl @:hlNative("openfl_stage3d", "compressedTexImage3DRange") #else @:native("openfl_stage3d_compressedTexImage3DRange") #end
	static function compressedTexImage3DRange(target:Int, level:Int, internalformat:Int, width:Int, height:Int, depth:Int,
			border:Int, imageSize:Int, pixels:NativeGLBytes, offset:Int, length:Int):Bool;

	#if hl @:hlNative("openfl_stage3d", "compressedTexSubImage2DRange") #else @:native("openfl_stage3d_compressedTexSubImage2DRange") #end
	static function compressedTexSubImage2DRange(target:Int, level:Int, xoffset:Int, yoffset:Int, width:Int, height:Int,
			format:Int, imageSize:Int, pixels:NativeGLBytes, offset:Int, length:Int):Bool;

	#if hl @:hlNative("openfl_stage3d", "compressedTexSubImage3DRange") #else @:native("openfl_stage3d_compressedTexSubImage3DRange") #end
	static function compressedTexSubImage3DRange(target:Int, level:Int, xoffset:Int, yoffset:Int, zoffset:Int, width:Int,
			height:Int, depth:Int, format:Int, imageSize:Int, pixels:NativeGLBytes, offset:Int, length:Int):Bool;

	#if hl @:hlNative("openfl_stage3d", "getTexParameterVector") #else @:native("openfl_stage3d_getTexParameterVector") #end
	static function getTexParameterVector(target:Int, pname:Int, asFloat:Bool, out:NativeGLBytes):Void;

	#if hl @:hlNative("openfl_stage3d", "invalidateFramebuffer") #else @:native("openfl_stage3d_invalidateFramebuffer") #end
	static function invalidateFramebuffer(target:Int, count:Int, attachments:NativeGLBytes):Void;

	#if hl @:hlNative("openfl_stage3d", "invalidateSubFramebuffer") #else @:native("openfl_stage3d_invalidateSubFramebuffer") #end
	static function invalidateSubFramebuffer(target:Int, count:Int, attachments:NativeGLBytes, x:Int, y:Int, width:Int, height:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "getInternalformativ") #else @:native("openfl_stage3d_getInternalformativ") #end
	static function getInternalformativ(target:Int, internalformat:Int, pname:Int, count:Int, out:NativeGLBytes):Bool;

	#if hl @:hlNative("openfl_stage3d", "getSyncParameteri") #else @:native("openfl_stage3d_getSyncParameteri") #end
	static function getSyncParameteri(sync:NativeGLSyncAddress, pname:Int, value:Int):Int;

	#if hl @:hlNative("openfl_stage3d", "getShaderiv") #else @:native("openfl_stage3d_getShaderiv") #end
	static function getShaderiv(shader:Int, pname:Int, out:NativeGLBytes):Void;

	#if hl @:hlNative("openfl_stage3d", "getProgramiv") #else @:native("openfl_stage3d_getProgramiv") #end
	static function getProgramiv(program:Int, pname:Int, out:NativeGLBytes):Void;

	#if hl @:hlNative("openfl_stage3d", "validateProgram") #else @:native("openfl_stage3d_validateProgram") #end
	static function validateProgram(program:Int):Void;

	#if hl @:hlNative("openfl_stage3d", "polygonOffset") #else @:native("openfl_stage3d_polygonOffset") #end
	static function polygonOffset(factor:Float, units:Float):Void;

	#if hl @:hlNative("openfl_stage3d", "sampleCoverage") #else @:native("openfl_stage3d_sampleCoverage") #end
	static function sampleCoverage(value:Float, invert:Bool):Void;

	#if hl @:hlNative("openfl_stage3d", "releaseShaderCompiler") #else @:native("openfl_stage3d_releaseShaderCompiler") #end
	static function releaseShaderCompiler():Void;

	#if hl @:hlNative("openfl_stage3d", "getString") #else @:native("openfl_stage3d_getString") #end
	static function getString(parameter:Int, out:NativeGLBytes, capacity:Int):Int;

	#if hl @:hlNative("openfl_stage3d", "getExtensionName") #else @:native("openfl_stage3d_getExtensionName") #end
	static function getExtensionName(index:Int, out:NativeGLBytes, capacity:Int):Int;

	#if hl @:hlNative("openfl_stage3d", "getMaxViewportDimensions") #else @:native("openfl_stage3d_getMaxViewportDimensions") #end
	static function getMaxViewportDimensions(out:NativeGLBytes):Void;

	#if hl @:hlNative("openfl_stage3d", "hasExtension") #else @:native("openfl_stage3d_hasExtension") #end
	static function hasExtension(name:NativeGLBytes):Bool;

	#if hl @:hlNative("openfl_stage3d", "getActiveInfo") #else @:native("openfl_stage3d_getActiveInfo") #end
	static function getActiveInfo(uniform:Bool, program:Int, index:Int, typeAndSize:NativeGLBytes, name:NativeGLBytes, capacity:Int):Int;

	#if hl @:hlNative("openfl_stage3d", "compressedTexImage2D") #else @:native("openfl_stage3d_compressedTexImage2D") #end
	static function compressedTexImage2D(target:Int, level:Int, format:Int, width:Int, height:Int, border:Int, length:Int, pixels:NativeGLBytes):Void;

}
#end
