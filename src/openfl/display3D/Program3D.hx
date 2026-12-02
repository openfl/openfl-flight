package openfl.display3D;

#if !flash
import openfl.utils.ByteArray;
#if (lime || (js && html5))
import openfl.display3D._internal.Stage3DGL.GLContext;
import openfl.display3D._internal.Stage3DGL.GLProgram;
import openfl.display3D._internal.Stage3DGL.GLShader;
import openfl.display3D._internal.Stage3DGL.GLUniformLocation;
import openfl.display3D._internal.Stage3DGL.Float32Array;
import openfl.display._internal.SamplerState;
import openfl.display3D._internal.AGALConverter;
import openfl.errors.Error;
#end

/** Represents a vertex/fragment shader pair owned by a Context3D. **/
#if !openfl_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
@:access(openfl.display3D.Context3D)
@:final class Program3D
{
	@:noCompletion private var __context:Context3D;
	@:noCompletion private var __format:Context3DProgramFormat;
	#if (lime || (js && html5))
	@:noCompletion private var __glProgram:GLProgram;
	private var __registerUniforms:Array<AGALRegisterUniform> = [];
	private var __samplerStates:Array<SamplerState> = [];
	private var __samplerUniforms:Array<AGALSamplerUniform> = [];
	private var __glslVertexSource:String;
	private var __glslFragmentSource:String;
	private var __glslAttributes:Map<String, Int> = new Map();
	private var __glslConstants:Map<String, GLUniformLocation> = new Map();
	#end

	@:noCompletion private function new(context3D:Context3D, format:Context3DProgramFormat)
	{
		__context = context3D;
		__format = format;
	}

	public function dispose():Void
	{
		#if (lime || (js && html5))
		if (__glProgram != null && __context.gl != null) __context.__activeGL().deleteProgram(__glProgram);
		__glProgram = null;
		__registerUniforms = [];
		__samplerUniforms = [];
		__samplerStates = [];
		__glslVertexSource = null;
		__glslFragmentSource = null;
		__glslAttributes.clear();
		__glslConstants.clear();
		#end
	}

	public function getAttributeIndex(name:String):Int
	{
		if (__format == AGAL && StringTools.startsWith(name, "va"))
		{
			return Std.parseInt(name.substring(2));
		}
		#if (lime || (js && html5))
		if (__format == GLSL && __glslAttributes.exists(name)) return __glslAttributes[name];
		#end
		return -1;
	}

	public function getConstantIndex(name:String):Int
	{
		if (__format == AGAL && (StringTools.startsWith(name, "vc") || StringTools.startsWith(name, "fc")))
		{
			return Std.parseInt(name.substring(2));
		}
		#if (lime || (js && html5))
		if (__format == GLSL && __glslConstants.exists(name)) return cast __glslConstants[name];
		#end
		return -1;
	}

	public function upload(vertexProgram:ByteArray, fragmentProgram:ByteArray):Void
	{
		#if (lime || (js && html5))
		if (__format != AGAL || __context.gl == null) return;
		var limitedProfile = __context.__limitedGLProfile;
		var samplerStates = [];
		__link(AGALConverter.convertToGLSL(vertexProgram, null, limitedProfile),
			AGALConverter.convertToGLSL(fragmentProgram, samplerStates, limitedProfile));
		__samplerStates = samplerStates;
		#end
	}

	public function uploadSources(vertexSource:String, fragmentSource:String):Void
	{
		#if (lime || (js && html5))
		if (__format != GLSL || __context.gl == null) return;
		if (__glProgram != null && __glslVertexSource == vertexSource && __glslFragmentSource == fragmentSource) return;
		__link(__glslWithPrecision(vertexSource), __glslWithPrecision(fragmentSource));
		__glslVertexSource = vertexSource;
		__glslFragmentSource = fragmentSource;
		__collectGLSLBindings();
		#end
	}
	#if (lime || (js && html5))
	private static function __glslWithPrecision(source:String):String
	{
		var precision = "#ifdef GL_ES\n#ifdef GL_FRAGMENT_PRECISION_HIGH\nprecision highp float;\n#else\nprecision mediump float;\n#endif\n#endif\n";
		var version = ~/^\s*#version[^\r\n]*\r?\n/;
		if (!version.match(source)) return precision + source;
		var offset = version.matchedPos().len;
		return source.substring(0, offset) + precision + source.substring(offset);
	}

	private function __collectGLSLBindings():Void
	{
		var gl = __context.gl;
		var attributes:Int = gl.getProgramParameter(__glProgram, gl.ACTIVE_ATTRIBUTES);
		for (index in 0...attributes)
		{
			var attribute = gl.getActiveAttrib(__glProgram, index);
			if (attribute != null) __glslAttributes[attribute.name] = gl.getAttribLocation(__glProgram, attribute.name);
		}
		var uniforms:Int = gl.getProgramParameter(__glProgram, gl.ACTIVE_UNIFORMS);
		for (index in 0...uniforms)
		{
			var uniform = gl.getActiveUniform(__glProgram, index);
			if (uniform == null || uniform.type == gl.SAMPLER_2D || uniform.type == gl.SAMPLER_CUBE) continue;
			var uniformName:String = uniform.name;
			var bracket = uniformName.indexOf("[");
			var name = bracket < 0 ? uniformName : uniformName.substring(0, bracket);
			__glslConstants[name] = gl.getUniformLocation(__glProgram, uniformName);
		}
	}

	private function __compile(type:Int, source:String):GLShader
	{
		var gl = __context.gl;
		var shader = gl.createShader(type);
		if (shader == null) throw new Error("Unable to create shader");
		gl.shaderSource(shader, source);
		gl.compileShader(shader);
		if (gl.getShaderParameter(shader, gl.COMPILE_STATUS) == 0)
		{
			var message = gl.getShaderInfoLog(shader);
			gl.deleteShader(shader);
			throw new Error("Error compiling shader: " + message);
		}
		return shader;
	}

	private function __link(vertexSource:String, fragmentSource:String):Void
	{
		var gl = __context.__activeGL();
		var vertex:GLShader = null;
		var fragment:GLShader = null;
		var program:GLProgram = null;
		try
		{
			vertex = __compile(gl.VERTEX_SHADER, vertexSource);
			fragment = __compile(gl.FRAGMENT_SHADER, fragmentSource);
			program = gl.createProgram();
			if (program == null) throw new Error("Unable to create shader program");
			if (__format == AGAL)
			{
				var attributes:Int = gl.getParameter(gl.MAX_VERTEX_ATTRIBS);
				for (index in 0...attributes) gl.bindAttribLocation(program, index, "va" + index);
			}
			gl.attachShader(program, vertex);
			gl.attachShader(program, fragment);
			gl.linkProgram(program);
			if (gl.getProgramParameter(program, gl.LINK_STATUS) == 0)
				throw new Error("Error linking program: " + gl.getProgramInfoLog(program));
		}
		catch (error:Dynamic)
		{
			if (program != null) gl.deleteProgram(program);
			if (vertex != null) gl.deleteShader(vertex);
			if (fragment != null) gl.deleteShader(fragment);
			throw error;
		}

		gl.deleteShader(vertex);
		gl.deleteShader(fragment);
		dispose();
		__glProgram = program;
		if (__format == AGAL) __collectRegisters();
	}

	private function __collectRegisters():Void
	{
		var gl = __context.gl;
		var count:Int = gl.getProgramParameter(__glProgram, gl.ACTIVE_UNIFORMS);
		var registerName = ~/^([vf])c([0-9]+)(\[0\])?$/;
		var samplerName = ~/^sampler([0-9]+)$/;
		for (index in 0...count)
		{
			var uniform = gl.getActiveUniform(__glProgram, index);
			if (uniform == null) continue;
			if (samplerName.match(uniform.name))
			{
				__samplerUniforms.push({
					slot: Std.parseInt(samplerName.matched(1)),
					target: uniform.type == gl.SAMPLER_CUBE ? gl.TEXTURE_CUBE_MAP : gl.TEXTURE_2D,
					location: gl.getUniformLocation(__glProgram, uniform.name),
					alpha: gl.getUniformLocation(__glProgram, uniform.name + "_alpha"),
					alphaEnabled: gl.getUniformLocation(__glProgram, uniform.name + "_alphaEnabled")
				});
				continue;
			}
			if (!registerName.match(uniform.name)) continue;
			var matrix = uniform.type == gl.FLOAT_MAT4;
			var size = uniform.size * (matrix ? 16 : 4);
			__registerUniforms.push(new AGALRegisterUniform(gl.getUniformLocation(__glProgram, uniform.name),
				registerName.matched(1) == "v", Std.parseInt(registerName.matched(2)) * 4, matrix, size));
		}
	}

	private function __flushRegisters(vertexRegisters:Array<Null<Float>>, fragmentRegisters:Array<Null<Float>>):Void
	{
		for (uniform in __registerUniforms)
			uniform.flush(__context.gl, uniform.vertex ? vertexRegisters : fragmentRegisters);
	}
	#end

}
#if (lime || (js && html5))
private typedef AGALSamplerUniform =
{
	var slot:Int;
	var target:Int;
	var location:GLUniformLocation;
	var alpha:GLUniformLocation;
	var alphaEnabled:GLUniformLocation;
}

private class AGALRegisterUniform
{
	public final vertex:Bool;
	private final location:GLUniformLocation;
	private final offset:Int;
	private final matrix:Bool;
	private final values:Float32Array;

	public function new(location:GLUniformLocation, vertex:Bool, offset:Int, matrix:Bool, size:Int)
	{
		this.location = location;
		this.vertex = vertex;
		this.offset = offset;
		this.matrix = matrix;
		values = new Float32Array(size);
	}

	public function flush(gl:GLContext, registers:Array<Null<Float>>):Void
	{
		for (index in 0...values.length)
		{
			var value = registers[offset + index];
			values[index] = value == null ? 0 : value;
		}
		if (matrix) gl.uniformMatrix4fv(location, false, values);
		else gl.uniform4fv(location, values);
	}
}
#end
#else
typedef Program3D = flash.display3D.Program3D;
#end
