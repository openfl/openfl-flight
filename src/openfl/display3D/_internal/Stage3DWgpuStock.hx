package openfl.display3D._internal;

#if (openfl_flight_stage3d_wgpu_stock && hl)
import flight.WgpuRenderState;
import flight._hl.NativeStringFfi;
import flight._hl.raw.RawA;
import flight._hl.raw.RawB;
import flight._hl.raw.RawC1;
import flight._hl.raw.RawD;
import flight._hl.raw.RawE;
import flight._hl.raw.RawF;
import flight._hl.raw.RawG0;
import flight._hl.raw.RawS1;
import flight._hl.raw.RawW;
import haxe.Int64;
import haxe.io.Bytes;
import openfl.display._internal.FlightDesktopFrame.FlightDesktopRenderPassHandle;

private typedef ShaderModule = hl.Abstract<"FlightWgpuShaderModule">;
private typedef Buffer = hl.Abstract<"FlightWgpuBuffer">;
private typedef BindGroupLayout = hl.Abstract<"FlightWgpuBindGroupLayout">;
private typedef BindGroupLayoutDescriptor = hl.Abstract<"FlightWgpuBindGroupLayoutDescriptor">;
private typedef BindGroup = hl.Abstract<"FlightWgpuBindGroup">;
private typedef BindGroupDescriptor = hl.Abstract<"FlightWgpuBindGroupDescriptor">;
private typedef Sampler = hl.Abstract<"FlightWgpuSampler">;
private typedef TextureView = hl.Abstract<"FlightWgpuTextureView">;
private typedef Pipeline = hl.Abstract<"FlightWgpuRenderPipeline">;
private typedef PipelineDescriptor = hl.Abstract<"FlightWgpuRenderPipelineDescriptor">;
private typedef CustomDraw = hl.Abstract<"FlightWgpuCustomDrawHandle">;

/**
	Development lane (`-D openfl_flight_stage3d_wgpu_stock`, HashLink): Stage3D on WGPU through
	stock Flight C functions called from Haxe. AGAL becomes GLSL through the carried converter, GLSL
	becomes WGSL through Flight's `flight_translate_glsl_to_wgsl`, and draws run as Flight custom
	draws with caller buffers, textures, samplers, bind groups and pipelines.

	Stock Flight 97fe0b0f has no C call for three things this path needs, so
	`native/desktop-stage3d-stock` supplies them meanwhile: a render pass target for a texture render
	target, a sampleable texture handle for it, and texture readback. Features with no stock path are
	listed in `agents/flight-stage3d-stock.md` with what this path does instead.
**/
@:noCompletion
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

	public static inline function state(value:WgpuRenderState):hl.Bytes return cast value;

	public static function cString(value:String):hl.Bytes return @:privateAccess value.toUtf8();

	public static function module(device:hl.Bytes, wgsl:String):ShaderModule
	{
		final created = RawC1.createWgpuShaderModule(device, cString(wgsl));
		if (created == null) throw new openfl.errors.IllegalOperationError("Flight refused the Stage3D WGSL module.");
		return created;
	}

	public static function translate(glsl:String, fragment:Bool):String
	{
		final source = cString(glsl);
		final translated = flight._hl._fn.GlslToWgsl.translateGlslToWgsl(source, fragment ? flight.GlslShaderStage.Fragment : flight.GlslShaderStage.Vertex);
		if (translated == null)
		{
			final reason = flight._hl._fn.GlslToWgsl.explainGlslToWgsl(source, fragment ? flight.GlslShaderStage.Fragment : flight.GlslShaderStage.Vertex);
			final text = reason == null ? "unknown" : @:privateAccess String.fromUTF8(reason);
			if (reason != null) NativeStringFfi.freeString(reason);
			throw new openfl.errors.IllegalOperationError('Flight could not translate Stage3D GLSL: $text');
		}
		final wgsl = @:privateAccess String.fromUTF8(translated);
		NativeStringFfi.freeString(translated);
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

	private static var probedDevice:hl.Bytes;
	private static var probedStorage = false;

	/**
		Whether the device accepts read-only storage buffers in the vertex stage with the flat instance
		varying `instanceStage` adds. Flight exposes no such capability, so the first call per device
		opens a pass on a 1x1 target and tries a probe pipeline. Must run outside any pass.
		`-D openfl_flight_stage3d_wgpu_stock_dynamic_offsets` forces the dynamic-offset fallback.
	**/
	public static function vertexStorage(device:hl.Bytes):Bool
	{
		#if openfl_flight_stage3d_wgpu_stock_dynamic_offsets
		return false;
		#else
		if (probedDevice == device) return probedStorage;
		probedDevice = device;
		probedStorage = false;
		final created = RawC1.createWgpuTextureRenderTarget(device, 1, 1, 0, 0, 1);
		if (created == null) return false;
		final shared = RawW.wgpuTextureRenderTargetIntoRef(created);
		final target = StockNative.renderTarget(shared);
		final probe = RawC1.createWgpuShaderModule(device, cString(STORAGE_PROBE));
		final layoutDescriptor = RawC1.createWgpuBindGroupLayoutDescriptor();
		RawA.appendWgpuBindGroupLayoutBuffer(layoutDescriptor, 0, 3, true, false);
		final layout = RawC1.createWgpuBindGroupLayout(device, layoutDescriptor);
		RawF.freeWgpuBindGroupLayoutDescriptor(layoutDescriptor);
		if (target != null && probe != null && layout != null)
		{
			final pass = RawB.beginWgpuRenderPass(device, target, null);
			if (pass != null)
			{
				final draw = RawB.beginWgpuCustomDraw(pass);
				if (draw != null)
				{
					final descriptor = RawC1.createWgpuRenderPipelineDescriptor(probe, cString("vs_main"), cString("fs_main"));
					RawA.appendWgpuRenderPipelineBindGroupLayout(descriptor, layout);
					final pipeline = RawC1.createWgpuCustomDrawRenderPipeline(draw, descriptor);
					RawF.freeWgpuRenderPipelineDescriptor(descriptor);
					probedStorage = pipeline != null;
					if (pipeline != null) RawF.freeWgpuRenderPipeline(pipeline);
					RawE.endWgpuCustomDraw(draw);
					RawF.freeWgpuCustomDraw(draw);
				}
				RawE.endWgpuRenderPass(pass);
				RawF.freeWgpuRenderPassHandle(pass);
			}
		}
		if (layout != null) RawF.freeWgpuBindGroupLayout(layout);
		if (probe != null) RawF.freeWgpuShaderModule(probe);
		if (target != null) StockNative.renderTargetFree(target);
		RawD.destroyWgpuTextureRenderTargetRef(shared);
		RawF.freeWgpuTextureRenderTargetRef(shared);
		return probedStorage;
		#end
	}

	public static final STORAGE_PROBE = "
struct OpenFLProbe { value: vec4<f32> };
struct OpenFLProbed { @builtin(position) position: vec4<f32>, @location(8) @interpolate(flat) instance: u32 };
@group(0) @binding(0) var<storage, read> openflProbe: array<OpenFLProbe>;
@vertex fn vs_main(@builtin(instance_index) instance: u32) -> OpenFLProbed {
    var probed: OpenFLProbed;
    probed.position = openflProbe[instance].value;
    probed.instance = instance;
    return probed;
}
@fragment fn fs_main(@location(8) @interpolate(flat) instance: u32) -> @location(0) vec4<f32> {
    return openflProbe[instance].value;
}
";

	public static function bytesPointer(bytes:Bytes):hl.Bytes return bytes.getData().bytes;

	public static function createBuffer(device:hl.Bytes, length:Int, usage:Int):Buffer
	{
		final size = (Std.int(Math.max(4, length)) + 3) & ~3;
		final buffer = RawC1.createWgpuBuffer(device, Int64.ofInt(size), usage);
		if (buffer == null) throw new openfl.errors.Error("Flight refused a Stage3D buffer.");
		return buffer;
	}

	public static function writeBuffer(device:hl.Bytes, buffer:Buffer, bytes:hl.Bytes, length:Int):Bool
	{
		if (length == 0) return true;
		if (length & 3 == 0) return RawW.writeWgpuBuffer(device, buffer, Int64.ofInt(0), bytes, length);
		final padded = Bytes.alloc((length + 3) & ~3);
		padded.getData().bytes.blit(0, bytes, 0, length);
		return RawW.writeWgpuBuffer(device, buffer, Int64.ofInt(0), bytesPointer(padded), padded.length);
	}

	private static final samplers = new Map<String, Sampler>();
	private static var samplerDevice:hl.Bytes;

	public static function sampler(device:hl.Bytes, linear:Bool, mip:Int, repeat:Bool):Sampler
	{
		if (samplerDevice != device)
		{
			for (cached in samplers) RawF.freeWgpuSampler(cached);
			samplers.clear();
			samplerDevice = device;
		}
		final key = '$linear/$mip/$repeat';
		var cached = samplers[key];
		if (cached == null)
		{
			cached = RawC1.createWgpuSampler(device, linear ? 1 : 0, mip == 2 ? 1 : 0, repeat ? 1 : 0);
			if (cached == null) throw new openfl.errors.Error("Flight refused a Stage3D sampler.");
			samplers[key] = cached;
		}
		return cached;
	}

	public static function bindGroup(device:hl.Bytes, layout:BindGroupLayout, entries:Array<StockBinding>):BindGroup
	{
		final descriptor = RawC1.createWgpuBindGroupDescriptor(layout);
		for (entry in entries)
		{
			final appended = switch (entry)
			{
				case UniformBuffer(binding, buffer, size): RawA.appendWgpuBindGroupBuffer(descriptor, binding, buffer, Int64.ofInt(0), Int64.ofInt(size));
				case BufferRange(binding, buffer, offset, size): RawA.appendWgpuBindGroupBuffer(descriptor, binding, buffer, Int64.ofInt(offset), Int64.ofInt(size));
				case View(binding, view): RawA.appendWgpuBindGroupTextureView(descriptor, binding, view);
				case Filter(binding, value): RawA.appendWgpuBindGroupSampler(descriptor, binding, value);
			}
			if (!appended)
			{
				RawF.freeWgpuBindGroupDescriptor(descriptor);
				throw new openfl.errors.Error("Flight refused a Stage3D bind group entry.");
			}
		}
		final group = RawC1.createWgpuBindGroup(device, descriptor);
		RawF.freeWgpuBindGroupDescriptor(descriptor);
		if (group == null) throw new openfl.errors.Error("Flight refused a Stage3D bind group.");
		return group;
	}

	/** Packs a placement into a draw's first vertex and first instance, read back by `COMPOSITE`. **/
	public static function compositeDraw(draw:CustomDraw, x:Int, y:Int, width:Int, height:Int):Bool
	{
		if (x < -16384 || y < -16384 || x > 16383 || y > 16383 || width <= 0 || height <= 0 || width > 0xFFFF || height > 0xFFFF)
			return false;
		final packed = ((x + 16384) << 15) | (y + 16384);
		return RawD.drawWgpuCustom(draw, 3, 1, packed << 2, (width << 16) | height);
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
	public function encode(registers:hl.Bytes, length:Int):Bytes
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
						if (source < floats) bytes.setFloat(at, registers.getF32(source * 4));
					}
					component++;
				}
		}
		return bytes;
	}
}

@:noCompletion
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

	public function new(device:hl.Bytes, vertex:String, fragment:String)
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
		final descriptor = RawC1.createWgpuBindGroupLayoutDescriptor();
		var appended = true;
		// Storage arrays bind whole; uniform buffers take a dynamic offset per draw.
		if (vertexUniforms.size > 0) appended = appended && RawA.appendWgpuBindGroupLayoutBuffer(descriptor, 0, 3, storage, !storage);
		if (fragmentUniforms.size > 0) appended = appended && RawA.appendWgpuBindGroupLayoutBuffer(descriptor, 1, 3, storage, !storage);
		for (texture in textures)
		{
			appended = appended && RawA.appendWgpuBindGroupLayoutTexture(descriptor, texture.binding, 3, texture.cube ? 2 : 0);
			appended = appended && RawA.appendWgpuBindGroupLayoutSampler(descriptor, texture.binding + 1, 3, true);
		}
		layout = appended ? RawC1.createWgpuBindGroupLayout(device, descriptor) : null;
		RawF.freeWgpuBindGroupLayoutDescriptor(descriptor);
		if (layout == null)
		{
			RawF.freeWgpuShaderModule(module);
			throw new openfl.errors.IllegalOperationError("Flight refused the Stage3D bind group layout.");
		}
	}

	public function close():Void
	{
		for (pipeline in pipelines) RawF.freeWgpuRenderPipeline(pipeline);
		pipelines.clear();
		RawF.freeWgpuBindGroupLayout(layout);
		RawF.freeWgpuShaderModule(module);
	}
}

@:noCompletion
class StockBuffer
{
	public final device:hl.Bytes;
	public final buffer:Buffer;
	public final capacity:Int;
	public final id:Int;

	private static var nextId = 0;

	public function new(device:hl.Bytes, capacity:Int, index:Bool)
	{
		id = nextId++;
		this.device = device;
		this.capacity = capacity;
		buffer = Stage3DWgpuStock.createBuffer(device, capacity, index ? 2 : 1);
	}
}

@:noCompletion
class StockTexture
{
	public final device:hl.Bytes;
	public final handle:hl.Bytes;
	public final view:TextureView;
	public final baseView:TextureView;
	public final width:Int;
	public final height:Int;
	public final cube:Bool;
	public final levels:Int;
	public final id:Int;

	private static var nextId = 0;

	public function new(device:hl.Bytes, width:Int, height:Int, cube:Bool, mipmaps:Bool)
	{
		id = nextId++;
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
		final descriptor = RawC1.createWgpuTextureDescriptor(width, height);
		RawS1.setWgpuTextureDescriptorFormat(descriptor, 0);
		if (cube)
		{
			RawS1.setWgpuTextureDescriptorDimension(descriptor, 2);
			RawS1.setWgpuTextureDescriptorDepthOrArrayLayers(descriptor, 6);
		}
		RawS1.setWgpuTextureDescriptorMipLevelCount(descriptor, levels);
		handle = RawC1.createWgpuTexture(device, descriptor);
		RawF.freeWgpuTextureDescriptor(descriptor);
		if (handle == null) throw new openfl.errors.Error("Flight refused a Stage3D texture.");
		view = RawC1.createWgpuTextureView(device, handle, cube ? 2 : 0, 0, 0, 0, 0);
		baseView = RawC1.createWgpuTextureView(device, handle, cube ? 2 : 0, 0, 1, 0, 0);
		if (view == null || baseView == null) throw new openfl.errors.Error("Flight refused a Stage3D texture view.");
	}

	public function write(rgba:hl.Bytes, length:Int, side:Int, level:Int, bgra:Bool):Bool
	{
		if (rgba == null || side < 0 || level < 0 || side >= (cube ? 6 : 1) || level >= levels) return false;
		final levelWidth = Std.int(Math.max(1, width >> level));
		final levelHeight = Std.int(Math.max(1, height >> level));
		final required = levelWidth * levelHeight * 4;
		if (length < required) return false;
		var source = rgba;
		if (bgra)
		{
			final swapped = Bytes.alloc(required);
			final target = swapped.getData().bytes;
			var index = 0;
			while (index < required)
			{
				target[index] = rgba[index + 2];
				target[index + 1] = rgba[index + 1];
				target[index + 2] = rgba[index];
				target[index + 3] = rgba[index + 3];
				index += 4;
			}
			source = target;
		}
		return RawW.writeWgpuTexture(device, handle, level, 0, 0, side, levelWidth, levelHeight, 1, source, required, levelWidth * 4, levelHeight);
	}

	/** BC1/BC3 blocks decoded on the CPU: stock Flight 97fe0b0f has no caller BC upload. **/
	public function writeBlocks(blocks:hl.Bytes, length:Int, mipCount:Int, alpha:Bool):Bool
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
					if (!write(Stage3DWgpuStock.bytesPointer(rgba), rgba.length, side, level, false)) return false;
				}
				offset += size;
			}
		return offset == length;
	}

	private static function decodeBlock(source:hl.Bytes, at:Int, alpha:Bool, output:Bytes, width:Int, height:Int, left:Int, top:Int):Void
	{
		final alphas = new Array<Int>();
		var alphaBits = Int64.ofInt(0);
		if (alpha)
		{
			final a0 = source[at];
			final a1 = source[at + 1];
			alphas.push(a0);
			alphas.push(a1);
			if (a0 > a1) for (step in 1...7) alphas.push(Std.int(((7 - step) * a0 + step * a1) / 7));
			else
			{
				for (step in 1...5) alphas.push(Std.int(((5 - step) * a0 + step * a1) / 5));
				alphas.push(0);
				alphas.push(255);
			}
			for (index in 0...6) alphaBits = Int64.or(alphaBits, Int64.shl(Int64.ofInt(source[at + 2 + index]), index * 8));
			at += 8;
		}
		final c0 = source[at] | (source[at + 1] << 8);
		final c1 = source[at + 2] | (source[at + 3] << 8);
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
		final indices = source[at + 4] | (source[at + 5] << 8) | (source[at + 6] << 16) | (source[at + 7] << 24);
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
		RawF.freeWgpuTextureView(view);
		RawF.freeWgpuTextureView(baseView);
		RawF.freeWgpuTextureHandle(handle);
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
class StockDraw
{
	public final index:StockBuffer;
	public final first:Int;
	public final count:Int;
	public var cull = 3;
	public var scissor:Array<Int>;
	public var depthWrite = false;
	public var depthCompare = 0;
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
	Clear(offset:Int, mode:Int);
	Draw(program:StockProgram, key:String, draw:StockDraw, textures:Array<StockBinding>, textureKey:String, vertexOffset:Int,
		fragmentOffset:Int, blend:Int);
}


@:noCompletion
class StockLayer
{
	public final device:hl.Bytes;
	public final width:Int;
	public final height:Int;
	public final depthStencil:Bool;
	private var target:hl.Bytes;
	private var renderTarget:hl.Bytes;
	public var texture(default, null):hl.Bytes;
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

	private static var clearModule:ShaderModule;
	private static var clearLayout:BindGroupLayout;
	private static var clearDevice:hl.Bytes;
	private static final clearPipelines = new Map<Int, Pipeline>();
	private static var compositeModule:ShaderModule;
	private static var compositeLayout:BindGroupLayout;
	private static var compositePipeline:Pipeline;

	public function new(device:hl.Bytes, width:Int, height:Int, depthStencil:Bool)
	{
		this.device = device;
		this.width = width;
		this.height = height;
		this.depthStencil = depthStencil;
		final created = RawC1.createWgpuTextureRenderTarget(device, width, height, 0, 0, 1);
		if (created == null) throw new openfl.errors.Error("Flight refused a Stage3D render target.");
		target = RawW.wgpuTextureRenderTargetIntoRef(created);
		renderTarget = StockNative.renderTarget(target);
		texture = StockNative.renderTargetTexture(device, target);
		if (renderTarget == null || texture == null) throw new openfl.errors.Error("Unable to target the Stage3D render target.");
		view = RawC1.createWgpuTextureView(device, texture, 0, 0, 1, 0, 1);
		prepareShared(device);
		compositeGroup = Stage3DWgpuStock.bindGroup(device, compositeLayout,
			[View(0, view), Filter(1, Stage3DWgpuStock.sampler(device, true, 0, false))]);
	}

	private static function prepareShared(device:hl.Bytes):Void
	{
		if (clearDevice == device) return;
		clearDevice = device;
		clearPipelines.clear();
		compositePipeline = null;
		clearModule = Stage3DWgpuStock.module(device, Stage3DWgpuStock.CLEAR);
		var descriptor = RawC1.createWgpuBindGroupLayoutDescriptor();
		RawA.appendWgpuBindGroupLayoutBuffer(descriptor, 0, 3, false, true);
		clearLayout = RawC1.createWgpuBindGroupLayout(device, descriptor);
		RawF.freeWgpuBindGroupLayoutDescriptor(descriptor);
		compositeModule = Stage3DWgpuStock.module(device, Stage3DWgpuStock.COMPOSITE);
		descriptor = RawC1.createWgpuBindGroupLayoutDescriptor();
		RawA.appendWgpuBindGroupLayoutTexture(descriptor, 0, 2, 0);
		RawA.appendWgpuBindGroupLayoutSampler(descriptor, 1, 2, true);
		compositeLayout = RawC1.createWgpuBindGroupLayout(device, descriptor);
		RawF.freeWgpuBindGroupLayoutDescriptor(descriptor);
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

	public function clear(red:Float, green:Float, blue:Float, alpha:Float, depth:Float, mask:Int):Bool
	{
		final color = mask & Context3DClearMask.COLOR != 0;
		final clearDepth = mask & Context3DClearMask.DEPTH != 0 && depthStencil;
		if (mask & Context3DClearMask.STENCIL != 0) Stage3DWgpuStock.ignoredStates++;
		if (!color && !clearDepth) return true;
		final values = Bytes.alloc(32);
		if (color)
		{
			values.setFloat(0, red);
			values.setFloat(4, green);
			values.setFloat(8, blue);
			values.setFloat(12, alpha);
		}
		values.setFloat(16, depth);
		pending.push(Clear(reserve(values), (color ? 1 : 0) | (clearDepth ? 2 : 0)));
		return true;
	}

	public function submit(program:StockProgram, draw:StockDraw, vertex:hl.Bytes, vertexLength:Int, fragment:hl.Bytes, fragmentLength:Int,
			source:Int, destination:Int):Bool
	{
		#if openfl_flight_stage3d_wgpu_stock_timing
		final start = haxe.Timer.stamp();
		final submitted = submitTimed(program, draw, vertex, vertexLength, fragment, fragmentLength, source, destination);
		Stage3DWgpuStock.mark(0, start);
		return submitted;
	}

	private function submitTimed(program:StockProgram, draw:StockDraw, vertex:hl.Bytes, vertexLength:Int, fragment:hl.Bytes,
			fragmentLength:Int, source:Int, destination:Int):Bool
	{
		#end
		Stage3DWgpuStock.draws++;
		if (draw.cull == 2) return true;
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
		final blend = blendPreset(source, destination);
		final key = new StringBuf();
		key.add(blend);
		key.add(draw.cull);
		key.add(depthStencil ? (draw.depthWrite ? "w" : "r") + draw.depthCompare : "-");
		for (location in program.locations)
		{
			final input = draw.vertices[location];
			if (input == null) return false;
			key.add('/$location:${input.stride}:${input.format}');
		}
		pending.push(Draw(program, key.toString(), draw, textures, textureKey.toString(), vertexOffset, fragmentOffset, blend));
		return true;
	}

	private static function blendPreset(source:Int, destination:Int):Int
	{
		// Stock custom pipelines take replace, premultiplied or straight alpha only.
		final one = cast Context3DBlendFactor.ONE;
		final zero = cast Context3DBlendFactor.ZERO;
		final sourceAlpha = cast Context3DBlendFactor.SOURCE_ALPHA;
		final oneMinusSourceAlpha = cast Context3DBlendFactor.ONE_MINUS_SOURCE_ALPHA;
		if (source == one && destination == zero) return 0;
		if (source == one && destination == oneMinusSourceAlpha) return 1;
		if (source == sourceAlpha && destination == oneMinusSourceAlpha) return 2;
		Stage3DWgpuStock.blendFallbacks++;
		return destination == zero ? 0 : source == one ? 1 : 2;
	}

	/**
		Uploads the pending uniforms as one buffer, makes one bind group per program and texture set,
		then records the pending clears and draws into one Flight pass on this target. Buffers and
		bind groups must exist before the pass opens: Flight refuses them while a pass borrows state.
	**/
	public function flush():Bool
	{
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
			if (arenaBuffer != null) RawF.freeWgpuBuffer(arenaBuffer);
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
				case Clear(_, _):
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
		final pass = RawB.beginWgpuRenderPass(device, renderTarget, null);
		if (pass == null)
		{
			for (group in groups) RawF.freeWgpuBindGroup(group);
			return false;
		}
		Stage3DWgpuStock.passes++;
		final draw = RawB.beginWgpuCustomDraw(pass);
		var recorded = draw != null;
		if (recorded)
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
			for (command in commands)
			{
				recorded = switch (command)
				{
					case Clear(offset, mode): recordClear(draw, groups["clear"], offset, mode);
					case Draw(program, key, stage, _, textureKey, vertexOffset, fragmentOffset, blend):
						recordDraw(draw, program, key, stage, groups[textureKey], vertexOffset, fragmentOffset, blend);
				}
				if (!recorded) break;
			}
			#if openfl_flight_stage3d_wgpu_stock_timing
			time = Stage3DWgpuStock.mark(4, time);
			#end
			recorded = RawE.endWgpuCustomDraw(draw) && recorded;
			RawF.freeWgpuCustomDraw(draw);
			#if openfl_flight_stage3d_wgpu_stock_timing
			time = Stage3DWgpuStock.mark(5, time);
			#end
		}
		final ended = RawE.endWgpuRenderPass(pass);
		RawF.freeWgpuRenderPassHandle(pass);
		#if openfl_flight_stage3d_wgpu_stock_timing
		time = Stage3DWgpuStock.mark(6, time);
		if (Stage3DWgpuStock.syncAfterFlush)
		{
			final pixel = Bytes.alloc(4);
			StockNative.readTexture(device, texture, 0, 0, 1, 1, Stage3DWgpuStock.bytesPointer(pixel), 4);
			time = Stage3DWgpuStock.mark(8, time);
		}
		#end
		// Recorded commands own clones of what they use, so the bind groups can go now.
		for (group in groups) RawF.freeWgpuBindGroup(group);
		return recorded && ended;
	}

	private static function bindGroupAt(draw:CustomDraw, group:BindGroup, first:Int, second:Int):Bool
	{
		var count = 0;
		if (first >= 0) offsets.setInt32(4 * count++, first);
		if (second >= 0) offsets.setInt32(4 * count++, second);
		return RawS1.setWgpuCustomDrawBindGroup(draw, 0, group, Stage3DWgpuStock.bytesPointer(offsets), count);
	}

	private function recordClear(draw:CustomDraw, group:BindGroup, offset:Int, mode:Int):Bool
	{
		var pipeline = clearPipelines[mode];
		if (pipeline == null)
		{
			final descriptor = RawC1.createWgpuRenderPipelineDescriptor(clearModule, Stage3DWgpuStock.cString("vs_main"), Stage3DWgpuStock.cString("fs_main"));
			RawA.appendWgpuRenderPipelineBindGroupLayout(descriptor, clearLayout);
			// Color only: replace with no depth write. Depth only: premultiplied zero keeps color.
			RawS1.setWgpuRenderPipelineBlend(descriptor, mode == 2 ? 1 : 0);
			RawS1.setWgpuRenderPipelineDepth(descriptor, mode & 2 != 0, 0);
			pipeline = RawC1.createWgpuCustomDrawRenderPipeline(draw, descriptor);
			RawF.freeWgpuRenderPipelineDescriptor(descriptor);
			if (pipeline == null) return false;
			Stage3DWgpuStock.pipelines++;
			clearPipelines[mode] = pipeline;
		}
		boundPipeline = null;
		boundScissor = null;
		boundGroup = null;
		return RawS1.setWgpuCustomDrawPipeline(draw, pipeline) && bindGroupAt(draw, group, offset, -1)
			&& RawS1.setWgpuCustomDrawScissorRect(draw, 0, 0, width, height) && RawD.drawWgpuCustom(draw, 3, 1, 0, 0);
	}

	private function recordDraw(draw:CustomDraw, program:StockProgram, key:String, stage:StockDraw, group:BindGroup, vertexOffset:Int,
			fragmentOffset:Int, blend:Int):Bool
	{
		var pipeline = program.pipelines[key];
		if (pipeline == null)
		{
			final descriptor = RawC1.createWgpuRenderPipelineDescriptor(program.module, Stage3DWgpuStock.cString("main_vs"),
				Stage3DWgpuStock.cString("main_fs"));
			var described = RawA.appendWgpuRenderPipelineBindGroupLayout(descriptor, program.layout);
			for (location in program.locations)
			{
				final input = stage.vertices[location];
				described = described && RawA.appendWgpuRenderPipelineVertexBuffer(descriptor, Int64.ofInt(input.stride), 0)
					&& RawA.appendWgpuRenderPipelineVertexAttribute(descriptor, input.format, Int64.ofInt(0), location);
			}
			described = described && RawS1.setWgpuRenderPipelineBlend(descriptor, blend);
			if (depthStencil) described = described && RawS1.setWgpuRenderPipelineDepth(descriptor, stage.depthWrite, compareCode(stage.depthCompare));
			final cull = switch (stage.cull)
			{
				case 0: 2;
				case 1: 1;
				default: 0;
			};
			described = described && RawS1.setWgpuRenderPipelinePrimitive(descriptor, 0, cull, 1);
			pipeline = described ? RawC1.createWgpuCustomDrawRenderPipeline(draw, descriptor) : null;
			RawF.freeWgpuRenderPipelineDescriptor(descriptor);
			if (pipeline == null) return false;
			Stage3DWgpuStock.pipelines++;
			program.pipelines[key] = pipeline;
		}
		if (pipeline != boundPipeline)
		{
			if (!RawS1.setWgpuCustomDrawPipeline(draw, pipeline)) return false;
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
				if (!RawS1.setWgpuCustomDrawVertexBuffer(draw, slot++, input.buffer.buffer, Int64.ofInt(input.offset))) return false;
			}
			boundVertices = vertexKey;
		}
		if (stage.index.buffer != boundIndex)
		{
			if (!RawS1.setWgpuCustomDrawIndexBuffer(draw, stage.index.buffer, 0, Int64.ofInt(0))) return false;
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
			if (!RawS1.setWgpuCustomDrawScissorRect(draw, x, y, right - x, bottom - y)) return false;
			boundScissor = scissorKey;
		}
		return RawD.drawWgpuCustomIndexed(draw, stage.count, 1, stage.first, 0, program.storage ? vertexOffset : 0);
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

	public function read(x:Int, y:Int, readWidth:Int, readHeight:Int, output:hl.Bytes, length:Int):Bool
	{
		return flush() && StockNative.readTexture(device, texture, x, y, readWidth, readHeight, output, length);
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
		final draw = RawB.beginWgpuCustomDraw(pass);
		if (draw == null) return false;
		var drawn = false;
		if (compositePipeline == null)
		{
			final descriptor = RawC1.createWgpuRenderPipelineDescriptor(compositeModule, Stage3DWgpuStock.cString("vs_main"),
				Stage3DWgpuStock.cString("fs_main"));
			RawA.appendWgpuRenderPipelineBindGroupLayout(descriptor, compositeLayout);
			compositePipeline = RawC1.createWgpuCustomDrawRenderPipeline(draw, descriptor);
			RawF.freeWgpuRenderPipelineDescriptor(descriptor);
			if (compositePipeline != null) Stage3DWgpuStock.pipelines++;
		}
		if (compositePipeline != null)
			drawn = RawS1.setWgpuCustomDrawPipeline(draw, compositePipeline) && RawS1.setWgpuCustomDrawBindGroup(draw, 0, compositeGroup, null, 0)
				&& Stage3DWgpuStock.compositeDraw(draw, x, y, compositeWidth, compositeHeight);
		drawn = RawE.endWgpuCustomDraw(draw) && drawn;
		RawF.freeWgpuCustomDraw(draw);
		Stage3DWgpuStock.customDraws++;
		return drawn;
	}

	public function close():Void
	{
		pending.resize(0);
		if (arenaBuffer != null) RawF.freeWgpuBuffer(arenaBuffer);
		arenaBuffer = null;
		RawF.freeWgpuBindGroup(compositeGroup);
		RawF.freeWgpuTextureView(view);
		RawF.freeWgpuTextureHandle(texture);
		StockNative.renderTargetFree(renderTarget);
		RawD.destroyWgpuTextureRenderTargetRef(target);
		RawF.freeWgpuTextureRenderTargetRef(target);
	}
}

/** The Abi surfaces the Stage3DWgpu* classes call, implemented on the classes above. **/
@:noCompletion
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
		// No stock path renders into a caller texture or samples a render target from C.
		return null;
	}

	public static function clearMasked(state:WgpuRenderState, layer:StockLayer, red:Float, green:Float, blue:Float, alpha:Float, depth:Float,
		stencil:Int, mask:Int):Bool return layer.clear(red, green, blue, alpha, depth, mask);

	public static function clear(state:WgpuRenderState, layer:StockLayer, red:Float, green:Float, blue:Float, alpha:Float):Bool
		return layer.clear(red, green, blue, alpha, 1, Context3DClearMask.COLOR);

	public static function destroy(layer:StockLayer):Void layer.close();

	public static function read(state:WgpuRenderState, layer:StockLayer, output:hl.Bytes, length:Int):Bool
		return layer.read(0, 0, layer.width, layer.height, output, length);

	public static function readRegion(state:WgpuRenderState, layer:StockLayer, x:Int, y:Int, width:Int, height:Int, output:hl.Bytes, length:Int):Bool
		return layer.read(x, y, width, height, output, length);

	public static function maxSize(state:WgpuRenderState):Int return 8192;

	public static function composite(pass:FlightDesktopRenderPassHandle, layer:StockLayer, x:Int, y:Int, width:Int, height:Int):Bool
		return layer.composite(pass, x, y, width, height);
}

@:noCompletion
class StockBufferAbi
{
	public static function create(state:WgpuRenderState, capacity:Int, index:Bool):StockBuffer
		return new StockBuffer(Stage3DWgpuStock.state(state), capacity, index);

	public static function upload(buffer:StockBuffer, bytes:hl.Bytes, length:Int):Bool
		return length <= buffer.capacity && Stage3DWgpuStock.writeBuffer(buffer.device, buffer.buffer, bytes, length);

	public static function destroy(buffer:StockBuffer):Void RawF.freeWgpuBuffer(buffer.buffer);
}

@:noCompletion
class StockTextureAbi
{
	public static function create(state:WgpuRenderState, width:Int, height:Int):StockTexture
		return createStorage(state, width, height, false, false);

	public static function upload(texture:StockTexture, bytes:hl.Bytes, length:Int):Bool return texture.write(bytes, length, 0, 0, false);

	public static function createStorage(state:WgpuRenderState, width:Int, height:Int, cube:Bool, mipmaps:Bool):StockTexture
		return new StockTexture(Stage3DWgpuStock.state(state), width, height, cube, mipmaps);

	public static function uploadLevel(texture:StockTexture, bytes:hl.Bytes, length:Int, side:Int, level:Int, bgra:Bool):Bool
		return texture.write(bytes, length, side, level, bgra);

	public static function generateMipmaps(state:WgpuRenderState, texture:StockTexture):Bool
		return RawG0.generateWgpuTextureMipmaps(Stage3DWgpuStock.state(state), texture.handle);

	public static function supportsBc(state:WgpuRenderState, alpha:Bool):Bool return true;

	public static function uploadBc(state:WgpuRenderState, texture:StockTexture, bytes:hl.Bytes, length:Int, levels:Int, alpha:Bool):Bool
		return texture.writeBlocks(bytes, length, levels, alpha);

	public static function destroy(texture:StockTexture):Void texture.close();
}

@:noCompletion
class StockProgramAbi
{
	public static function createProgram(state:WgpuRenderState, vertex:hl.Bytes, vertexLength:Int, fragment:hl.Bytes, fragmentLength:Int):StockProgram
	{
		return new StockProgram(Stage3DWgpuStock.state(state), text(vertex, vertexLength), text(fragment, fragmentLength));
	}

	private static function text(bytes:hl.Bytes, length:Int):String
	{
		// The caller's bytes are not NUL-terminated, so decode exactly length bytes.
		final copy = Bytes.alloc(length);
		copy.getData().bytes.blit(0, bytes, 0, length);
		return copy.getString(0, length);
	}

	public static function destroyProgram(program:StockProgram):Void program.close();
}

@:noCompletion
class StockDrawAbi
{
	public static function create(index:Dynamic, first:Int, count:Int):StockDraw
	{
		final buffer:StockBuffer = index;
		if (first < 0 || count <= 0 || (first + count) * 2 > buffer.capacity) return null;
		return new StockDraw(buffer, first, count);
	}

	public static function raster(draw:StockDraw, colorMask:Int, cull:Int, scissor:Bool, x:Int, y:Int, width:Int, height:Int):Bool
	{
		// No stock colour write mask: a fully masked draw is skipped, a partial mask writes all channels.
		if (colorMask != 15) Stage3DWgpuStock.ignoredStates++;
		draw.cull = colorMask == 0 ? 2 : cull;
		draw.scissor = scissor ? [x, y, width, height] : null;
		return true;
	}

	public static function depthStencil(draw:StockDraw, depthWrite:Bool, depthCompare:Int, stencilCompare:Int, reference:Int, readMask:Int,
			writeMask:Int, frontActions:Int, backActions:Int):Bool
	{
		// Stock custom pipelines test only Flight's clip stencil.
		if (stencilCompare != 0 || frontActions != 0x16D || backActions != 0x16D) Stage3DWgpuStock.ignoredStates++;
		draw.depthWrite = depthWrite;
		draw.depthCompare = depthCompare;
		return true;
	}

	public static function vertex(draw:StockDraw, buffer:Dynamic, location:Int, offset:Int, stride:Int, format:Int):Bool
	{
		if (format < 1 || format > 5 || offset & 3 != 0) return false;
		final input:StockVertex = {buffer: (buffer : StockBuffer), offset: offset, stride: stride, format: format - 1};
		draw.vertices[location] = input;
		return true;
	}

	public static function texture(draw:StockDraw, texture:Dynamic, repeatU:Bool, repeatV:Bool, linear:Bool):Bool
		return textureSampler(draw, texture, repeatU, repeatV, linear, 0, 1);

	public static function textureSampler(draw:StockDraw, texture:Dynamic, repeatU:Bool, repeatV:Bool, linear:Bool, mipFilter:Int,
			anisotropy:Int):Bool
	{
		// One stock address mode covers both axes; anisotropy has no stock sampler field.
		if (repeatU != repeatV || anisotropy > 1) Stage3DWgpuStock.ignoredStates++;
		final sampled:StockSampled = {texture: (texture : StockTexture), repeat: repeatU, linear: linear, mip: mipFilter};
		draw.textures.push(sampled);
		return true;
	}

	public static function submit(state:WgpuRenderState, target:Dynamic, program:Dynamic, draw:StockDraw, vertex:hl.Bytes, vertexLength:Int,
			fragment:hl.Bytes, fragmentLength:Int, source:Int, destination:Int):Bool
	{
		final layer:StockLayer = target;
		return layer.submit(program, draw, vertex, vertexLength, fragment, fragmentLength, source, destination);
	}

	public static function destroy(draw:StockDraw):Void {}
}

private extern class StockNative
{
	@:hlNative("flight", "openfl_desktop_stage3d_stock_render_target")
	static function renderTarget(target:hl.Bytes):hl.Bytes;

	@:hlNative("flight", "openfl_desktop_stage3d_stock_render_target_free")
	static function renderTargetFree(target:hl.Bytes):Void;

	@:hlNative("flight", "openfl_desktop_stage3d_stock_render_target_texture")
	static function renderTargetTexture(state:hl.Bytes, target:hl.Bytes):hl.Bytes;

	@:hlNative("flight", "openfl_desktop_stage3d_stock_read_texture")
	static function readTexture(state:hl.Bytes, texture:hl.Bytes, x:Int, y:Int, width:Int, height:Int, output:hl.Bytes, length:Int):Bool;
}
#end
