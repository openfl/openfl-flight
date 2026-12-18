package openfl.display3D._internal;

#if (openfl_flight_desktop_filters || openfl_flight_desktop_tiles)
import openfl.display._internal.FlightWgpuShaderSource;
import openfl.display._internal.FlightWgpuShaderSource.FlightWgpuDisplaySource;
import openfl.display._internal.SamplerState;
import openfl.utils.ByteArray;
#if openfl_flight_desktop_stage3d_wgpu
import flight.WgpuRenderState;
import haxe.io.Bytes;
#if (openfl_flight_desktop_stage3d_wgpu_program && openfl_flight_stage3d_wgpu_preview)
import openfl.display._internal.FlightDesktopFrame;
#end

typedef Stage3DWgpuIndexedBatch =
{
	final width:Int;
	final height:Int;
	final attributes:Array<Int>;
	final vertices:Array<Float>;
	final indices:Array<Int>;
	final images:Array<{width:Int, height:Int, pixels:Array<Int>}>;
	final draws:Array<{vertex:Dynamic, fragment:Dynamic}>;
}
#end

private typedef Stage3DWgpuSource =
{
	> FlightWgpuDisplaySource,
	final attributes:Array<Int>;
	final samplerStates:Array<SamplerState>;
}

#if openfl_flight_desktop_stage3d_wgpu_glsl
private typedef Stage3DShaderReflection =
{
	final attributes:Array<{name:String, location:Int}>;
	final constants:Array<String>;
	final matrices:Array<Int>;
}
#end

/** Lowers Stage3D shaders for a WGPU pipeline. **/
@:noCompletion
class Stage3DWgpuProgram
{
	public static function fromAGAL(vertex:ByteArray, fragment:ByteArray):Stage3DWgpuSource
	{
		// Desktop GLSL, which modernize then rewrites for WGSL translation.
		@:privateAccess AGALConverter.limitedProfile = false;
		final vertexSource = modernize(AGALConverter.convertToGLSL(vertex, null), true);
		final samplerStates = new Array<SamplerState>();
		final fragmentSource = modernize(AGALConverter.convertToGLSL(fragment, samplerStates), false);
		final attributes = new Array<Int>();
		final translated = FlightWgpuShaderSource.display(vertexSource, fragmentSource, name -> {
			final register = ~/^va([0-9]+)$/;
			if (!register.match(name)) throw new openfl.errors.IllegalOperationError('Invalid AGAL attribute $name');
			final index = Std.parseInt(register.matched(1));
			attributes.push(index);
			return index;
		}, #if openfl_flight_desktop_stage3d_wgpu_texture_levels true #else false #end);
		return {
			vertex: translated.vertex, fragment: translated.fragment, textures: translated.textures, cubeTextures: translated.cubeTextures,
			attributes: attributes, samplerStates: samplerStates
		};
	}

	#if openfl_flight_desktop_stage3d_wgpu_glsl
	public static function fromSources(vertex:String, fragment:String):Stage3DWgpuSource
	{
		final translated = FlightWgpuShaderSource.authoredStage3D(vertex, fragment);
		return {
			vertex: translated.vertex, fragment: translated.fragment, textures: translated.textures, cubeTextures: translated.cubeTextures,
			attributes: [], samplerStates: []
		};
	}
	#end

	#if openfl_flight_desktop_stage3d_wgpu
	public static function drawIndexed(state:WgpuRenderState, program:FlightWgpuDisplaySource, batch:Stage3DWgpuIndexedBatch):Bytes
	{
		if (program.textures.length != batch.images.length) throw new openfl.errors.IllegalOperationError("Missing texture bindings");
		final commands = Bytes.ofString(haxe.Json.stringify({
			vertex: program.vertex, fragment: program.fragment,
			width: batch.width, height: batch.height, attributes: batch.attributes, vertices: batch.vertices,
			indices: batch.indices, images: batch.images, draws: batch.draws
		}));
		final output = Bytes.alloc(batch.width * batch.height * 4);
		final inputs = commands.getData();
		final result = output.getData();
		#if hl
		final rendered = Stage3DWgpuAbi.drawIndexed(state, inputs.bytes, commands.length, result.bytes, output.length);
		#else
		final inputPointer = cpp.Pointer.arrayElem(inputs, 0).constRaw;
		final outputPointer = cpp.Pointer.arrayElem(result, 0).raw;
		final rendered = Stage3DWgpuAbi.drawIndexed(state, inputPointer, commands.length, outputPointer, output.length);
		#end
		if (!rendered) throw new openfl.errors.IllegalOperationError("Unable to submit the WGPU indexed draws.");
		return output;
	}
	#end

	private static function modernize(source:String, vertex:Bool):String
	{
		source = ~/\battribute\b/g.replace(source, "in");
		source = ~/\bvarying\b/g.replace(source, vertex ? "out" : "in");
		source = ~/\b(texture2D|textureCube)\s*\(/g.replace(source, "texture(");
		if (vertex) return source;
		source = ~/\bgl_FragColor\b/g.replace(source, "stage3DColor");
		return ~/\bvoid main\s*\(/.replace(source, "out vec4 stage3DColor;\nvoid main(");
	}
}

#if (openfl_flight_desktop_stage3d_wgpu_program && openfl_flight_stage3d_wgpu_preview)
#if (openfl_flight_stage3d_wgpu_stock && (hl || cpp))
private typedef StageProgramHandle = openfl.display3D._internal.Stage3DWgpuStock.StockProgram;
private typedef Stage3DWgpuProgramAbi = openfl.display3D._internal.Stage3DWgpuStock.StockProgramAbi;
#else
#if hl
private typedef StageProgramHandle = hl.Bytes;
#else
private typedef StageProgramHandle = cpp.Star<cpp.Void>;
#end
private typedef Stage3DWgpuProgramAbi = Stage3DWgpuAbi;
#end

/** Owns the two compiled modules for an uploaded Stage3D program. **/
@:noCompletion
@:access(openfl.display._internal.FlightDesktopFrame)
class Stage3DWgpuLinkedProgram
{
	@:allow(openfl.display3D._internal.Stage3DWgpuDraw) private var handle:StageProgramHandle;
	public final attributes:Array<Int>;
	public final textures:Array<{slot:Int, cube:Bool, companion:Bool}>;
	public final samplerStates:Array<SamplerState>;
	#if openfl_flight_desktop_stage3d_wgpu_glsl
	private final attributeNames:Map<String, Int> = [];
	private final constants:Array<String>;
	private final matrices:Array<Int>;
	public final shaderValues:Array<Null<Float>>;
	#end

	public function new(frame:FlightDesktopFrame, source:Stage3DWgpuSource #if openfl_flight_desktop_stage3d_wgpu_glsl, authored:Bool = false #end)
	{
		samplerStates = source.samplerStates;
		final sampler = ~/^sampler([0-9]+)(_alpha)?$/;
		textures = [for (name in source.textures) {
			#if openfl_flight_desktop_stage3d_wgpu_glsl
			if (authored) {slot: 0, cube: source.cubeTextures.contains(name), companion: false};
			else
			#end
			{
				if (!sampler.match(name)) throw new openfl.errors.IllegalOperationError('Unsupported Winit Stage3D sampler $name');
				{slot: Std.parseInt(sampler.matched(1)), cube: source.cubeTextures.contains(name), companion: StringTools.endsWith(name, "_alpha")};
			}
		}];
		final vertex = Bytes.ofString(source.vertex);
		final fragment = Bytes.ofString(source.fragment);
		final vertexData = vertex.getData();
		final fragmentData = fragment.getData();
		final vertexPointer = #if hl vertexData.bytes #else cpp.Pointer.arrayElem(vertexData, 0).constRaw #end;
		final fragmentPointer = #if hl fragmentData.bytes #else cpp.Pointer.arrayElem(fragmentData, 0).constRaw #end;
		#if openfl_flight_desktop_stage3d_wgpu_glsl
		if (authored)
			handle = Stage3DWgpuAbi.createGLSLProgram(frame.state, vertexPointer, vertex.length, fragmentPointer, fragment.length);
		else
		#end
			handle = Stage3DWgpuProgramAbi.createProgram(frame.state, vertexPointer, vertex.length, fragmentPointer, fragment.length);
		if (handle == null) throw new openfl.errors.IllegalOperationError("Unable to link the WGPU Stage3D program.");
		#if openfl_flight_desktop_stage3d_wgpu_glsl
		var locations = source.attributes;
		var reflectedConstants = [];
		var reflectedMatrices = [];
		shaderValues = authored ? [] : null;
		if (authored)
		{
			try
			{
				final length = Stage3DWgpuAbi.reflectProgram(handle, null, 0);
				if (length <= 0) throw new openfl.errors.IllegalOperationError("Unable to reflect the WGPU Stage3D program.");
				final bytes = Bytes.alloc(length);
				final data = bytes.getData();
				final output = #if hl data.bytes #else cpp.Pointer.arrayElem(data, 0).raw #end;
				Stage3DWgpuAbi.reflectProgram(handle, output, length);
				final reflection:Stage3DShaderReflection = haxe.Json.parse(bytes.toString());
				for (entry in reflection.attributes) attributeNames[entry.name] = entry.location;
				locations = [for (entry in reflection.attributes) entry.location];
				reflectedConstants = reflection.constants;
				reflectedMatrices = reflection.matrices;
			}
			catch (error:Dynamic)
			{
				close();
				throw error;
			}
		}
		attributes = locations;
		constants = reflectedConstants;
		matrices = reflectedMatrices;
		#else
		attributes = source.attributes;
		#end
	}

	#if openfl_flight_desktop_stage3d_wgpu_glsl
	public function attributeIndex(name:String):Int return attributeNames[name] ?? -1;
	public function constantIndex(name:String):Int return constants.indexOf(name);

	public function setMatrix(location:Int, source:openfl.Vector<Float>, transposed:Bool):Void
	{
		if (!matrices.contains(location)) return;
		for (index in 0...16)
			shaderValues[location * 16 + index] = source[transposed ? (index % 4) * 4 + (index >> 2) : index];
	}
	#end

	public function close():Void
	{
		if (handle == null) return;
		Stage3DWgpuProgramAbi.destroyProgram(handle);
		handle = null;
	}
}
#end

#if openfl_flight_desktop_stage3d_wgpu
#if cpp
@:include("openfl_desktop_stage3d_wgpu.h")
#end
private extern class Stage3DWgpuAbi
{
	#if (openfl_flight_desktop_stage3d_wgpu_program && openfl_flight_stage3d_wgpu_preview && !(openfl_flight_stage3d_wgpu_stock && (hl || cpp)))
	#if hl
	@:hlNative("flight", "openfl_desktop_stage3d_wgpu_program_create")
	static function createProgram(state:WgpuRenderState, vertex:hl.Bytes, vertexLength:Int, fragment:hl.Bytes, fragmentLength:Int):StageProgramHandle;
	@:hlNative("flight", "openfl_desktop_stage3d_wgpu_program_destroy")
	#else
	@:native("openfl_desktop_stage3d_wgpu_program_create")
	static function createProgram(state:WgpuRenderState, vertex:cpp.RawConstPointer<cpp.UInt8>, vertexLength:Int,
		fragment:cpp.RawConstPointer<cpp.UInt8>, fragmentLength:Int):StageProgramHandle;
	@:native("openfl_desktop_stage3d_wgpu_program_destroy")
	#end
	static function destroyProgram(program:StageProgramHandle):Void;

	#if openfl_flight_desktop_stage3d_wgpu_glsl
	#if hl
	@:hlNative("flight", "openfl_desktop_stage3d_wgpu_program_create_glsl")
	static function createGLSLProgram(state:WgpuRenderState, vertex:hl.Bytes, vertexLength:Int, fragment:hl.Bytes, fragmentLength:Int):StageProgramHandle;
	@:hlNative("flight", "openfl_desktop_stage3d_wgpu_program_reflect")
	static function reflectProgram(program:StageProgramHandle, output:hl.Bytes, length:Int):Int;
	#else
	@:native("openfl_desktop_stage3d_wgpu_program_create_glsl")
	static function createGLSLProgram(state:WgpuRenderState, vertex:cpp.RawConstPointer<cpp.UInt8>, vertexLength:Int,
		fragment:cpp.RawConstPointer<cpp.UInt8>, fragmentLength:Int):StageProgramHandle;
	@:native("openfl_desktop_stage3d_wgpu_program_reflect")
	static function reflectProgram(program:StageProgramHandle, output:cpp.RawPointer<cpp.UInt8>, length:Int):Int;
	#end
	#end
	#end

	#if hl
	@:hlNative("flight", "openfl_desktop_stage3d_wgpu_draw")
	static function drawIndexed(state:WgpuRenderState, commands:hl.Bytes, length:Int, output:hl.Bytes, outputLength:Int):Bool;
	#else
	@:native("openfl_desktop_stage3d_wgpu_draw")
	static function drawIndexed(state:WgpuRenderState, commands:cpp.RawConstPointer<cpp.UInt8>, length:Int,
		output:cpp.RawPointer<cpp.UInt8>, outputLength:Int):Bool;
	#end
}
#end
#end
