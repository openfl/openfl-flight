package openfl.display;

#if !flash
#if openfl_flight_web
import flight.esm.Effects as FlightEffects;
import flight.esm.types.effects_contract.Types.Effect as RenderEffect;
#end
#if !(flight >= "0.6.0" && (hl || cpp))
import haxe.crypto.Md5;
#end
import openfl.display3D.Context3D;
import openfl.display3D.Program3D;
import openfl.utils.ByteArray;
#if openfl_flight_native_host
import openfl.display._internal.FlightDesktopTiles;
import openfl.geom.Matrix;
#end
#if openfl_flight_native_host
import openfl.display._internal.FlightDesktopGraphics;
#end

#if !openfl_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
@:access(openfl.display.ShaderInput)
@:access(openfl.display.ShaderParameter)
#if openfl_flight_native_host
@:access(openfl.display.BitmapData)
#end
#if (openfl_flight_web || openfl_flight_native_host)
@:autoBuild(openfl.utils._internal.ShaderMacro.build())
#end
class Shader
{
	public var byteCode(null, default):ByteArray;
	public var data(get, set):ShaderData;
	public var glFragmentSource(get, set):String;
	@SuppressWarnings("checkstyle:Dynamic") public var glProgram(default, null):Dynamic;
	public var glVertexSource(get, set):String;
	public var precisionHint:ShaderPrecision;
	public var program:Program3D;

	@:noCompletion private var __alpha:ShaderParameter<Float>;
	@:noCompletion private var __bitmap:ShaderInput<BitmapData>;
	@:noCompletion private var __colorMultiplier:ShaderParameter<Float>;
	@:noCompletion private var __colorOffset:ShaderParameter<Float>;
	@:noCompletion private var __context:Context3D;
	@:noCompletion private var __data:ShaderData;
	#if openfl_flight_native_host
	// The ids of this shader's sources, registered natively once per source (0 until then)
	private var __desktopPaintSources:Int = 0;
	private var __desktopTileSources:Int = 0;
	#end
	#if openfl_flight_web
	// This shader's paint sources for Flight's web canvas, converted once per source (null until then)
	@:noCompletion private var __webPaintVertex:String;
	@:noCompletion private var __webPaintFragment:String;
	@:noCompletion private var __webTileVertex:String;
	@:noCompletion private var __webTileFragment:String;
	#end
	#if !(flight >= "0.6.0" && (hl || cpp))
	@:noCompletion private var __flightEffect:RenderEffect;
	@:noCompletion private var __flightShaderKey:String;
	#end
	@:noCompletion private var __glFragmentSource:String;
	@:noCompletion private var __glSourceDirty:Bool;
	@:noCompletion private var __glVertexSource:String;
	@:noCompletion private var __hasColorTransform:ShaderParameter<Bool>;
	@:noCompletion private var __inputBitmapData:Array<ShaderInput<BitmapData>>;
	@:noCompletion private var __isGenerated:Bool;
	@:noCompletion private var __matrix:ShaderParameter<Float>;
	@:noCompletion private var __numPasses:Int;
	@:noCompletion private var __paramBool:Array<ShaderParameter<Bool>>;
	@:noCompletion private var __paramFloat:Array<ShaderParameter<Float>>;
	@:noCompletion private var __paramInt:Array<ShaderParameter<Int>>;
	@:noCompletion private var __position:ShaderParameter<Float>;
	@:noCompletion private var __textureCoord:ShaderParameter<Float>;
	@:noCompletion private var __texture:ShaderInput<BitmapData>;
	@:noCompletion private var __textureSize:ShaderParameter<Float>;

	public function new(code:ByteArray = null)
	{
		byteCode = code;
		precisionHint = FULL;
		__data = new ShaderData(code);
		__glSourceDirty = true;
		__inputBitmapData = [];
		__paramBool = [];
		__paramFloat = [];
		__paramInt = [];
		__numPasses = 1;
	}

	#if openfl_flight_native_host
	@:noCompletion private static function __init__():Void
	{
		FlightDesktopGraphics.shaderPaint = (owner, shader, matrix) -> {
			final inverse = matrix == null ? new Matrix() : matrix.clone();
			inverse.invert();
			shader.__attachDesktopShader(owner.node, inverse);
		};
		FlightDesktopGraphics.copyShaderPaint = (source, target) -> FlightDesktopTiles.copyShapeShader(source.node, target.node);
		FlightDesktopGraphics.clearShaderPaint = owner -> FlightDesktopTiles.setShader(owner.node, null, null);
	}
	#end

	#if openfl_flight_native_host
	@:noCompletion private function __attachDesktopShader(node:flight.FlightNode, ?paintInverse:Matrix):Void
	{
		if (__glFragmentSource == null)
		{
			FlightDesktopTiles.setShader(node, null, null);
			return;
		}
		__init();
		final tile = paintInverse == null;
		final inputs = tile ? __getFlightTileInputs() : __inputBitmapData;
		final sources = if (tile)
		{
			if (__desktopTileSources == 0)
				__desktopTileSources = FlightDesktopTiles.encodeShaderSources(__glFragmentSource, __glVertexSource, true, __getFlightUniformNames(),
					[for (input in inputs) input.name]);
			__desktopTileSources;
		}
		else
		{
			if (__desktopPaintSources == 0)
				__desktopPaintSources = FlightDesktopTiles.encodeShaderSources(__glFragmentSource, __glVertexSource, false, __getFlightUniformNames(),
					[for (input in inputs) input.name]);
			__desktopPaintSources;
		}
		if (sources == 0) FlightDesktopTiles.setShader(node, null, null);
		else FlightDesktopTiles.setShaderValues(node, sources, __desktopValues, __encodeDesktopValues(paintInverse));
		for (index in (tile ? 1 : 0)...inputs.length)
		{
			final input = inputs[index];
			if (input.input != null) FlightDesktopTiles.setShaderInput(node, index, input.input.__flightBitmap, input.filter == LINEAR);
		}
	}
	#end

	#if openfl_flight_native_host
	// The uniform names `__encodeDesktopValues` writes values for, in order (as __getFlightUniforms visits them)
	@:noCompletion private function __getFlightUniformNames():Array<String>
	{
		final names = [];
		for (parameter in __paramBool) names.push(parameter.name == null ? "" : parameter.name);
		for (parameter in __paramFloat) names.push(parameter.name == null ? "" : parameter.name);
		for (parameter in __paramInt) names.push(parameter.name == null ? "" : parameter.name);
		return names;
	}

	// Writes this draw's values into __desktopValues as setShaderValues reads them, and returns their count: HaxeFlixel
	// sets a shader on every quad batch, so the values go as numbers rather than JSON
	@:noCompletion private function __encodeDesktopValues(paintInverse:Matrix):Int
	{
		var count = 0;
		inline function write(value:Float):Void
		{
			if ((count + 1) * 8 > __desktopValues.length)
			{
				final grown = haxe.io.Bytes.alloc(__desktopValues.length * 2);
				grown.blit(0, __desktopValues, 0, count * 8);
				__desktopValues = grown;
			}
			__desktopValues.setDouble(count * 8, value);
			count++;
		}
		if (paintInverse == null) write(0);
		else
		{
			write(1);
			write(paintInverse.a);
			write(paintInverse.b);
			write(paintInverse.c);
			write(paintInverse.d);
			write(paintInverse.tx);
			write(paintInverse.ty);
		}
		for (parameter in __paramBool)
		{
			final value = parameter.name == null ? null : parameter.value;
			write(value == null ? 0 : value.length);
			if (value != null) for (item in value) write(item ? 1 : 0);
		}
		for (parameter in __paramFloat)
		{
			final value = parameter.name == null ? null : parameter.value;
			write(value == null ? 0 : value.length);
			if (value != null) for (item in value) write(item);
		}
		for (parameter in __paramInt)
		{
			final value = parameter.name == null ? null : parameter.value;
			write(value == null ? 0 : value.length);
			if (value != null) for (item in value) write(item);
		}
		return count;
	}

	@:noCompletion private static var __desktopValues:haxe.io.Bytes = haxe.io.Bytes.alloc(1024);
	#end

	@:noCompletion private function __clearUseArray():Void
	{
		for (parameter in __paramBool) parameter.__useArray = false;
		for (parameter in __paramFloat) parameter.__useArray = false;
		for (parameter in __paramInt) parameter.__useArray = false;
	}

	@:noCompletion private function __disable():Void {}
	@:noCompletion private function __disableGL():Void {}
	@:noCompletion private function __enable():Void {}
	@:noCompletion private function __enableGL():Void {}

	#if !(flight >= "0.6.0" && (hl || cpp))
	@:noCompletion private function __getFlightEffect():RenderEffect
	{
		__init();
		__syncFlightEffect();
		return __flightEffect;
	}
	#end

	@:noCompletion private function __init():Void
	{
		if (__data == null) __data = new ShaderData(null);

		if (__glFragmentSource != null && (program == null || __glSourceDirty))
		{
			__initGL();
		}
	}

	@:noCompletion private function __initGL():Void
	{
		if (__glSourceDirty || __paramBool == null)
		{
			__glSourceDirty = false;
			program = null;
			glProgram = null;
			#if openfl_flight_native_host
			__desktopPaintSources = 0;
			__desktopTileSources = 0;
			#end
			#if openfl_flight_web
			__webPaintVertex = null;
			__webPaintFragment = null;
			__webTileVertex = null;
			__webTileFragment = null;
			#end

			__inputBitmapData = [];
			__texture = null;
			__bitmap = null;
			__paramBool = [];
			__paramFloat = [];
			__paramInt = [];

			__processGLData(__glVertexSource, "attribute");
			__processGLData(__glVertexSource, "uniform");
			__processGLData(__glFragmentSource, "uniform");
		}

		#if !(flight >= "0.6.0" && (hl || cpp))
		__syncFlightEffect();
		#end
	}

	@:noCompletion private static function __stripGLComments(source:String):String
	{
		// As OpenFL 9.6.0 and the GLSL preprocessor: each comment becomes a space, so that words like
		// "uniform" or "attribute" inside a comment are not parsed as declarations
		return source == null ? null : ~/\/\*[\s\S]*?\*\/|\/\/[^\n]*/g.replace(source, " ");
	}

	@:noCompletion private function __processGLData(source:String, storageType:String):Void
	{
		if (source == null) return;
		source = __stripGLComments(source);

		var lastMatch = 0;
		var regex = storageType == "uniform"
			? ~/uniform ([A-Za-z0-9]+) ([A-Za-z0-9_]+)/
			: ~/attribute ([A-Za-z0-9]+) ([A-Za-z0-9_]+)/;

		while (regex.matchSub(source, lastMatch))
		{
			var position = regex.matchedPos();
			lastMatch = position.pos + position.len;
			var type = regex.matched(1);
			var name = regex.matched(2);
			if (StringTools.startsWith(name, "gl_")) continue;

			var isUniform = storageType == "uniform";
			if (StringTools.startsWith(type, "sampler"))
			{
				if (Lambda.exists(__inputBitmapData, input -> input.name == name)) continue;
				var input = new ShaderInput<BitmapData>();
				input.name = name;
				input.__isUniform = isUniform;
				__inputBitmapData.push(input);

				switch (name)
				{
					case "openfl_Texture": __texture = input;
					case "bitmap": __bitmap = input;
					default:
				}

				Reflect.setField(__data, name, input);
				if (__isGenerated) Reflect.setField(this, name, input);
			}
			else if (!Reflect.hasField(__data, name) || Reflect.field(__data, name) == null)
			{
				var parameterType:ShaderParameterType = switch (type)
				{
					case "bool": BOOL;
					case "double", "float": FLOAT;
					case "int", "uint": INT;
					case "bvec2": BOOL2;
					case "bvec3": BOOL3;
					case "bvec4": BOOL4;
					case "ivec2", "uvec2": INT2;
					case "ivec3", "uvec3": INT3;
					case "ivec4", "uvec4": INT4;
					case "vec2", "dvec2": FLOAT2;
					case "vec3", "dvec3": FLOAT3;
					case "vec4", "dvec4": FLOAT4;
					case "mat2", "mat2x2": MATRIX2X2;
					case "mat2x3": MATRIX2X3;
					case "mat2x4": MATRIX2X4;
					case "mat3x2": MATRIX3X2;
					case "mat3", "mat3x3": MATRIX3X3;
					case "mat3x4": MATRIX3X4;
					case "mat4x2": MATRIX4X2;
					case "mat4x3": MATRIX4X3;
					case "mat4", "mat4x4": MATRIX4X4;
					default: null;
				};

				var length = switch (parameterType)
				{
					case BOOL2, INT2, FLOAT2: 2;
					case BOOL3, INT3, FLOAT3: 3;
					case BOOL4, INT4, FLOAT4, MATRIX2X2: 4;
					case MATRIX3X3: 9;
					case MATRIX4X4: 16;
					default: 1;
				};
				var arrayLength = switch (parameterType)
				{
					case MATRIX2X2: 2;
					case MATRIX3X3: 3;
					case MATRIX4X4: 4;
					default: 1;
				};

				switch (parameterType)
				{
					case BOOL, BOOL2, BOOL3, BOOL4:
						var parameter = new ShaderParameter<Bool>();
						parameter.name = name;
						parameter.type = parameterType;
						parameter.__arrayLength = arrayLength;
						parameter.__isUniform = isUniform;
						parameter.__length = length;
						parameter.__isBool = true;
						__paramBool.push(parameter);
						if (name == "openfl_HasColorTransform") __hasColorTransform = parameter;
						Reflect.setField(__data, name, parameter);
						if (__isGenerated) Reflect.setField(this, name, parameter);

					case INT, INT2, INT3, INT4:
						var parameter = new ShaderParameter<Int>();
						parameter.name = name;
						parameter.type = parameterType;
						parameter.__arrayLength = arrayLength;
						parameter.__isUniform = isUniform;
						parameter.__length = length;
						parameter.__isInt = true;
						__paramInt.push(parameter);
						Reflect.setField(__data, name, parameter);
						if (__isGenerated) Reflect.setField(this, name, parameter);

					default:
						var parameter = new ShaderParameter<Float>();
						parameter.name = name;
						parameter.type = parameterType;
						parameter.__arrayLength = arrayLength;
						parameter.__isUniform = isUniform;
						parameter.__length = length;
						parameter.__isFloat = true;
						__paramFloat.push(parameter);
						if (StringTools.startsWith(name, "openfl_"))
						{
							switch (name)
							{
								case "openfl_Alpha": __alpha = parameter;
								case "openfl_ColorMultiplier": __colorMultiplier = parameter;
								case "openfl_ColorOffset": __colorOffset = parameter;
								case "openfl_Matrix": __matrix = parameter;
								case "openfl_Position": __position = parameter;
								case "openfl_TextureCoord": __textureCoord = parameter;
								case "openfl_TextureSize": __textureSize = parameter;
								default:
							}
						}
						Reflect.setField(__data, name, parameter);
						if (__isGenerated) Reflect.setField(this, name, parameter);
				}
			}
		}
	}

	#if !(flight >= "0.6.0" && (hl || cpp))
	@:noCompletion private function __syncFlightEffect():Void
	{
		if (__glFragmentSource == null)
		{
			__flightEffect = null;
			__flightShaderKey = null;
			return;
		}

		__flightShaderKey = "openfl.shader." + Md5.encode((__glVertexSource == null ? "" : __glVertexSource) + "\u0000" + __glFragmentSource);
		var uniforms = __getFlightUniforms();
		var options:Dynamic = uniforms == null ? {shaderKey: __flightShaderKey} : {shaderKey: __flightShaderKey, uniforms: uniforms};
		__flightEffect = cast FlightEffects.createCustomShaderEffect(cast options);
	}
	#end

	#if (openfl_flight_web || openfl_flight_native_host)
	@:noCompletion private function __getFlightTileInputs():Array<ShaderInput<BitmapData>>
	{
		if (__texture == null || __inputBitmapData[0] == __texture) return __inputBitmapData;
		final inputs = [__texture];
		for (input in __inputBitmapData)
			if (input != __texture) inputs.push(input);
		return inputs;
	}
	#end

	@:noCompletion private function __getFlightUniforms():Dynamic
	{
		var uniforms:Dynamic = {};
		var hasUniforms = false;
		for (parameter in __paramBool)
		{
			if (__setFlightUniformBool(uniforms, parameter.name, parameter.value)) hasUniforms = true;
		}
		for (parameter in __paramFloat)
		{
			if (__setFlightUniformFloat(uniforms, parameter.name, parameter.value)) hasUniforms = true;
		}
		for (parameter in __paramInt)
		{
			if (__setFlightUniformInt(uniforms, parameter.name, parameter.value)) hasUniforms = true;
		}

		return hasUniforms ? uniforms : null;
	}

	@:noCompletion private function __setFlightUniformBool(uniforms:Dynamic, name:String, value:Array<Bool>):Bool
	{
		if (name == null || value == null || value.length == 0) return false;
		var converted:Array<Float> = [];
		for (item in value) converted.push(item ? 1 : 0);
		Reflect.setField(uniforms, name, converted.length == 1 ? converted[0] : converted);
		return true;
	}

	@:noCompletion private function __setFlightUniformFloat(uniforms:Dynamic, name:String, value:Array<Float>):Bool
	{
		if (name == null || value == null || value.length == 0) return false;
		if (value.length == 1)
		{
			Reflect.setField(uniforms, name, value[0]);
		}
		else
		{
			Reflect.setField(uniforms, name, value);
		}
		return true;
	}

	@:noCompletion private function __setFlightUniformInt(uniforms:Dynamic, name:String, value:Array<Int>):Bool
	{
		if (name == null || value == null || value.length == 0) return false;
		var converted:Array<Float> = [];
		for (item in value) converted.push(item);
		Reflect.setField(uniforms, name, converted.length == 1 ? converted[0] : converted);
		return true;
	}

	@:noCompletion private function __update():Void {}
	@:noCompletion private function __updateFromBuffer(shaderBuffer:Dynamic, bufferOffset:Int):Void {}
	@:noCompletion private function __updateGL():Void {}
	@:noCompletion private function __updateGLFromBuffer(shaderBuffer:Dynamic, bufferOffset:Int):Void {}

	@:noCompletion private function get_data():ShaderData
	{
		if (__glSourceDirty || __data == null) __init();
		return __data;
	}

	@:noCompletion private function set_data(value:ShaderData):ShaderData
	{
		return __data = value;
	}

	@:noCompletion private function get_glFragmentSource():String
	{
		return __glFragmentSource;
	}

	@:noCompletion private function set_glFragmentSource(value:String):String
	{
		if (value != __glFragmentSource)
		{
			__glSourceDirty = true;
			#if openfl_flight_web
			__webPaintVertex = null;
			__webPaintFragment = null;
			__webTileVertex = null;
			__webTileFragment = null;
			#end
		}
		return __glFragmentSource = value;
	}

	@:noCompletion private function get_glVertexSource():String
	{
		return __glVertexSource;
	}

	@:noCompletion private function set_glVertexSource(value:String):String
	{
		if (value != __glVertexSource)
		{
			__glSourceDirty = true;
			#if openfl_flight_web
			__webPaintVertex = null;
			__webPaintFragment = null;
			__webTileVertex = null;
			__webTileFragment = null;
			#end
		}
		return __glVertexSource = value;
	}
}
#else
typedef Shader = flash.display.Shader;
#end
