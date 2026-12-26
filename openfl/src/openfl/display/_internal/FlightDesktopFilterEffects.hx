package openfl.display._internal;

#if (openfl_flight_desktop_filters && openfl_flight_desktop_filter_effects && (hl || cpp))
import flight.GlRenderState;
import flight.WgpuRenderState;
import haxe.io.Bytes;
import openfl.display._internal.FlightRaw;
import openfl.display._internal.FlightRaw.Ptr;
import openfl.filters.ShaderFilter;

private typedef StageEffectUniform =
{
	final name:String;
	final offset:Int;
	final count:Int;
}

private typedef StageEffectSource =
{
	final wgsl:String;
	final size:Int;
	final uniforms:Array<StageEffectUniform>;
}

/**
	Runs OpenFL's single-input Stage filter passes (the blur, the alpha blur of glow and shadow, and the
	inner-glow alpha inversion) as Flight custom shader effects instead of the desktop-filters runner's own
	shader passes. The GL source is the same GLSL the runner compiled. The WGSL mirrors it expression for
	expression, for Flight's binding contract: uniforms at group 0 binding 0, the input at group 1
	bindings 0 and 1, the top-left UV at location 0.

	The runner still owns the bake, the ping-pong targets, the passes that sample the filter's original
	input (the glow and bevel combines) and the cache.
**/
@:noCompletion
@:access(openfl.filters.ShaderFilter)
@:access(openfl.display.BitmapData)
class FlightDesktopFilterEffects
{
	private static final SOURCES:Map<String, StageEffectSource> = [
		"openfl.blur" => {
			wgsl: "
struct Uniforms { radius: vec2f, unused: vec2f }
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(1) @binding(0) var openfl_Texture: texture_2d<f32>;
@group(1) @binding(1) var openfl_Sampler: sampler;
@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
	let stepUV = uniforms.radius / vec2f(textureDimensions(openfl_Texture, 0));
	return textureSample(openfl_Texture, openfl_Sampler, uv) * 0.39894
		+ (textureSample(openfl_Texture, openfl_Sampler, uv - stepUV * 0.5) + textureSample(openfl_Texture, openfl_Sampler, uv + stepUV * 0.5)) * 0.24197
		+ (textureSample(openfl_Texture, openfl_Sampler, uv - stepUV * 0.75) + textureSample(openfl_Texture, openfl_Sampler, uv + stepUV * 0.75)) * 0.05399
		+ (textureSample(openfl_Texture, openfl_Sampler, uv - stepUV) + textureSample(openfl_Texture, openfl_Sampler, uv + stepUV)) * 0.00443;
}",
			size: 16,
			uniforms: [{name: "radius", offset: 0, count: 2}]
		},
		"openfl.blurAlpha" => {
			wgsl: "
struct Uniforms { radius: vec2f, strength: f32, unused: f32, shade: vec4f }
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(1) @binding(0) var openfl_Texture: texture_2d<f32>;
@group(1) @binding(1) var openfl_Sampler: sampler;
@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
	let stepUV = uniforms.radius / vec2f(textureDimensions(openfl_Texture, 0));
	let a = textureSample(openfl_Texture, openfl_Sampler, uv).a * 0.39894
		+ (textureSample(openfl_Texture, openfl_Sampler, uv - stepUV * 0.5).a + textureSample(openfl_Texture, openfl_Sampler, uv + stepUV * 0.5).a) * 0.24197
		+ (textureSample(openfl_Texture, openfl_Sampler, uv - stepUV * 0.75).a + textureSample(openfl_Texture, openfl_Sampler, uv + stepUV * 0.75).a) * 0.05399
		+ (textureSample(openfl_Texture, openfl_Sampler, uv - stepUV).a + textureSample(openfl_Texture, openfl_Sampler, uv + stepUV).a) * 0.00443;
	return uniforms.shade * clamp(a * uniforms.strength, 0.0, 1.0);
}",
			size: 32,
			uniforms: [
				{name: "radius", offset: 0, count: 2},
				{name: "strength", offset: 8, count: 1},
				{name: "shade", offset: 16, count: 4}
			]
		},
		"openfl.invertAlpha" => {
			wgsl: "
@group(1) @binding(0) var openfl_Texture: texture_2d<f32>;
@group(1) @binding(1) var openfl_Sampler: sampler;
@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
	let color = textureSample(openfl_Texture, openfl_Sampler, uv);
	return vec4f(color.rgb, 1.0 - color.a);
}",
			size: 0,
			uniforms: []
		}
	];

	// Effects are parameter bags the runner reads within the frame, so each key keeps a pool reused every frame.
	private final pools:Map<String, Array<StageEffect>> = [];
	private final used:Map<String, Int> = [];
	private final values = Bytes.alloc(64);
	private var glState:GlRenderState;
	private var wgpuState:WgpuRenderState;
	private var glKeys:Map<String, Bool> = [];
	private var wgpuKeys:Map<String, Bool> = [];

	public function new() {}

	/** Starts a frame: every pooled effect is free again. **/
	public function begin():Void
	{
		for (key in used.keys())
			used.set(key, 0);
	}

	// GLSL uniform types Flight's GL custom shader effect cannot set: it uploads floats, which GL accepts
	// for float and bool uniforms only.
	private static final INTEGER_UNIFORM = ~/\buniform\s+(?:(?:lowp|mediump|highp)\s+)?(?:int|uint|[iu]vec[234])\b/;
	private static final TEXTURE_SIZE = ~/\bopenfl_TextureSize\b/g;

	/**
		A GL Flight effect for `filter` inside a Flight effect chain, or null when Flight cannot express the
		pass: a blend mode other than normal, an axis-specific wrap, a bitmap input, an integer uniform or
		a read of openfl_TextureSize. Samplers marked as the filter's original input read chain step `original` (the
		empty name is the chain's source). `step` names this pass's output for later passes ("" for none).
	**/
	public function chainEffect(filter:ShaderFilter, gl:GlRenderState, original:String, step:String):Ptr
	{
		final fragment = filter.__flightFragmentSource;
		if (gl == null || fragment == null || INTEGER_UNIFORM.match(fragment)) return null;
		// The runner sets openfl_TextureSize for its passes; Flight's effect does not, so a shader that reads it stays there.
		if (TEXTURE_SIZE.split(fragment).length > 2) return null;
		final blend = switch (filter.blendMode)
		{
			// The runner composites a filter's final blend mode itself, so other modes keep its pass.
			case null | NORMAL: "replace";
			default: return null;
		};
		final inputs = [];
		for (index in 0...filter.__flightInputs.length)
		{
			final input = filter.__flightInputs[index];
			final wrap = switch (input.wrap)
			{
				case REPEAT: "repeat";
				case CLAMP | null: "clamp-to-edge";
				default: return null;
			};
			final source = index == 0 || input.name == "openfl_Texture" || input.name == "bitmap";
			final isOriginal = input.name == filter.__flightOriginalInput;
			final bitmap = input.input;
			// Bitmap inputs stay on the runner's pass, which uploads them with OpenFL's row order.
			if (!source && !isOriginal) return null;
			inputs.push({name: source ? "" : input.name, wrap: wrap, nearest: input.filter == NEAREST, original: !source && isOriginal,
				bitmap: null});
		}
		final key = filter.__flightEffectKey ?? "openfl.shader:" + fragment;
		if (gl != glState)
		{
			glState = gl;
			glKeys = [];
			EffectAbi.registerGlEffect(gl);
		}
		if (!glKeys.exists(key))
		{
			EffectAbi.registerGlSource(gl, key, FlightWebShaderSource.desktopFilterFragment(fragment));
			glKeys.set(key, true);
		}
		final entry = pooled("chain:" + key, key);
		final uniforms = filter.__desktopUniforms;
		if (uniforms != null)
			for (name in Reflect.fields(uniforms))
			{
				final value:Dynamic = Reflect.field(uniforms, name);
				if (value == null) continue;
				final list:Array<Float> = Std.isOfType(value, Array) ? value : [value];
				if (list.length == 0 || list.length > 16) continue;
				for (component in 0...list.length) values.setFloat(component * 4, list[component]);
				EffectAbi.setUniformNumbers(entry.effect, name, FlightRaw.bytes(values), list.length);
			}
		for (input in inputs)
		{
			if (input.original) EffectAbi.setChainInput(entry.effect, input.name, original);
			else if (input.bitmap != null) EffectAbi.setBitmapInput(entry.effect, input.name, input.bitmap);
			EffectAbi.setInputSampling(entry.effect, input.name, input.nearest ? "nearest" : "linear", input.wrap);
		}
		EffectAbi.setBlend(entry.effect, blend);
		EffectAbi.setStepName(entry.ref, step);
		return entry.ref;
	}

	/** Names `effect`'s output as a chain step later passes can read. **/
	public static inline function nameStep(effect:Ptr, name:String):Void EffectAbi.setStepName(effect, name);

	/** The next free pooled effect for `poolKey` in this frame, keyed to shader `key`. **/
	private function pooled(poolKey:String, key:String):StageEffect
	{
		var pool = pools.get(poolKey);
		if (pool == null) pools.set(poolKey, pool = []);
		final index = used.get(poolKey) ?? 0;
		used.set(poolKey, index + 1);
		if (index == pool.length)
		{
			final created = EffectAbi.create();
			EffectAbi.setShaderKey(created, key);
			pool.push({effect: created, ref: EffectAbi.upcast(created)});
		}
		return pool[index];
	}

	/** The Flight effect for `filter` (an `EffectRef` the runner clones), or null to keep the runner's shader pass. **/
	public function effect(filter:ShaderFilter, gl:GlRenderState, wgpu:WgpuRenderState):Ptr
	{
		final key = filter.__flightEffectKey;
		if (key == null || filter.__flightFragmentSource == null) return null;
		final source = SOURCES.get(key);
		if (source == null || !register(key, source, filter, gl, wgpu)) return null;
		final entry = pooled(key, key);
		for (uniform in source.uniforms)
		{
			final value:Dynamic = Reflect.field(filter.__desktopUniforms, uniform.name);
			if (value == null) continue;
			final list:Array<Float> = Std.isOfType(value, Array) ? value : [value];
			for (component in 0...uniform.count)
				values.setFloat(component * 4, component < list.length ? list[component] : 0);
			final name:String = uniform.name;
			EffectAbi.setUniformNumbers(entry.effect, name, FlightRaw.bytes(values), uniform.count);
		}
		return entry.ref;
	}

	private function register(key:String, source:StageEffectSource, filter:ShaderFilter, gl:GlRenderState, wgpu:WgpuRenderState):Bool
	{
		if (gl != null)
		{
			if (gl != glState)
			{
				glState = gl;
				glKeys = [];
				EffectAbi.registerGlEffect(gl);
			}
			if (!glKeys.exists(key))
			{
				// The same GLSL the runner's shader pass compiled, in Flight's fullscreen-pass form.
				EffectAbi.registerGlSource(gl, key, FlightWebShaderSource.desktopFilterFragment(filter.__flightFragmentSource));
				glKeys.set(key, true);
			}
			return true;
		}
		// WGPU keeps the runner's passes until Flight's custom shader effect reuses its uniform ring
		// (measured about 10% slower on hxcpp); openfl_flight_desktop_filter_effects_wgpu opts in.
		#if !openfl_flight_desktop_filter_effects_wgpu
		return false;
		#end
		if (wgpu == null) return false;
		if (wgpu != wgpuState)
		{
			wgpuState = wgpu;
			wgpuKeys = [];
			EffectAbi.registerWgpuEffect(wgpu);
		}
		if (!wgpuKeys.exists(key))
		{
			final bindings = EffectAbi.createBindings(source.size);
			for (uniform in source.uniforms)
			{
				final name:String = uniform.name;
				EffectAbi.setUniformBinding(bindings, name, uniform.offset, uniform.count, 4);
			}
			final wgsl:String = source.wgsl;
			final registered = EffectAbi.registerWgpuSource(wgpu, key, wgsl, bindings);
			EffectAbi.freeBindings(bindings);
			// A refused source keeps the runner's shader pass for this key.
			wgpuKeys.set(key, registered);
		}
		return wgpuKeys.get(key);
	}
}

private typedef StageEffect =
{
	final effect:Ptr;
	final ref:Ptr;
}

private typedef NativePtr = #if hl hl.Bytes #else cpp.Star<cpp.Void> #end;
private typedef NativeText = #if hl hl.Bytes #else cpp.ConstCharStar #end;

/** Flight's custom shader effect functions, with the same signatures on HashLink and hxcpp. **/
private class EffectAbi
{
	private static inline function text(value:String):NativeText
		return #if hl @:privateAccess value.toUtf8() #else cpp.ConstCharStar.fromString(value) #end;

	private static inline function native(value:Ptr):NativePtr return #if hl value #else FlightRaw.star(value) #end;

	private static inline function boxed(value:NativePtr):Ptr return #if hl value #else FlightRaw.handle(value) #end;

	public static inline function create():Ptr return boxed(EffectNative.create());

	public static inline function setShaderKey(effect:Ptr, key:String):Void EffectNative.setShaderKey(native(effect), text(key));

	public static inline function setUniformNumbers(effect:Ptr, name:String, values:Ptr, count:Int):Void
		EffectNative.setUniformNumbers(native(effect), text(name), native(values), count);

	public static inline function upcast(effect:Ptr):Ptr return boxed(EffectNative.upcast(native(effect)));

	public static inline function setChainInput(effect:Ptr, name:String, step:String):Void
		EffectNative.setChainInput(native(effect), text(name), text(step));

	public static inline function setBitmapInput(effect:Ptr, name:String, bitmap:Dynamic):Void
		EffectNative.setBitmapInput(native(effect), text(name), #if hl cast bitmap #else cast bitmap #end);

	public static inline function setInputSampling(effect:Ptr, name:String, filter:String, address:String):Bool
		return EffectNative.setInputSampling(native(effect), text(name), text(filter), text(address));

	public static inline function setBlend(effect:Ptr, preset:String):Bool return EffectNative.setBlend(native(effect), text(preset));

	public static inline function setStepName(effect:Ptr, name:String):Void EffectNative.setStepName(native(effect), text(name));

	public static inline function registerGlEffect(state:GlRenderState):Void EffectNative.registerGlEffect(state);

	public static inline function registerGlSource(state:GlRenderState, key:String, source:String):Void
		EffectNative.registerGlSource(state, text(key), text(source));

	public static inline function registerWgpuEffect(state:WgpuRenderState):Void EffectNative.registerWgpuEffect(state);

	public static inline function createBindings(size:Int):Ptr return boxed(EffectNative.createBindings(size));

	public static inline function setUniformBinding(bindings:Ptr, name:String, offset:Int, count:Int, stride:Int):Void
		EffectNative.setUniformBinding(native(bindings), text(name), offset, count, stride);

	public static inline function registerWgpuSource(state:WgpuRenderState, key:String, source:String, bindings:Ptr):Bool
		return EffectNative.registerWgpuSource(state, text(key), text(source), native(bindings));

	public static inline function freeBindings(bindings:Ptr):Void EffectNative.freeBindings(native(bindings));
}

#if cpp
@:include("flight_ffi.h")
// FLIGHT_TYPED_CALL casts to the C parameter types (lime/tools/flight/flight-typed-calls.mjs)
@:include("flight_typed_call.h")
#end
private extern class EffectNative
{
	#if hl @:hlNative("flight", "flight_create_custom_shader_effect") #else @:native("flight_create_custom_shader_effect") #end
	static function create():NativePtr;

	#if hl @:hlNative("flight", "flight_set_custom_shader_effect_shader_key") #else @:native("flight_set_custom_shader_effect_shader_key") #end
	static function setShaderKey(effect:NativePtr, key:NativeText):Bool;

	#if hl @:hlNative("flight", "flight_set_custom_shader_effect_uniform_numbers") #else @:native("FLIGHT_TYPED_CALL(flight_set_custom_shader_effect_uniform_numbers)") #end
	static function setUniformNumbers(effect:NativePtr, name:NativeText, values:NativePtr, count:Int):Void;

	#if hl @:hlNative("flight", "flight_upcast_custom_shader_effect") #else @:native("flight_upcast_custom_shader_effect") #end
	static function upcast(effect:NativePtr):NativePtr;

	#if hl @:hlNative("flight", "flight_set_custom_shader_effect_chain_input") #else @:native("flight_set_custom_shader_effect_chain_input") #end
	static function setChainInput(effect:NativePtr, name:NativeText, step:NativeText):Void;

	#if hl @:hlNative("flight", "flight_set_custom_shader_effect_bitmap_input") #else @:native("flight_set_custom_shader_effect_bitmap_input") #end
	static function setBitmapInput(effect:NativePtr, name:NativeText, bitmap:NativePtr):Void;

	#if hl @:hlNative("flight", "flight_set_custom_shader_effect_input_sampling") #else @:native("flight_set_custom_shader_effect_input_sampling") #end
	static function setInputSampling(effect:NativePtr, name:NativeText, filter:NativeText, address:NativeText):Bool;

	#if hl @:hlNative("flight", "flight_set_custom_shader_effect_blend") #else @:native("flight_set_custom_shader_effect_blend") #end
	static function setBlend(effect:NativePtr, preset:NativeText):Bool;

	#if hl @:hlNative("flight", "flight_set_effect_step_name") #else @:native("flight_set_effect_step_name") #end
	static function setStepName(effect:NativePtr, name:NativeText):Void;

	#if hl @:hlNative("flight", "flight_register_gl_custom_shader_effect") #else @:native("flight_register_gl_custom_shader_effect") #end
	static function registerGlEffect(state:GlRenderState):Void;

	#if hl @:hlNative("flight", "flight_register_gl_custom_shader_source") #else @:native("flight_register_gl_custom_shader_source") #end
	static function registerGlSource(state:GlRenderState, key:NativeText, source:NativeText):Void;

	#if hl @:hlNative("flight", "flight_register_wgpu_custom_shader_effect") #else @:native("flight_register_wgpu_custom_shader_effect") #end
	static function registerWgpuEffect(state:WgpuRenderState):Void;

	#if hl @:hlNative("flight", "flight_create_wgpu_custom_shader_effect_bindings") #else @:native("flight_create_wgpu_custom_shader_effect_bindings") #end
	static function createBindings(size:Int):NativePtr;

	#if hl @:hlNative("flight", "flight_set_wgpu_custom_shader_effect_uniform_binding") #else @:native("flight_set_wgpu_custom_shader_effect_uniform_binding") #end
	static function setUniformBinding(bindings:NativePtr, name:NativeText, offset:Int, count:Int, stride:Int):Void;

	#if hl @:hlNative("flight", "flight_register_wgpu_custom_shader_source") #else @:native("flight_register_wgpu_custom_shader_source") #end
	static function registerWgpuSource(state:WgpuRenderState, key:NativeText, source:NativeText, bindings:NativePtr):Bool;

	#if hl @:hlNative("flight", "flight_free_wgpu_custom_shader_effect_bindings") #else @:native("flight_free_wgpu_custom_shader_effect_bindings") #end
	static function freeBindings(bindings:NativePtr):Void;
}
#end
