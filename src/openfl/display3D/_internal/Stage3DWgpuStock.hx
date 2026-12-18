package openfl.display3D._internal;

#if (openfl_flight_stage3d_wgpu_stock && (hl || cpp))
import flight.WgpuRenderState;
import openfl.display._internal.FlightRaw;
import openfl.display._internal.FlightRaw.ConstData;
import openfl.display._internal.FlightRaw.MutableData;
import openfl.display._internal.FlightRaw.Ptr;
import haxe.Int64;
import haxe.io.Bytes;
import openfl.display._internal.FlightDesktopFrame.FlightDesktopRenderPassHandle;

private typedef ShaderModule = openfl.display._internal.FlightRaw.WgpuShaderModule;
private typedef Buffer = openfl.display._internal.FlightRaw.WgpuBuffer;
private typedef BindGroupLayout = openfl.display._internal.FlightRaw.WgpuBindGroupLayout;
private typedef BindGroupLayoutDescriptor = openfl.display._internal.FlightRaw.WgpuBindGroupLayoutDescriptor;
private typedef BindGroup = openfl.display._internal.FlightRaw.WgpuBindGroup;
private typedef BindGroupDescriptor = openfl.display._internal.FlightRaw.WgpuBindGroupDescriptor;
private typedef Sampler = openfl.display._internal.FlightRaw.WgpuSampler;
private typedef TextureView = openfl.display._internal.FlightRaw.WgpuTextureView;
private typedef Pipeline = openfl.display._internal.FlightRaw.WgpuRenderPipeline;
private typedef PipelineDescriptor = openfl.display._internal.FlightRaw.WgpuRenderPipelineDescriptor;
private typedef CustomDraw = openfl.display._internal.FlightRaw.WgpuCustomDrawHandle;

/**
	Development lane (`-D openfl_flight_stage3d_wgpu_stock`, HashLink): Stage3D on WGPU through
	stock Flight C functions called from Haxe. AGAL becomes GLSL through the carried converter, GLSL
	becomes WGSL through Flight's `flight_translate_glsl_to_wgsl`, and draws run as Flight custom
	draws with caller buffers, textures, samplers, bind groups and pipelines.

	Each layer draws into a caller-owned Flight target (a colour attachment, or a Stage3D texture when
	rendering to it, plus a depth-stencil attachment) with full blend factors, colour write masks and
	stencil tests, and reads back through `flight_read_wgpu_texture`. Features with no stock path are
	listed in `agents/flight-stage3d-stock.md` with what this path does instead.
**/
@:noCompletion
#if cpp @:cppInclude("flight_ffi.h") #end
class Stage3DWgpuStock
{
	/** Counters for the measurement probe: Stage3D draws, Flight custom draws, passes and pipelines. **/
	public static var draws = 0;
	public static var customDraws = 0;
	public static var passes = 0;
	public static var pipelines = 0;
	public static var blendFallbacks = 0;
	public static var ignoredStates = 0;

	#if openfl_flight_stage3d_wgpu_stock_timing
	/** Seconds per stage: submit, arena write, bind groups, pass open, command recording, custom draw end, pass end, composite, GPU wait. **/
	public static final stages = [for (_ in 0...9) 0.0];
	public static final STAGE_NAMES = ["submit", "arena", "bindgroups", "open", "record", "enddraw", "endpass", "composite", "gpuwait"];
	public static var syncAfterFlush = Sys.getEnv("OPENFL_STAGE3D_STOCK_SYNC") == "1";

	public static inline function mark(stage:Int, start:Float):Float
	{
		final now = haxe.Timer.stamp();
		stages[stage] += now - start;
		return now;
	}
	#end

	public static inline function state(value:WgpuRenderState):Ptr return FlightRaw.fromNative(value);

	public static function module(device:Ptr, wgsl:String):ShaderModule
	{
		final created = FlightRaw.createWgpuShaderModule(device, wgsl);
		if (created == null) throw new openfl.errors.IllegalOperationError("Flight refused the Stage3D WGSL module.");
		return created;
	}

	public static function translate(glsl:String, fragment:Bool):String
	{
		final stage = fragment ? flight.GlslShaderStage.Fragment : flight.GlslShaderStage.Vertex;
		final wgsl = flight.GlslToWgsl.translateGlslToWgsl(glsl, stage);
		if (wgsl == null)
		{
			final reason = flight.GlslToWgsl.explainGlslToWgsl(glsl, stage);
			throw new openfl.errors.IllegalOperationError('Flight could not translate Stage3D GLSL: ${reason ?? "unknown"}');
		}
		return wgsl;
	}

	/**
		Suffixes every module-scope name of one translated stage so two stages can share one WGSL
		module (Flight's pipeline descriptor takes a single module). Struct field names and member
		accesses keep their names.
	**/
	public static function suffixStage(wgsl:String, suffix:String):String
	{
		final names = new Map<String, Bool>();
		final declaration = ~/^(?:@[^\n]*\s)?(?:struct|fn|const|alias)\s+([A-Za-z_][A-Za-z0-9_]*)/;
		final variable = ~/^var(?:<[^>]*>)?\s+([A-Za-z_][A-Za-z0-9_]*)/;
		final lines = wgsl.split("\n");
		for (line in lines)
		{
			if (declaration.match(line)) names[declaration.matched(1)] = true;
			else if (variable.match(line)) names[variable.matched(1)] = true;
		}
		final identifier = ~/[A-Za-z_][A-Za-z0-9_]*/;
		final output = new StringBuf();
		var inStruct = false;
		for (line in lines)
		{
			final structBody = inStruct;
			if (StringTools.startsWith(line, "struct ")) inStruct = true;
			else if (inStruct && StringTools.trim(line) == "}" || inStruct && StringTools.startsWith(line, "}")) inStruct = false;
			var rest = line;
			var position = 0;
			final renamed = new StringBuf();
			while (identifier.matchSub(line, position))
			{
				final match = identifier.matchedPos();
				final name = identifier.matched(0);
				renamed.add(line.substring(position, match.pos));
				final before = match.pos > 0 ? line.charAt(match.pos - 1) : "";
				final after = StringTools.ltrim(line.substr(match.pos + match.len));
				final field = structBody && StringTools.startsWith(after, ":") && !StringTools.startsWith(after, "::");
				renamed.add(names.exists(name) && before != "." && !field ? name + suffix : name);
				position = match.pos + match.len;
			}
			renamed.add(line.substr(position));
			output.add(renamed.toString());
			output.add("\n");
		}
		return output.toString();
	}

	/**
		Reads one stage's uniforms from a storage array element chosen by the draw's first instance,
		so a whole flush binds each program's values once. The vertex stage takes
		`@builtin(instance_index)` and hands it to the fragment stage as a flat varying at location 8 (Stage3D varyings use 0 to 7; the downlevel limit refuses 15).
	**/
	public static function instanceStage(wgsl:String, suffix:String, vertex:Bool):String
	{
		final uniform = new EReg('var<uniform> global$suffix: (OpenFLUniforms$suffix);', "");
		final hasUniforms = uniform.match(wgsl);
		if (hasUniforms)
			wgsl = uniform.replace(wgsl, 'var<storage, read> global${suffix}_all: array<$$1>;\nvar<private> global$suffix: $$1;');
		final load = hasUniforms ? '\n    global$suffix = global${suffix}_all[openflInstance];' : "";
		if (vertex)
		{
			wgsl = new EReg('fn main$suffix\\(', "").replace(wgsl, 'fn main$suffix(@builtin(instance_index) openflInstance: u32, ');
			final output = new EReg('struct VertexOutput$suffix \\{\n', "");
			if (output.match(wgsl))
			{
				final start = output.matchedPos().pos + output.matchedPos().len;
				final end = wgsl.indexOf("\n}", start);
				wgsl = wgsl.substr(0, end) + "\n    @location(8) @interpolate(flat) openflInstance: u32," + wgsl.substr(end);
				wgsl = new EReg('return VertexOutput$suffix\\((.*)\\);', "").replace(wgsl, 'return VertexOutput$suffix($$1, openflInstance);');
			}
		}
		else wgsl = new EReg('fn main$suffix\\(', "").replace(wgsl, 'fn main$suffix(@location(8) @interpolate(flat) openflInstance: u32, ');
		final body = new EReg('(fn main$suffix\\([^{]*\\{)', "");
		return body.replace(wgsl, '$$1$load');
	}

	private static var probedDevice:Ptr;
	private static var probedStorage = false;
	// The host's WGPU device carrier for each render state: Flight reads limits from the carrier, not the state.
	private static final carriers:Array<{state:Ptr, carrier:Ptr}> = [];

	public static function registerDevice(renderState:WgpuRenderState, carrier:Dynamic):Void
	{
		final key = state(renderState);
		for (entry in carriers) if (entry.state == key) carriers.remove(entry);
		if (carrier != null) carriers.push({state: key, carrier: FlightRaw.fromNative(carrier)});
	}

	/**
		Whether the device accepts read-only storage buffers in the vertex stage with the flat instance
		varying `instanceStage` adds at location 8. Read once per device from Flight's granted limits and
		downlevel flags. `-D openfl_flight_stage3d_wgpu_stock_dynamic_offsets` forces the dynamic-offset fallback.
	**/
	public static function vertexStorage(device:Ptr):Bool
	{
		#if openfl_flight_stage3d_wgpu_stock_dynamic_offsets
		return false;
		#else
		if (probedDevice == device) return probedStorage;
		probedDevice = device;
		probedStorage = false;
		var carrier:Ptr = null;
		for (entry in carriers) if (entry.state == device) carrier = entry.carrier;
		if (carrier == null) return false;
		final flags = FlightRaw.getWgpuDeviceDownlevelFlags(carrier);
		final limits = FlightRaw.getWgpuDeviceLimits(carrier);
		if (flags != null && limits != null)
		{
			// One storage array per stage, and inter-stage locations 0 to 8.
			probedStorage = FlightRaw.getWgpuDeviceDownlevelFlagsVertexStorage(flags)
				&& FlightRaw.getWgpuDeviceLimitsMaxStorageBuffersPerShaderStage(limits) >= 1
				&& FlightRaw.getWgpuDeviceLimitsMaxInterStageShaderVariables(limits) > 8;
		}
		if (flags != null) FlightRaw.freeWgpuDeviceDownlevelFlags(flags);
		if (limits != null) FlightRaw.freeWgpuDeviceLimits(limits);
		return probedStorage;
		#end
	}

	public static inline function bytesPointer(bytes:Bytes):Ptr return FlightRaw.bytes(bytes);

	public static function createBuffer(device:Ptr, length:Int, usage:Int):Buffer
	{
		final size = (Std.int(Math.max(4, length)) + 3) & ~3;
		final buffer = FlightRaw.createWgpuBuffer(device, Int64.ofInt(size), usage);
		if (buffer == null) throw new openfl.errors.Error("Flight refused a Stage3D buffer.");
		return buffer;
	}

	public static function writeBuffer(device:Ptr, buffer:Buffer, bytes:Ptr, length:Int):Bool
	{
		if (length == 0) return true;
		if (length & 3 == 0) return FlightRaw.writeWgpuBuffer(device, buffer, Int64.ofInt(0), bytes, length);
		final padded = Bytes.alloc((length + 3) & ~3);
		padded.blit(0, FlightRaw.copyData(#if hl bytes #else cast FlightRaw.star(bytes) #end, length), 0, length);
		return FlightRaw.writeWgpuBuffer(device, buffer, Int64.ofInt(0), bytesPointer(padded), padded.length);
	}

	private static final samplers = new Map<String, Sampler>();
	private static var samplerDevice:Ptr;

	public static function sampler(device:Ptr, linear:Bool, mip:Int, repeat:Bool):Sampler
	{
		if (samplerDevice != device)
		{
			for (cached in samplers) FlightRaw.freeWgpuSampler(cached);
			samplers.clear();
			samplerDevice = device;
		}
		final key = '$linear/$mip/$repeat';
		var cached = samplers[key];
		if (cached == null)
		{
			cached = FlightRaw.createWgpuSampler(device, linear ? 1 : 0, mip == 2 ? 1 : 0, repeat ? 1 : 0);
			if (cached == null) throw new openfl.errors.Error("Flight refused a Stage3D sampler.");
			samplers[key] = cached;
		}
		return cached;
	}

	public static function bindGroup(device:Ptr, layout:BindGroupLayout, entries:Array<StockBinding>):BindGroup
	{
		final descriptor = FlightRaw.createWgpuBindGroupDescriptor(layout);
		for (entry in entries)
		{
			final appended = switch (entry)
			{
				case UniformBuffer(binding, buffer, size): FlightRaw.appendWgpuBindGroupBuffer(descriptor, binding, buffer, Int64.ofInt(0), Int64.ofInt(size));
				case BufferRange(binding, buffer, offset, size): FlightRaw.appendWgpuBindGroupBuffer(descriptor, binding, buffer, Int64.ofInt(offset), Int64.ofInt(size));
				case View(binding, view): FlightRaw.appendWgpuBindGroupTextureView(descriptor, binding, view);
				case Filter(binding, value): FlightRaw.appendWgpuBindGroupSampler(descriptor, binding, value);
			}
			if (!appended)
			{
				FlightRaw.freeWgpuBindGroupDescriptor(descriptor);
				throw new openfl.errors.Error("Flight refused a Stage3D bind group entry.");
			}
		}
		final group = FlightRaw.createWgpuBindGroup(device, descriptor);
		FlightRaw.freeWgpuBindGroupDescriptor(descriptor);
		if (group == null) throw new openfl.errors.Error("Flight refused a Stage3D bind group.");
		return group;
	}

	/** Packs a placement into a draw's first vertex and first instance, read back by `COMPOSITE`. **/
	public static function compositeDraw(draw:CustomDraw, x:Int, y:Int, width:Int, height:Int):Bool
	{
		if (x < -16384 || y < -16384 || x > 16383 || y > 16383 || width <= 0 || height <= 0 || width > 0xFFFF || height > 0xFFFF)
			return false;
		final packed = ((x + 16384) << 15) | (y + 16384);
		return FlightRaw.drawWgpuCustom(draw, 3, 1, packed << 2, (width << 16) | height);
	}

	public static final FULL_TRIANGLE = "
fn openflFullTriangle(index: u32) -> vec2<f32> {
    return vec2<f32>(f32((index << 1u) & 2u), f32(index & 2u)) * 2.0 - 1.0;
}
";

	public static final CLEAR = FULL_TRIANGLE + "
struct OpenFLClear { color: vec4<f32>, depth: vec4<f32> };
@group(0) @binding(0) var<uniform> openflClear: OpenFLClear;
@vertex fn vs_main(@builtin(vertex_index) index: u32) -> @builtin(position) vec4<f32> {
    return vec4<f32>(openflFullTriangle(index), openflClear.depth.x, 1.0);
}
@fragment fn fs_main() -> @location(0) vec4<f32> {
    return openflClear.color;
}
";

	public static final COMPOSITE = FULL_TRIANGLE + "
struct OpenFLPlaced { @builtin(position) position: vec4<f32>, @location(0) @interpolate(flat) placement: vec4<f32> };
@group(0) @binding(0) var openflImage: texture_2d<f32>;
@group(0) @binding(1) var openflImageSampler: sampler;
@vertex fn vs_main(@builtin(vertex_index) index: u32, @builtin(instance_index) size: u32) -> OpenFLPlaced {
    let packed = index >> 2u;
    var placed: OpenFLPlaced;
    placed.position = vec4<f32>(openflFullTriangle(index & 3u), 0.0, 1.0);
    placed.placement = vec4<f32>(f32(i32(packed >> 15u) - 16384), f32(i32(packed & 0x7fffu) - 16384), f32(size >> 16u), f32(size & 0xffffu));
    return placed;
}
@fragment fn fs_main(input: OpenFLPlaced) -> @location(0) vec4<f32> {
    let uv = (input.position.xy - input.placement.xy) / input.placement.zw;
    if (any(uv < vec2<f32>(0.0)) || any(uv >= vec2<f32>(1.0))) {
        discard;
    }
    return textureSampleLevel(openflImage, openflImageSampler, uv, 0.0);
}
";
}

enum StockBinding
{
	UniformBuffer(binding:Int, buffer:Buffer, size:Int);
	BufferRange(binding:Int, buffer:Buffer, offset:Int, size:Int);
	View(binding:Int, view:TextureView);
	Filter(binding:Int, sampler:Sampler);
}

private typedef UniformMember =
{
	final name:String;
	final offset:Int;
	final floats:Int;
	final stride:Int;
	final count:Int;
	final integer:Bool;
}

/** The std140 layout of one stage's `OpenFLUniforms` block, read from the GLSL Flight translates. **/
#if cpp @:cppInclude("flight_ffi.h") #end
private class UniformBlock
{
	public final size:Int;
	/** The WGSL array stride of the block's struct in a storage array: its size rounded to its largest member alignment. **/
	public final elementStride:Int;
	public final members:Array<UniformMember> = [];

	public function new(glsl:String, binding:Int)
	{
		final block = new EReg('binding = $binding, std140\\) uniform OpenFLUniforms \\{([^}]*)\\}', "");
		var offset = 0;
		var largestAlign = 4;
		if (block.match(glsl))
		{
			final member = ~/^\s*(\w+)\s+(\w+)\s*(?:\[(\d+)\])?\s*;/;
			for (line in block.matched(1).split("\n"))
			{
				if (!member.match(line)) continue;
				final type = member.matched(1);
				final count = member.matched(3) == null ? 1 : Std.parseInt(member.matched(3));
				final shape = switch (type)
				{
					case "float": {align: 4, size: 4, floats: 1, integer: false};
					case "int", "uint", "bool": {align: 4, size: 4, floats: 1, integer: true};
					case "vec2": {align: 8, size: 8, floats: 2, integer: false};
					case "ivec2": {align: 8, size: 8, floats: 2, integer: true};
					case "vec3": {align: 16, size: 12, floats: 3, integer: false};
					case "ivec3": {align: 16, size: 12, floats: 3, integer: true};
					case "vec4": {align: 16, size: 16, floats: 4, integer: false};
					case "ivec4": {align: 16, size: 16, floats: 4, integer: true};
					case "mat4": {align: 16, size: 64, floats: 16, integer: false};
					default: throw new openfl.errors.IllegalOperationError('Unsupported Stage3D uniform type $type');
				};
				final array = member.matched(3) != null;
				final align = array ? 16 : shape.align;
				final stride = array ? (shape.size + 15) & ~15 : shape.size;
				offset = (offset + align - 1) & ~(align - 1);
				if (align > largestAlign) largestAlign = align;
				members.push({name: member.matched(2), offset: offset, floats: shape.floats, stride: stride, count: count, integer: shape.integer});
				offset += stride * count;
			}
		}
		size = (offset + 15) & ~15;
		elementStride = offset == 0 ? 0 : (offset + largestAlign - 1) & ~(largestAlign - 1);
	}

	/** Encodes register values (`vcN`/`fcN` read four floats per register; `vcPositionScale` is 1). **/
	public function encode(registers:Bytes, length:Int):Bytes
	{
		final bytes = Bytes.alloc(size);
		final floats = length >> 2;
		for (member in members)
		{
			if (member.integer) continue;
			var register = -1;
			if (member.name == "vcPositionScale") register = -2;
			else if (StringTools.startsWith(member.name, "vc") || StringTools.startsWith(member.name, "fc"))
			{
				final suffix = member.name.substr(2);
				register = suffix == "" ? 0 : Std.parseInt(suffix) ?? -1;
			}
			if (register == -1) continue;
			var component = 0;
			for (element in 0...member.count)
				for (index in 0...member.floats)
				{
					final at = member.offset + element * member.stride + index * 4;
					if (register == -2) bytes.setFloat(at, 1);
					else
					{
						final source = register * 4 + component;
						if (source < floats) bytes.setFloat(at, registers.getFloat(source * 4));
					}
					component++;
				}
		}
		return bytes;
	}
}

@:noCompletion
#if cpp @:cppInclude("flight_ffi.h") #end
class StockProgram
{
	public final module:ShaderModule;
	public final layout:BindGroupLayout;
	public final vertexUniforms:UniformBlock;
	public final fragmentUniforms:UniformBlock;
	public final textures:Array<{binding:Int, cube:Bool}> = [];
	public final locations:Array<Int> = [];
	public final pipelines = new Map<String, Pipeline>();
	public final id:Int;
	/** Uniforms come from storage arrays indexed by instance; otherwise from dynamic-offset uniform buffers. **/
	public final storage:Bool;

	private static var nextId = 0;

	public function new(device:Ptr, vertex:String, fragment:String)
	{
		id = nextId++;
		storage = Stage3DWgpuStock.vertexStorage(device);
		var vertexWgsl = Stage3DWgpuStock.suffixStage(Stage3DWgpuStock.translate(vertex, false), "_vs");
		var fragmentWgsl = Stage3DWgpuStock.suffixStage(Stage3DWgpuStock.translate(fragment, true), "_fs");
		if (storage)
		{
			vertexWgsl = Stage3DWgpuStock.instanceStage(vertexWgsl, "_vs", true);
			fragmentWgsl = Stage3DWgpuStock.instanceStage(fragmentWgsl, "_fs", false);
		}
		#if openfl_flight_stage3d_wgpu_stock_dump
		Sys.println("--- stock WGSL\n" + vertexWgsl + "\n" + fragmentWgsl);
		#end
		module = Stage3DWgpuStock.module(device, vertexWgsl + "\n" + fragmentWgsl);
		vertexUniforms = new UniformBlock(vertex, 0);
		fragmentUniforms = new UniformBlock(fragment, 1);
		final location = ~/layout\(location = (\d+)\)\s+in\s/g;
		var position = 0;
		while (location.matchSub(vertex, position))
		{
			locations.push(Std.parseInt(location.matched(1)));
			final at = location.matchedPos();
			position = at.pos + at.len;
		}
		locations.sort((a, b) -> a - b);
		final image = ~/layout\(set = 0, binding = (\d+)\) uniform (texture2D|textureCube) /g;
		for (source in [vertex, fragment])
		{
			position = 0;
			while (image.matchSub(source, position))
			{
				final binding = Std.parseInt(image.matched(1));
				if (!Lambda.exists(textures, texture -> texture.binding == binding))
					textures.push({binding: binding, cube: image.matched(2) == "textureCube"});
				final at = image.matchedPos();
				position = at.pos + at.len;
			}
		}
		textures.sort((a, b) -> a.binding - b.binding);
		final descriptor = FlightRaw.createWgpuBindGroupLayoutDescriptor();
		var appended = true;
		// Storage arrays bind whole; uniform buffers take a dynamic offset per draw.
		if (vertexUniforms.size > 0) appended = appended && FlightRaw.appendWgpuBindGroupLayoutBuffer(descriptor, 0, 3, storage, !storage);
		if (fragmentUniforms.size > 0) appended = appended && FlightRaw.appendWgpuBindGroupLayoutBuffer(descriptor, 1, 3, storage, !storage);
		for (texture in textures)
		{
			appended = appended && FlightRaw.appendWgpuBindGroupLayoutTexture(descriptor, texture.binding, 3, texture.cube ? 2 : 0);
			appended = appended && FlightRaw.appendWgpuBindGroupLayoutSampler(descriptor, texture.binding + 1, 3, true);
		}
		layout = appended ? FlightRaw.createWgpuBindGroupLayout(device, descriptor) : null;
		FlightRaw.freeWgpuBindGroupLayoutDescriptor(descriptor);
		if (layout == null)
		{
			FlightRaw.freeWgpuShaderModule(module);
			throw new openfl.errors.IllegalOperationError("Flight refused the Stage3D bind group layout.");
		}
	}

	public function close():Void
	{
		for (pipeline in pipelines) FlightRaw.freeWgpuRenderPipeline(pipeline);
		pipelines.clear();
		FlightRaw.freeWgpuBindGroupLayout(layout);
		FlightRaw.freeWgpuShaderModule(module);
	}
}

@:noCompletion
#if cpp @:cppInclude("flight_ffi.h") #end
class StockBuffer
{
	public final device:Ptr;
	public final buffer:Buffer;
	public final capacity:Int;
	public final id:Int;

	private static var nextId = 0;

	public function new(device:Ptr, capacity:Int, index:Bool)
	{
		id = nextId++;
		this.device = device;
		this.capacity = capacity;
		buffer = Stage3DWgpuStock.createBuffer(device, capacity, index ? 2 : 1);
	}
}

@:noCompletion
#if cpp @:cppInclude("flight_ffi.h") #end
class StockTexture
{
	public final device:Ptr;
	public var handle(default, null):Ptr;
	public var view(default, null):TextureView;
	public var baseView(default, null):TextureView;
	public final width:Int;
	public final height:Int;
	public final cube:Bool;
	public final levels:Int;
	// A new id whenever the storage is replaced, so bind groups keyed by it pick up the new views.
	public var id(default, null):Int;
	// The caller format code of the storage: 0 (RGBA8), 8 (BC1) or 12 (BC3).
	private var format = 0;

	private static var nextId = 0;
	private static var refusedBlocks:Ptr;

	public function new(device:Ptr, width:Int, height:Int, cube:Bool, mipmaps:Bool)
	{
		this.device = device;
		this.width = width;
		this.height = height;
		this.cube = cube;
		var count = 1;
		if (mipmaps)
		{
			var size = Std.int(Math.max(width, height));
			while (size > 1)
			{
				size >>= 1;
				count++;
			}
		}
		levels = count;
		if (!replaceStorage(0)) throw new openfl.errors.Error("Flight refused a Stage3D texture.");
	}

	/** Replaces the storage with a texture in caller format `code`; false keeps the current storage. **/
	private function replaceStorage(code:Int):Bool
	{
		final descriptor = FlightRaw.createWgpuTextureDescriptor(width, height);
		FlightRaw.setWgpuTextureDescriptorFormat(descriptor, code);
		if (cube)
		{
			FlightRaw.setWgpuTextureDescriptorDimension(descriptor, 2);
			FlightRaw.setWgpuTextureDescriptorDepthOrArrayLayers(descriptor, 6);
		}
		FlightRaw.setWgpuTextureDescriptorMipLevelCount(descriptor, levels);
		final created = FlightRaw.createWgpuTexture(device, descriptor);
		FlightRaw.freeWgpuTextureDescriptor(descriptor);
		if (created == null) return false;
		final createdView = FlightRaw.createWgpuTextureView(device, created, cube ? 2 : 0, 0, 0, 0, 0);
		final createdBase = FlightRaw.createWgpuTextureView(device, created, cube ? 2 : 0, 0, 1, 0, 0);
		if (createdView == null || createdBase == null)
		{
			if (createdView != null) FlightRaw.freeWgpuTextureView(createdView);
			if (createdBase != null) FlightRaw.freeWgpuTextureView(createdBase);
			FlightRaw.freeWgpuTextureHandle(created);
			return false;
		}
		if (handle != null) close();
		handle = created;
		view = createdView;
		baseView = createdBase;
		format = code;
		id = nextId++;
		return true;
	}

	public function write(rgba:Bytes, length:Int, side:Int, level:Int, bgra:Bool):Bool
	{
		if (rgba == null || side < 0 || level < 0 || side >= (cube ? 6 : 1) || level >= levels) return false;
		if (format != 0 && !replaceStorage(0)) return false;
		final levelWidth = Std.int(Math.max(1, width >> level));
		final levelHeight = Std.int(Math.max(1, height >> level));
		final required = levelWidth * levelHeight * 4;
		if (length < required) return false;
		var source = rgba;
		if (bgra)
		{
			source = Bytes.alloc(required);
			var index = 0;
			while (index < required)
			{
				source.set(index, rgba.get(index + 2));
				source.set(index + 1, rgba.get(index + 1));
				source.set(index + 2, rgba.get(index));
				source.set(index + 3, rgba.get(index + 3));
				index += 4;
			}
		}
		return FlightRaw.writeWgpuTexture(device, handle, level, 0, 0, side, levelWidth, levelHeight, 1, FlightRaw.bytes(source), required, levelWidth * 4, levelHeight);
	}

	/**
		Uploads BC1/BC3 blocks. The texture becomes a BC texture when the device enables BC compression
		(Winit requests it; the SDL host does not); otherwise the blocks are decoded on the CPU into RGBA8.
	**/
	public function writeBlocks(blocks:Bytes, length:Int, mipCount:Int, alpha:Bool):Bool
	{
		if (uploadBlocks(blocks, length, mipCount, alpha)) return true;
		return decodeBlocks(blocks, length, mipCount, alpha);
	}

	private function uploadBlocks(blocks:Bytes, length:Int, mipCount:Int, alpha:Bool):Bool
	{
		final blockBytes = alpha ? 16 : 8;
		final code = alpha ? 12 : 8;
		// Flight takes a BC texture only in whole blocks.
		if (refusedBlocks == device || width % 4 != 0 || height % 4 != 0 || blockSize(mipCount, blockBytes) != length) return false;
		if (format != code && !replaceStorage(code))
		{
			// The device does not enable BC compression; later uploads decode without asking again.
			refusedBlocks = device;
			return false;
		}
		var offset = 0;
		for (side in 0...(cube ? 6 : 1))
			for (level in 0...mipCount)
			{
				final levelWidth = Std.int(Math.max(1, width >> level));
				final levelHeight = Std.int(Math.max(1, height >> level));
				final wide = (levelWidth + 3) >> 2;
				final high = (levelHeight + 3) >> 2;
				final size = wide * high * blockBytes;
				if (level < levels)
				{
					final region = offset == 0 && size == length ? blocks : blocks.sub(offset, size);
					if (!FlightRaw.writeWgpuTexture(device, handle, level, 0, 0, side, levelWidth, levelHeight, 1, FlightRaw.bytes(region), size,
						wide * blockBytes, high)) return false;
				}
				offset += size;
			}
		return true;
	}

	private function blockSize(mipCount:Int, blockBytes:Int):Int
	{
		var size = 0;
		for (level in 0...mipCount)
			size += ((Std.int(Math.max(1, width >> level)) + 3) >> 2) * ((Std.int(Math.max(1, height >> level)) + 3) >> 2) * blockBytes;
		return size * (cube ? 6 : 1);
	}

	/** BC1/BC3 blocks decoded on the CPU into RGBA8, for devices without BC compression. **/
	private function decodeBlocks(blocks:Bytes, length:Int, mipCount:Int, alpha:Bool):Bool
	{
		final blockBytes = alpha ? 16 : 8;
		var offset = 0;
		for (side in 0...(cube ? 6 : 1))
			for (level in 0...mipCount)
			{
				final levelWidth = Std.int(Math.max(1, width >> level));
				final levelHeight = Std.int(Math.max(1, height >> level));
				final wide = (levelWidth + 3) >> 2;
				final high = (levelHeight + 3) >> 2;
				final size = wide * high * blockBytes;
				if (offset + size > length) return false;
				if (level < levels)
				{
					final rgba = Bytes.alloc(levelWidth * levelHeight * 4);
					for (blockY in 0...high)
						for (blockX in 0...wide)
							decodeBlock(blocks, offset + (blockY * wide + blockX) * blockBytes, alpha, rgba, levelWidth, levelHeight, blockX * 4, blockY * 4);
					if (!write(rgba, rgba.length, side, level, false)) return false;
				}
				offset += size;
			}
		return offset == length;
	}

	#if cpp @:unreflective #end
	private static function decodeBlock(source:Bytes, at:Int, alpha:Bool, output:Bytes, width:Int, height:Int, left:Int, top:Int):Void
	{
		final alphas = new Array<Int>();
		var alphaBits = Int64.ofInt(0);
		if (alpha)
		{
			final a0 = source.get(at);
			final a1 = source.get(at + 1);
			alphas.push(a0);
			alphas.push(a1);
			if (a0 > a1) for (step in 1...7) alphas.push(Std.int(((7 - step) * a0 + step * a1) / 7));
			else
			{
				for (step in 1...5) alphas.push(Std.int(((5 - step) * a0 + step * a1) / 5));
				alphas.push(0);
				alphas.push(255);
			}
			for (index in 0...6) alphaBits = Int64.or(alphaBits, Int64.shl(Int64.ofInt(source.get(at + 2 + index)), index * 8));
			at += 8;
		}
		final c0 = source.get(at) | (source.get(at + 1) << 8);
		final c1 = source.get(at + 2) | (source.get(at + 3) << 8);
		final colors = [expand(c0), expand(c1)];
		if (c0 > c1 || alpha)
		{
			colors.push([for (channel in 0...3) Std.int((2 * colors[0][channel] + colors[1][channel]) / 3)].concat([255]));
			colors.push([for (channel in 0...3) Std.int((colors[0][channel] + 2 * colors[1][channel]) / 3)].concat([255]));
		}
		else
		{
			colors.push([for (channel in 0...3) (colors[0][channel] + colors[1][channel]) >> 1].concat([255]));
			colors.push([0, 0, 0, 0]);
		}
		final indices = source.get(at + 4) | (source.get(at + 5) << 8) | (source.get(at + 6) << 16) | (source.get(at + 7) << 24);
		for (pixel in 0...16)
		{
			final x = left + (pixel & 3);
			final y = top + (pixel >> 2);
			if (x >= width || y >= height) continue;
			final color = colors[(indices >>> (pixel * 2)) & 3];
			final target = (y * width + x) * 4;
			output.set(target, color[0]);
			output.set(target + 1, color[1]);
			output.set(target + 2, color[2]);
			output.set(target + 3, alpha ? alphas[Int64.toInt(Int64.and(Int64.shr(alphaBits, pixel * 3), Int64.ofInt(7)))] : color[3]);
		}
	}

	private static function expand(color:Int):Array<Int>
	{
		final red = (color >> 11) & 31;
		final green = (color >> 5) & 63;
		final blue = color & 31;
		return [(red << 3) | (red >> 2), (green << 2) | (green >> 4), (blue << 3) | (blue >> 2), 255];
	}

	public function close():Void
	{
		FlightRaw.freeWgpuTextureView(view);
		FlightRaw.freeWgpuTextureView(baseView);
		FlightRaw.freeWgpuTextureHandle(handle);
	}
}

private typedef StockVertex =
{
	final buffer:StockBuffer;
	final offset:Int;
	final stride:Int;
	final format:Int;
}

private typedef StockSampled =
{
	final texture:StockTexture;
	final repeat:Bool;
	final linear:Bool;
	final mip:Int;
}

@:noCompletion
#if cpp @:cppInclude("flight_ffi.h") #end
class StockDraw
{
	public final index:StockBuffer;
	public final first:Int;
	public final count:Int;
	public var cull = 3;
	public var scissor:Array<Int>;
	public var depthWrite = false;
	public var depthCompare = 0;
	public var colorMask = 15;
	public var stencilCompare = 0;
	public var stencilReference = 0;
	public var stencilReadMask = 255;
	public var stencilWriteMask = 255;
	// Stage3D stencil actions: fail, depth-fail and pass in three-bit fields; 0x16D keeps on every outcome.
	public var stencilFront = 0x16D;
	public var stencilBack = 0x16D;
	public final vertices = new Map<Int, StockVertex>();
	public final textures = new Array<StockSampled>();

	public function new(index:StockBuffer, first:Int, count:Int)
	{
		this.index = index;
		this.first = first;
		this.count = count;
	}
}

private enum StockCommand
{
	Clear(offset:Int, mode:Int, stencil:Int);
	Draw(program:StockProgram, key:String, draw:StockDraw, textures:Array<StockBinding>, textureKey:String, vertexOffset:Int,
		fragmentOffset:Int, blend:Int);
}


@:noCompletion
#if cpp @:cppInclude("flight_ffi.h") #end
class StockLayer
{
	public final device:Ptr;
	public final width:Int;
	public final height:Int;
	public final depthStencil:Bool;
	// The colour attachment (owned, or a Stage3D texture's storage when rendering to it), the
	// depth-stencil attachment, and the caller-owned target Flight draws into.
	public var texture(default, null):Ptr;
	private final ownsTexture:Bool;
	private var depthTexture:Ptr;
	private var target:openfl.display._internal.FlightRaw.WgpuCustomRenderTarget;
	private var view:TextureView;
	private var compositeGroup:BindGroup;
	private final pending = new Array<StockCommand>();
	// Each pending program's uniform values, one element per draw, packed into storage arrays at flush.
	private final elements = new Map<Int, {program:StockProgram, vertex:Array<Bytes>, fragment:Array<Bytes>}>();
	private final elementOrder = new Array<Int>();
	// Uniform values for the pending commands, bound with dynamic offsets from one buffer per flush.
	private var arena = Bytes.alloc(4096);
	private var arenaLength = 0;
	private var arenaBuffer:Buffer;
	private var arenaCapacity = 0;
	private static final offsets = Bytes.alloc(8);
	private final recentSlots = new Array<{offset:Int, length:Int}>();
	// What the open custom draw already has bound, so repeated state is not recorded again.
	private var boundPipeline:Pipeline;
	private var boundVertices:String;
	private var boundIndex:Buffer;
	private var boundScissor:String;
	private var boundGroup:BindGroup;
	private var boundGroupKey:String;
	private var boundReference:Int;

	// The layer whose commands are pending. Switching layers submits them first, so draws reach the GPU
	// in the order Stage3D issued them, as GL runs them: a draw sampling a render texture sees what
	// was drawn into it, and a later draw into it does not change what an earlier draw sampled.
	private static var recording:StockLayer;

	private static var clearModule:ShaderModule;
	private static var clearLayout:BindGroupLayout;
	private static var clearDevice:Ptr;
	private static final clearPipelines = new Map<Int, Pipeline>();
	private static var compositeModule:ShaderModule;
	private static var compositeLayout:BindGroupLayout;
	private static var compositePipeline:Pipeline;

	// Flight's caller texture format codes: RGBA8 and Depth24PlusStencil8.
	private static inline var COLOR_FORMAT = 0;
	private static inline var DEPTH_STENCIL_FORMAT = 62;

	public function new(device:Ptr, width:Int, height:Int, depthStencil:Bool, ?colorTexture:Ptr)
	{
		this.device = device;
		this.width = width;
		this.height = height;
		this.depthStencil = depthStencil;
		ownsTexture = colorTexture == null;
		texture = ownsTexture ? FlightRaw.createWgpuAttachmentTexture(device, width, height, COLOR_FORMAT, 1) : colorTexture;
		// A caller-owned target always has a depth-stencil attachment; without depthStencil no pipeline tests it.
		depthTexture = FlightRaw.createWgpuAttachmentTexture(device, width, height, DEPTH_STENCIL_FORMAT, 1);
		if (texture != null && depthTexture != null) target = FlightRaw.createWgpuCustomRenderTarget(device, texture, depthTexture, null);
		if (target == null)
		{
			close();
			throw new openfl.errors.Error("Flight refused a Stage3D render target.");
		}
		prepareShared(device);
		if (ownsTexture)
		{
			view = FlightRaw.createWgpuTextureView(device, texture, 0, 0, 1, 0, 1);
			compositeGroup = Stage3DWgpuStock.bindGroup(device, compositeLayout,
				[View(0, view), Filter(1, Stage3DWgpuStock.sampler(device, true, 0, false))]);
		}
	}

	private static function prepareShared(device:Ptr):Void
	{
		if (clearDevice == device) return;
		clearDevice = device;
		clearPipelines.clear();
		compositePipeline = null;
		clearModule = Stage3DWgpuStock.module(device, Stage3DWgpuStock.CLEAR);
		var descriptor = FlightRaw.createWgpuBindGroupLayoutDescriptor();
		FlightRaw.appendWgpuBindGroupLayoutBuffer(descriptor, 0, 3, false, true);
		clearLayout = FlightRaw.createWgpuBindGroupLayout(device, descriptor);
		FlightRaw.freeWgpuBindGroupLayoutDescriptor(descriptor);
		compositeModule = Stage3DWgpuStock.module(device, Stage3DWgpuStock.COMPOSITE);
		descriptor = FlightRaw.createWgpuBindGroupLayoutDescriptor();
		FlightRaw.appendWgpuBindGroupLayoutTexture(descriptor, 0, 2, 0);
		FlightRaw.appendWgpuBindGroupLayoutSampler(descriptor, 1, 2, true);
		compositeLayout = FlightRaw.createWgpuBindGroupLayout(device, descriptor);
		FlightRaw.freeWgpuBindGroupLayoutDescriptor(descriptor);
	}

	private function reserve(bytes:Bytes):Int
	{
		// Equal values reuse a recent slot, so consecutive draws keep the same dynamic offset and bind group.
		for (slot in recentSlots)
			if (slot.length == bytes.length && slot.offset + slot.length <= arenaLength && arena.sub(slot.offset, slot.length).compare(bytes) == 0)
				return slot.offset;
		// minUniformBufferOffsetAlignment is 256 on every WebGPU device.
		final offset = (arenaLength + 255) & ~255;
		if (offset + bytes.length > arena.length)
		{
			final grown = Bytes.alloc(Std.int(Math.max(arena.length * 2, offset + bytes.length)));
			grown.blit(0, arena, 0, arenaLength);
			arena = grown;
		}
		arena.blit(offset, bytes, 0, bytes.length);
		arenaLength = offset + bytes.length;
		recentSlots.push({offset: offset, length: bytes.length});
		if (recentSlots.length > 2) recentSlots.shift();
		return offset;
	}

	#if cpp @:unreflective #end
	public function clear(red:Float, green:Float, blue:Float, alpha:Float, depth:Float, stencil:Int, mask:Int):Bool
	{
		final color = mask & Context3DClearMask.COLOR != 0;
		final clearDepth = mask & Context3DClearMask.DEPTH != 0 && depthStencil;
		final clearStencil = mask & Context3DClearMask.STENCIL != 0 && depthStencil;
		if (!color && !clearDepth && !clearStencil) return true;
		if (!record()) return false;
		final values = Bytes.alloc(32);
		if (color)
		{
			values.setFloat(0, red);
			values.setFloat(4, green);
			values.setFloat(8, blue);
			values.setFloat(12, alpha);
		}
		values.setFloat(16, depth);
		pending.push(Clear(reserve(values), (color ? 1 : 0) | (clearDepth ? 2 : 0) | (clearStencil ? 4 : 0), stencil & 0xff));
		return true;
	}

	#if cpp @:unreflective #end
	public function submit(program:StockProgram, draw:StockDraw, vertex:Bytes, vertexLength:Int, fragment:Bytes, fragmentLength:Int,
			source:Int, destination:Int):Bool
	{
		#if openfl_flight_stage3d_wgpu_stock_timing
		final start = haxe.Timer.stamp();
		final submitted = submitTimed(program, draw, vertex, vertexLength, fragment, fragmentLength, source, destination);
		Stage3DWgpuStock.mark(0, start);
		return submitted;
	}

	#if cpp @:unreflective #end
	private function submitTimed(program:StockProgram, draw:StockDraw, vertex:Bytes, vertexLength:Int, fragment:Bytes,
			fragmentLength:Int, source:Int, destination:Int):Bool
	{
		#end
		Stage3DWgpuStock.draws++;
		if (draw.cull == 2) return true;
		if (!record()) return false;
		if (draw.textures.length < program.textures.length) return false;
		var vertexOffset = -1, fragmentOffset = -1;
		if (program.storage)
		{
		var list = elements[program.id];
		if (list == null)
		{
			list = {program: program, vertex: [], fragment: []};
			elements[program.id] = list;
			elementOrder.push(program.id);
		}
		// The draw's instance index selects its element; fragmentOffset stays -1 so no dynamic offsets are bound.
		vertexOffset = list.vertex.length;
		list.vertex.push(program.vertexUniforms.size > 0 ? program.vertexUniforms.encode(vertex, vertexLength) : null);
		list.fragment.push(program.fragmentUniforms.size > 0 ? program.fragmentUniforms.encode(fragment, fragmentLength) : null);
		}
		else
		{
			if (program.vertexUniforms.size > 0) vertexOffset = reserve(program.vertexUniforms.encode(vertex, vertexLength));
			if (program.fragmentUniforms.size > 0) fragmentOffset = reserve(program.fragmentUniforms.encode(fragment, fragmentLength));
		}
		final textures = new Array<StockBinding>();
		final textureKey = new StringBuf();
		textureKey.add(program.id);
		for (index in 0...program.textures.length)
		{
			final sampled = draw.textures[index];
			final binding = program.textures[index].binding;
			textures.push(View(binding, sampled.mip == 0 ? sampled.texture.baseView : sampled.texture.view));
			textures.push(Filter(binding + 1, Stage3DWgpuStock.sampler(device, sampled.linear, sampled.mip, sampled.repeat)));
			textureKey.add('/${sampled.texture.id}:${sampled.mip}:${sampled.linear}:${sampled.repeat}');
		}
		final blend = (source << 4) | destination;
		final key = new StringBuf();
		key.add(blend);
		key.add("/" + draw.colorMask + "/");
		key.add(draw.cull);
		key.add(depthStencil ? (draw.depthWrite ? "w" : "r") + draw.depthCompare : "-");
		if (depthStencil && stencilTested(draw))
			key.add('s${draw.stencilCompare}:${draw.stencilReadMask}:${draw.stencilWriteMask}:${draw.stencilFront}:${draw.stencilBack}');
		for (location in program.locations)
		{
			final input = draw.vertices[location];
			if (input == null) return false;
			key.add('/$location:${input.stride}:${input.format}');
		}
		pending.push(Draw(program, key.toString(), draw, textures, textureKey.toString(), vertexOffset, fragmentOffset, blend));
		return true;
	}

	private static inline function stencilTested(draw:StockDraw):Bool
		return draw.stencilCompare != 0 || draw.stencilFront != 0x16D || draw.stencilBack != 0x16D;

	/** Flight's blend factor code for a Context3DBlendFactor value. **/
	private static function blendFactor(code:Int):Int
	{
		return switch (code)
		{
			case 0: 8; // destinationAlpha
			case 1: 6; // destinationColor
			case 2: 1; // one
			case 3: 9; // oneMinusDestinationAlpha
			case 4: 7; // oneMinusDestinationColor
			case 5: 5; // oneMinusSourceAlpha
			case 6: 3; // oneMinusSourceColor
			case 7: 4; // sourceAlpha
			case 8: 2; // sourceColor
			default: 0; // zero
		};
	}

	/** The alpha component reads the alpha form of a colour factor. **/
	private static function alphaFactor(factor:Int):Int
	{
		return switch (factor)
		{
			case 2: 4;
			case 3: 5;
			case 6: 8;
			case 7: 9;
			default: factor;
		};
	}

	/** Flight's stencil operation code for one three-bit Context3DStencilAction field. **/
	private static function stencilOperation(bits:Int):Int
	{
		return switch (bits & 7)
		{
			case 0: 5; // decrementSaturate
			case 1: 7; // decrementWrap
			case 2: 4; // incrementSaturate
			case 3: 6; // incrementWrap
			case 4: 3; // invert
			case 6: 2; // set
			case 7: 1; // zero
			default: 0; // keep
		};
	}

	/**
		Uploads the pending uniforms as one buffer, makes one bind group per program and texture set,
		then records the pending clears and draws into one Flight pass on this target. Buffers and
		bind groups must exist before the pass opens: Flight refuses them while a pass borrows state.
	**/
	/** Makes this the recording layer, first submitting the commands another layer has pending. **/
	private function record():Bool
	{
		if (recording == this) return true;
		final previous = recording;
		recording = this;
		return previous == null || previous.flush();
	}

	public function flush():Bool
	{
		if (recording == this) recording = null;
		if (pending.length == 0) return true;
		final commands = pending.copy();
		pending.resize(0);
		final regions = new Map<Int, {vertex:Int, fragment:Int, count:Int}>();
		for (id in elementOrder)
		{
			final list = elements[id];
			final program = list.program;
			var vertexStart = -1, fragmentStart = -1;
			for (stage in 0...2)
			{
				final block = stage == 0 ? program.vertexUniforms : program.fragmentUniforms;
				if (block.size == 0) continue;
				final values = stage == 0 ? list.vertex : list.fragment;
				final packed = Bytes.alloc(block.elementStride * values.length);
				for (index in 0...values.length) packed.blit(index * block.elementStride, values[index], 0, block.elementStride);
				final start = reserve(packed);
				if (stage == 0) vertexStart = start;
				else fragmentStart = start;
			}
			regions[id] = {vertex: vertexStart, fragment: fragmentStart, count: list.vertex.length};
		}
		elements.clear();
		elementOrder.resize(0);
		final length = arenaLength;
		arenaLength = 0;
		recentSlots.resize(0);
		#if openfl_flight_stage3d_wgpu_stock_timing
		var time = haxe.Timer.stamp();
		#end
		if (length > arenaCapacity)
		{
			if (arenaBuffer != null) FlightRaw.freeWgpuBuffer(arenaBuffer);
			arenaCapacity = Std.int(Math.max(length, arenaCapacity * 2));
			arenaBuffer = Stage3DWgpuStock.createBuffer(device, arenaCapacity, Stage3DWgpuStock.vertexStorage(device) ? 4 | 8 : 4);
		}
		if (!Stage3DWgpuStock.writeBuffer(device, arenaBuffer, Stage3DWgpuStock.bytesPointer(arena), length)) return false;
		#if openfl_flight_stage3d_wgpu_stock_timing
		time = Stage3DWgpuStock.mark(1, time);
		#end
		final groups = new Map<String, BindGroup>();
		for (command in commands)
			switch (command)
			{
				case Clear(_, _, _):
					if (!groups.exists("clear")) groups["clear"] = Stage3DWgpuStock.bindGroup(device, clearLayout, [UniformBuffer(0, arenaBuffer, 32)]);
				case Draw(program, _, _, textures, textureKey, _, _, _):
					if (groups.exists(textureKey)) continue;
					final entries = new Array<StockBinding>();
					if (program.storage)
					{
						final region = regions[program.id];
						if (program.vertexUniforms.size > 0) entries.push(BufferRange(0, arenaBuffer, region.vertex, program.vertexUniforms.elementStride * region.count));
						if (program.fragmentUniforms.size > 0) entries.push(BufferRange(1, arenaBuffer, region.fragment, program.fragmentUniforms.elementStride * region.count));
					}
					else
					{
						if (program.vertexUniforms.size > 0) entries.push(UniformBuffer(0, arenaBuffer, program.vertexUniforms.size));
						if (program.fragmentUniforms.size > 0) entries.push(UniformBuffer(1, arenaBuffer, program.fragmentUniforms.size));
					}
					groups[textureKey] = Stage3DWgpuStock.bindGroup(device, program.layout, entries.concat(textures));
			}
		#if openfl_flight_stage3d_wgpu_stock_timing
		time = Stage3DWgpuStock.mark(2, time);
		#end
		final draw = FlightRaw.beginWgpuCustomRenderTargetDraw(device, target, null);
		if (draw == null)
		{
			for (group in groups) FlightRaw.freeWgpuBindGroup(group);
			return false;
		}
		Stage3DWgpuStock.passes++;
		var recorded = true;
		{
			Stage3DWgpuStock.customDraws++;
			#if openfl_flight_stage3d_wgpu_stock_timing
			time = Stage3DWgpuStock.mark(3, time);
			#end
			boundPipeline = null;
			boundVertices = null;
			boundIndex = null;
			boundScissor = null;
			boundGroup = null;
			boundReference = -1;
			for (command in commands)
			{
				recorded = switch (command)
				{
					case Clear(offset, mode, stencil): recordClear(draw, groups["clear"], offset, mode, stencil);
					case Draw(program, key, stage, _, textureKey, vertexOffset, fragmentOffset, blend):
						recordDraw(draw, program, key, stage, groups[textureKey], vertexOffset, fragmentOffset, blend);
				}
				if (!recorded) break;
			}
			#if openfl_flight_stage3d_wgpu_stock_timing
			time = Stage3DWgpuStock.mark(4, time);
			#end
		}
		// Ending opens the target's own pass, encodes the recorded commands and submits them.
		final ended = FlightRaw.endWgpuCustomRenderTargetDraw(device, draw);
		FlightRaw.freeWgpuCustomDraw(draw);
		#if openfl_flight_stage3d_wgpu_stock_timing
		time = Stage3DWgpuStock.mark(6, time);
		if (Stage3DWgpuStock.syncAfterFlush)
		{
			final pixel = Bytes.alloc(4);
			FlightRaw.readWgpuTexture(device, texture, 0, 0, 0, 0, 1, 1, 1, Stage3DWgpuStock.bytesPointer(pixel), 4);
			time = Stage3DWgpuStock.mark(8, time);
		}
		#end
		// Recorded commands own clones of what they use, so the bind groups can go now.
		for (group in groups) FlightRaw.freeWgpuBindGroup(group);
		return recorded && ended;
	}

	private static function bindGroupAt(draw:CustomDraw, group:BindGroup, first:Int, second:Int):Bool
	{
		var count = 0;
		if (first >= 0) offsets.setInt32(4 * count++, first);
		if (second >= 0) offsets.setInt32(4 * count++, second);
		return FlightRaw.setWgpuCustomDrawBindGroup(draw, 0, group, Stage3DWgpuStock.bytesPointer(offsets), count);
	}

	private function recordClear(draw:CustomDraw, group:BindGroup, offset:Int, mode:Int, stencil:Int):Bool
	{
		var pipeline = clearPipelines[mode];
		if (pipeline == null)
		{
			final descriptor = FlightRaw.createWgpuRenderPipelineDescriptor(clearModule, "vs_main", "fs_main");
			FlightRaw.appendWgpuRenderPipelineBindGroupLayout(descriptor, clearLayout);
			// The aspects not cleared are kept: no colour channel written, depth not written, stencil kept.
			FlightRaw.setWgpuRenderPipelineBlend(descriptor, 0);
			FlightRaw.setWgpuRenderPipelineColorWriteMask(descriptor, mode & 1 != 0 ? 15 : 0);
			FlightRaw.setWgpuRenderPipelineDepth(descriptor, mode & 2 != 0, 0);
			if (mode & 4 != 0)
			{
				FlightRaw.setWgpuRenderPipelineStencilFace(descriptor, 2, 0, 0, 0, 2);
				FlightRaw.setWgpuRenderPipelineStencilMasks(descriptor, 0xff, 0xff);
			}
			pipeline = FlightRaw.createWgpuCustomDrawRenderPipeline(draw, descriptor);
			FlightRaw.freeWgpuRenderPipelineDescriptor(descriptor);
			if (pipeline == null) return false;
			Stage3DWgpuStock.pipelines++;
			clearPipelines[mode] = pipeline;
		}
		boundPipeline = null;
		boundScissor = null;
		boundGroup = null;
		if (mode & 4 != 0 && stencil != boundReference)
		{
			if (!FlightRaw.setWgpuCustomDrawStencilReference(draw, stencil)) return false;
			boundReference = stencil;
		}
		return FlightRaw.setWgpuCustomDrawPipeline(draw, pipeline) && bindGroupAt(draw, group, offset, -1)
			&& FlightRaw.setWgpuCustomDrawScissorRect(draw, 0, 0, width, height) && FlightRaw.drawWgpuCustom(draw, 3, 1, 0, 0);
	}

	#if cpp @:unreflective #end
	private function recordDraw(draw:CustomDraw, program:StockProgram, key:String, stage:StockDraw, group:BindGroup, vertexOffset:Int,
			fragmentOffset:Int, blend:Int):Bool
	{
		var pipeline = program.pipelines[key];
		if (pipeline == null)
		{
			final descriptor = FlightRaw.createWgpuRenderPipelineDescriptor(program.module, "main_vs",
				"main_fs");
			var described = FlightRaw.appendWgpuRenderPipelineBindGroupLayout(descriptor, program.layout);
			for (location in program.locations)
			{
				final input = stage.vertices[location];
				described = described && FlightRaw.appendWgpuRenderPipelineVertexBuffer(descriptor, Int64.ofInt(input.stride), 0)
					&& FlightRaw.appendWgpuRenderPipelineVertexAttribute(descriptor, input.format, Int64.ofInt(0), location);
			}
			final source = blendFactor(blend >> 4), destination = blendFactor(blend & 15);
			described = described
				&& FlightRaw.setWgpuRenderPipelineBlendComponents(descriptor, source, destination, 0, alphaFactor(source), alphaFactor(destination), 0)
				&& FlightRaw.setWgpuRenderPipelineColorWriteMask(descriptor, stage.colorMask & 15);
			if (depthStencil)
			{
				described = described && FlightRaw.setWgpuRenderPipelineDepth(descriptor, stage.depthWrite, compareCode(stage.depthCompare));
				if (stencilTested(stage))
				{
					final compare = compareCode(stage.stencilCompare);
					for (face in 0...2)
					{
						final actions = face == 0 ? stage.stencilFront : stage.stencilBack;
						described = described && FlightRaw.setWgpuRenderPipelineStencilFace(descriptor, face, compare, stencilOperation(actions),
							stencilOperation(actions >> 3), stencilOperation(actions >> 6));
					}
					described = described && FlightRaw.setWgpuRenderPipelineStencilMasks(descriptor, stage.stencilReadMask & 0xff, stage.stencilWriteMask & 0xff);
				}
			}
			final cull = switch (stage.cull)
			{
				case 0: 2;
				case 1: 1;
				default: 0;
			};
			described = described && FlightRaw.setWgpuRenderPipelinePrimitive(descriptor, 0, cull, 1);
			pipeline = described ? FlightRaw.createWgpuCustomDrawRenderPipeline(draw, descriptor) : null;
			FlightRaw.freeWgpuRenderPipelineDescriptor(descriptor);
			if (pipeline == null) return false;
			Stage3DWgpuStock.pipelines++;
			program.pipelines[key] = pipeline;
		}
		if (pipeline != boundPipeline)
		{
			if (!FlightRaw.setWgpuCustomDrawPipeline(draw, pipeline)) return false;
			boundPipeline = pipeline;
		}
		// Storage arrays bind once per group and the draw's first instance picks its element.
		final groupKey = program.storage ? '${program.id}' : '${program.id}/$vertexOffset/$fragmentOffset';
		final dynamicVertex = program.storage ? -1 : vertexOffset, dynamicFragment = program.storage ? -1 : fragmentOffset;
		if (group != boundGroup || groupKey != boundGroupKey)
		{
			if (!bindGroupAt(draw, group, dynamicVertex, dynamicFragment)) return false;
			boundGroup = group;
			boundGroupKey = groupKey;
		}
		final vertices = new StringBuf();
		for (location in program.locations)
		{
			final input = stage.vertices[location];
			vertices.add('${input.buffer.id}:${input.offset}/');
		}
		final vertexKey = vertices.toString();
		if (vertexKey != boundVertices)
		{
			var slot = 0;
			for (location in program.locations)
			{
				final input = stage.vertices[location];
				if (!FlightRaw.setWgpuCustomDrawVertexBuffer(draw, slot++, input.buffer.buffer, Int64.ofInt(input.offset))) return false;
			}
			boundVertices = vertexKey;
		}
		if (stage.index.buffer != boundIndex)
		{
			if (!FlightRaw.setWgpuCustomDrawIndexBuffer(draw, stage.index.buffer, 0, Int64.ofInt(0))) return false;
			boundIndex = stage.index.buffer;
		}
		var x = 0, y = 0, right = width, bottom = height;
		final scissor = stage.scissor;
		if (scissor != null)
		{
			x = Std.int(Math.max(0, Math.min(width, scissor[0])));
			y = Std.int(Math.max(0, Math.min(height, scissor[1])));
			right = Std.int(Math.max(x, Math.min(width, scissor[0] + scissor[2])));
			bottom = Std.int(Math.max(y, Math.min(height, scissor[1] + scissor[3])));
			if (right == x || bottom == y) return true;
		}
		final scissorKey = '$x,$y,$right,$bottom';
		if (scissorKey != boundScissor)
		{
			if (!FlightRaw.setWgpuCustomDrawScissorRect(draw, x, y, right - x, bottom - y)) return false;
			boundScissor = scissorKey;
		}
		if (depthStencil && stencilTested(stage) && stage.stencilReference != boundReference)
		{
			if (!FlightRaw.setWgpuCustomDrawStencilReference(draw, stage.stencilReference)) return false;
			boundReference = stage.stencilReference;
		}
		return FlightRaw.drawWgpuCustomIndexed(draw, stage.count, 1, stage.first, 0, program.storage ? vertexOffset : 0);
	}

	private static function compareCode(mode:Int):Int
	{
		// Context3DCompareMode order: always, equal, greater, greaterEqual, less, lessEqual, never, notEqual.
		return switch (mode)
		{
			case 0: 0;
			case 1: 5;
			case 2: 3;
			case 3: 4;
			case 4: 1;
			case 5: 2;
			case 6: 7;
			case 7: 6;
			default: 0;
		};
	}

	#if cpp @:unreflective #end
	public function read(x:Int, y:Int, readWidth:Int, readHeight:Int, output:MutableData, length:Int):Bool
	{
		return flush() && FlightRaw.readWgpuTexture(device, texture, 0, x, y, 0, readWidth, readHeight, 1, FlightRaw.mutableData(output), length);
	}

	public function composite(pass:FlightDesktopRenderPassHandle, x:Int, y:Int, compositeWidth:Int, compositeHeight:Int):Bool
	{
		if (compositeWidth <= 0 || compositeHeight <= 0) return true;
		#if openfl_flight_stage3d_wgpu_stock_timing
		final start = haxe.Timer.stamp();
		final drawn = compositeTimed(pass, x, y, compositeWidth, compositeHeight);
		Stage3DWgpuStock.mark(7, start);
		return drawn;
	}

	private function compositeTimed(pass:FlightDesktopRenderPassHandle, x:Int, y:Int, compositeWidth:Int, compositeHeight:Int):Bool
	{
		#end
		final draw = FlightRaw.beginWgpuCustomDraw(FlightRaw.fromNative(pass));
		if (draw == null) return false;
		var drawn = false;
		if (compositePipeline == null)
		{
			final descriptor = FlightRaw.createWgpuRenderPipelineDescriptor(compositeModule, "vs_main",
				"fs_main");
			FlightRaw.appendWgpuRenderPipelineBindGroupLayout(descriptor, compositeLayout);
			compositePipeline = FlightRaw.createWgpuCustomDrawRenderPipeline(draw, descriptor);
			FlightRaw.freeWgpuRenderPipelineDescriptor(descriptor);
			if (compositePipeline != null) Stage3DWgpuStock.pipelines++;
		}
		if (compositePipeline != null)
			drawn = FlightRaw.setWgpuCustomDrawPipeline(draw, compositePipeline) && FlightRaw.setWgpuCustomDrawBindGroup(draw, 0, compositeGroup, null, 0)
				&& Stage3DWgpuStock.compositeDraw(draw, x, y, compositeWidth, compositeHeight);
		drawn = FlightRaw.endWgpuCustomDraw(draw) && drawn;
		FlightRaw.freeWgpuCustomDraw(draw);
		Stage3DWgpuStock.customDraws++;
		return drawn;
	}

	public function close():Void
	{
		if (recording == this) recording = null;
		pending.resize(0);
		if (arenaBuffer != null) FlightRaw.freeWgpuBuffer(arenaBuffer);
		arenaBuffer = null;
		if (compositeGroup != null) FlightRaw.freeWgpuBindGroup(compositeGroup);
		if (view != null) FlightRaw.freeWgpuTextureView(view);
		if (target != null) FlightRaw.freeWgpuCustomRenderTarget(target);
		if (depthTexture != null) FlightRaw.freeWgpuTextureHandle(depthTexture);
		if (ownsTexture && texture != null) FlightRaw.freeWgpuTextureHandle(texture);
		compositeGroup = null;
		view = null;
		target = null;
		depthTexture = null;
		texture = null;
	}
}

/** The Abi surfaces the Stage3DWgpu* classes call, implemented on the classes above. **/
@:noCompletion
#if cpp @:cppInclude("flight_ffi.h") #end
class StockLayerAbi
{
	public static function create(state:WgpuRenderState, width:Int, height:Int):StockLayer
		return createConfigured(state, width, height, 0, false);

	public static function createConfigured(state:WgpuRenderState, width:Int, height:Int, samples:Int, depthStencil:Bool):StockLayer
	{
		// Flight's texture targets antialias by 2x supersampling; this path renders one sample.
		if (samples > 1) Stage3DWgpuStock.ignoredStates++;
		return new StockLayer(Stage3DWgpuStock.state(state), width, height, depthStencil);
	}

	public static function createTexture(state:WgpuRenderState, texture:Dynamic, side:Int, depthStencil:Bool):StockLayer
	{
		// A caller-owned target attaches mip 0, layer 0: a 2D texture, not a cube face.
		final stock:StockTexture = texture;
		if (stock == null || stock.cube || side != 0) return null;
		return new StockLayer(Stage3DWgpuStock.state(state), stock.width, stock.height, depthStencil, stock.handle);
	}

	#if cpp @:unreflective #end
	public static function clearMasked(state:WgpuRenderState, layer:StockLayer, red:Float, green:Float, blue:Float, alpha:Float, depth:Float,
		stencil:Int, mask:Int):Bool return layer.clear(red, green, blue, alpha, depth, stencil, mask);

	#if cpp @:unreflective #end
	public static function clear(state:WgpuRenderState, layer:StockLayer, red:Float, green:Float, blue:Float, alpha:Float):Bool
		return layer.clear(red, green, blue, alpha, 1, 0, Context3DClearMask.COLOR);

	public static function destroy(layer:StockLayer):Void layer.close();

	public static function read(state:WgpuRenderState, layer:StockLayer, output:MutableData, length:Int):Bool
		return layer.read(0, 0, layer.width, layer.height, output, length);

	#if cpp @:unreflective #end
	public static function readRegion(state:WgpuRenderState, layer:StockLayer, x:Int, y:Int, width:Int, height:Int, output:MutableData, length:Int):Bool
		return layer.read(x, y, width, height, output, length);

	public static function maxSize(state:WgpuRenderState):Int return 8192;

	#if cpp @:unreflective #end
	public static function composite(pass:FlightDesktopRenderPassHandle, layer:StockLayer, x:Int, y:Int, width:Int, height:Int):Bool
		return layer.composite(pass, x, y, width, height);
}

@:noCompletion
#if cpp @:cppInclude("flight_ffi.h") #end
class StockBufferAbi
{
	public static function create(state:WgpuRenderState, capacity:Int, index:Bool):StockBuffer
		return new StockBuffer(Stage3DWgpuStock.state(state), capacity, index);

	public static function upload(buffer:StockBuffer, bytes:ConstData, length:Int):Bool
		return length <= buffer.capacity && Stage3DWgpuStock.writeBuffer(buffer.device, buffer.buffer, FlightRaw.constData(bytes), length);

	public static function destroy(buffer:StockBuffer):Void FlightRaw.freeWgpuBuffer(buffer.buffer);
}

@:noCompletion
#if cpp @:cppInclude("flight_ffi.h") #end
class StockTextureAbi
{
	public static function create(state:WgpuRenderState, width:Int, height:Int):StockTexture
		return createStorage(state, width, height, false, false);

	public static function upload(texture:StockTexture, bytes:ConstData, length:Int):Bool
		return bytes != null && texture.write(FlightRaw.copyData(bytes, length), length, 0, 0, false);

	public static function createStorage(state:WgpuRenderState, width:Int, height:Int, cube:Bool, mipmaps:Bool):StockTexture
		return new StockTexture(Stage3DWgpuStock.state(state), width, height, cube, mipmaps);

	#if cpp @:unreflective #end
	public static function uploadLevel(texture:StockTexture, bytes:ConstData, length:Int, side:Int, level:Int, bgra:Bool):Bool
		return bytes != null && texture.write(FlightRaw.copyData(bytes, length), length, side, level, bgra);

	public static function generateMipmaps(state:WgpuRenderState, texture:StockTexture):Bool
		return FlightRaw.generateWgpuTextureMipmaps(Stage3DWgpuStock.state(state), texture.handle);

	public static function supportsBc(state:WgpuRenderState, alpha:Bool):Bool return true;

	#if cpp @:unreflective #end
	public static function uploadBc(state:WgpuRenderState, texture:StockTexture, bytes:ConstData, length:Int, levels:Int, alpha:Bool):Bool
		return bytes != null && texture.writeBlocks(FlightRaw.copyData(bytes, length), length, levels, alpha);

	public static function destroy(texture:StockTexture):Void texture.close();
}

@:noCompletion
#if cpp @:cppInclude("flight_ffi.h") #end
class StockProgramAbi
{
	public static function createProgram(state:WgpuRenderState, vertex:ConstData, vertexLength:Int, fragment:ConstData, fragmentLength:Int):StockProgram
	{
		return new StockProgram(Stage3DWgpuStock.state(state), text(vertex, vertexLength), text(fragment, fragmentLength));
	}

	private static function text(bytes:ConstData, length:Int):String
	{
		// The caller's bytes are not NUL-terminated, so decode exactly length bytes.
		return FlightRaw.copyData(bytes, length).getString(0, length);
	}

	public static function destroyProgram(program:StockProgram):Void program.close();
}

@:noCompletion
#if cpp @:cppInclude("flight_ffi.h") #end
class StockDrawAbi
{
	public static function create(index:Dynamic, first:Int, count:Int):StockDraw
	{
		final buffer:StockBuffer = index;
		if (first < 0 || count <= 0 || (first + count) * 2 > buffer.capacity) return null;
		return new StockDraw(buffer, first, count);
	}

	#if cpp @:unreflective #end
	public static function raster(draw:StockDraw, colorMask:Int, cull:Int, scissor:Bool, x:Int, y:Int, width:Int, height:Int):Bool
	{
		draw.colorMask = colorMask;
		draw.cull = cull;
		draw.scissor = scissor ? [x, y, width, height] : null;
		return true;
	}

	#if cpp @:unreflective #end
	public static function depthStencil(draw:StockDraw, depthWrite:Bool, depthCompare:Int, stencilCompare:Int, reference:Int, readMask:Int,
			writeMask:Int, frontActions:Int, backActions:Int):Bool
	{
		draw.depthWrite = depthWrite;
		draw.depthCompare = depthCompare;
		draw.stencilCompare = stencilCompare;
		draw.stencilReference = reference & 0xff;
		draw.stencilReadMask = readMask;
		draw.stencilWriteMask = writeMask;
		draw.stencilFront = frontActions;
		draw.stencilBack = backActions;
		return true;
	}

	#if cpp @:unreflective #end
	public static function vertex(draw:StockDraw, buffer:Dynamic, location:Int, offset:Int, stride:Int, format:Int):Bool
	{
		if (format < 1 || format > 5 || offset & 3 != 0) return false;
		final input:StockVertex = {buffer: (buffer : StockBuffer), offset: offset, stride: stride, format: format - 1};
		draw.vertices[location] = input;
		return true;
	}

	public static function texture(draw:StockDraw, texture:Dynamic, repeatU:Bool, repeatV:Bool, linear:Bool):Bool
		return textureSampler(draw, texture, repeatU, repeatV, linear, 0, 1);

	#if cpp @:unreflective #end
	public static function textureSampler(draw:StockDraw, texture:Dynamic, repeatU:Bool, repeatV:Bool, linear:Bool, mipFilter:Int,
			anisotropy:Int):Bool
	{
		// One stock address mode covers both axes; anisotropy has no stock sampler field.
		if (repeatU != repeatV || anisotropy > 1) Stage3DWgpuStock.ignoredStates++;
		final sampled:StockSampled = {texture: (texture : StockTexture), repeat: repeatU, linear: linear, mip: mipFilter};
		draw.textures.push(sampled);
		return true;
	}

	#if cpp @:unreflective #end
	public static function submit(state:WgpuRenderState, target:Dynamic, program:Dynamic, draw:StockDraw, vertex:Bytes, vertexLength:Int,
			fragment:Bytes, fragmentLength:Int, source:Int, destination:Int):Bool
	{
		final layer:StockLayer = target;
		return layer.submit(program, draw, vertex, vertexLength, fragment, fragmentLength, source, destination);
	}

	public static function destroy(draw:StockDraw):Void {}
}

private typedef NativePtr = #if hl hl.Bytes #else cpp.Star<cpp.Void> #end;
#end
