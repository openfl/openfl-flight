package openfl.display3D;

#if !flash
import openfl.utils.ByteArray;
#if ((!lime_flight && lime) || (js && html5) || openfl_flight_native_host)
import openfl.display3D._internal.Stage3DGL;
import openfl.display3D._internal.Stage3DGL.GLProgram;
import openfl.display3D._internal.Stage3DGL.GLUniformLocation;
import openfl.display._internal.SamplerState;
import openfl.display3D._internal.AGALConverter;
import openfl.display3D._internal.AGALProgramBindings;
import openfl.display3D._internal.AGALProgramBindings.AGALSamplerUniform;
#end
#if (openfl_flight_desktop_stage3d_wgpu_program && openfl_flight_stage3d_wgpu_preview)
import openfl.display3D._internal.Stage3DWgpuProgram;
import openfl.display3D._internal.Stage3DWgpuProgram.Stage3DWgpuLinkedProgram;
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
	#if (openfl_flight_desktop_stage3d_wgpu_program && openfl_flight_stage3d_wgpu_preview)
	private var __wgpuProgram:Stage3DWgpuLinkedProgram;
	#end
	#if ((!lime_flight && lime) || (js && html5) || openfl_flight_native_host)
	@:noCompletion private var __glProgram:GLProgram;
	private var __bindings:AGALProgramBindings;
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
		#if (openfl_flight_desktop_stage3d_wgpu_program && openfl_flight_stage3d_wgpu_preview)
		__wgpuProgram?.close();
		__wgpuProgram = null;
		#end
		#if ((!lime_flight && lime) || (js && html5) || openfl_flight_native_host)
		if (__glProgram != null && __context.gl != null) __context.__activeGL().deleteProgram(__glProgram);
		__glProgram = null;
		__context.__forgetResource(this);
		__bindings = null;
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
		#if (openfl_flight_desktop_stage3d_wgpu_glsl && openfl_flight_stage3d_wgpu_preview)
		if (__format == GLSL && __wgpuProgram != null) return __wgpuProgram.attributeIndex(name);
		#end
		#if ((!lime_flight && lime) || (js && html5) || openfl_flight_native_host)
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
		#if (openfl_flight_desktop_stage3d_wgpu_glsl && openfl_flight_stage3d_wgpu_preview)
		if (__format == GLSL && __wgpuProgram != null) return __wgpuProgram.constantIndex(name);
		#end
		#if ((!lime_flight && lime) || (js && html5) || openfl_flight_native_host)
		if (__format == GLSL && __glslConstants.exists(name)) return cast __glslConstants[name];
		#end
		return -1;
	}

	public function upload(vertexProgram:ByteArray, fragmentProgram:ByteArray):Void
	{
		#if (openfl_flight_desktop_stage3d_wgpu_program && openfl_flight_stage3d_wgpu_preview)
		if (__format == AGAL && __context.__wgpu != null)
		{
			final source = Stage3DWgpuProgram.fromAGAL(vertexProgram, fragmentProgram);
			final next = new Stage3DWgpuLinkedProgram(__context.__wgpu.frame, source);
			__wgpuProgram?.close();
			__wgpuProgram = next;
			__context.__ownResource(this, dispose);
			return;
		}
		#end
		#if ((!lime_flight && lime) || (js && html5) || openfl_flight_native_host)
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
		#if (openfl_flight_desktop_stage3d_wgpu_glsl && openfl_flight_stage3d_wgpu_preview)
		if (__format == GLSL && __context.__wgpu != null)
		{
			if (__wgpuProgram != null && __glslVertexSource == vertexSource && __glslFragmentSource == fragmentSource) return;
			final source = Stage3DWgpuProgram.fromSources(vertexSource, fragmentSource);
			final next = new Stage3DWgpuLinkedProgram(__context.__wgpu.frame, source, true);
			__wgpuProgram?.close();
			__wgpuProgram = next;
			__glslVertexSource = vertexSource;
			__glslFragmentSource = fragmentSource;
			__context.__ownResource(this, dispose);
			return;
		}
		#end
		#if ((!lime_flight && lime) || (js && html5) || openfl_flight_native_host)
		if (__format != GLSL || __context.gl == null) return;
		if (__glProgram != null && __glslVertexSource == vertexSource && __glslFragmentSource == fragmentSource) return;
		__link(__glslWithPrecision(vertexSource), __glslWithPrecision(fragmentSource));
		__glslVertexSource = vertexSource;
		__glslFragmentSource = fragmentSource;
		__collectGLSLBindings();
		#end
	}
	#if ((!lime_flight && lime) || (js && html5) || openfl_flight_native_host)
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
		// WebGL returns a null location for a declared uniform eliminated by the linker.
		final uniformDeclaration = ~/\buniform\s+(?:(?:lowp|mediump|highp)\s+)?(\w+)\s+(\w+)/;
		for (source in [__glslVertexSource, __glslFragmentSource])
		{
			var offset = 0;
			while (uniformDeclaration.matchSub(source, offset))
			{
				final match = uniformDeclaration.matchedPos();
				offset = match.pos + match.len;
				final type = uniformDeclaration.matched(1);
				final name = uniformDeclaration.matched(2);
				if (StringTools.startsWith(type, "sampler"))
					__glslConstants.remove(name);
				else if (!StringTools.startsWith(name, "gl_") && !__glslConstants.exists(name))
					__glslConstants[name] = gl.getUniformLocation(__glProgram, name);
			}
		}
	}

	private function __link(vertexSource:String, fragmentSource:String):Void
	{
		var program = Stage3DGL.linkProgram(__context.__activeGL(), vertexSource, fragmentSource, __format == AGAL);
		dispose();
		__glProgram = program;
		__context.__ownResource(this, dispose);
		if (__format == AGAL)
		{
			__bindings = new AGALProgramBindings(__context.gl, program);
			__samplerUniforms = __bindings.samplers;
		}
	}

	private function __flushRegisters(vertexRegisters:Array<Null<Float>>, fragmentRegisters:Array<Null<Float>>):Void
	{
		if (__bindings != null) __bindings.flush(__context.gl, vertexRegisters, fragmentRegisters);
	}
	#end

}
#else
typedef Program3D = flash.display3D.Program3D;
#end
