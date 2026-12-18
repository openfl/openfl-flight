package openfl.display._internal;

#if openfl_flight_desktop_render_shaders
import haxe.io.Bytes;
import openfl.display.BitmapData;
import openfl.display.Shader;
import openfl.display._internal.BitmapStorage.BitmapHandle;
import openfl.display3D._internal.NativeStage3DGL;
import openfl.geom.ColorTransform;
import openfl.geom.Matrix;

#if hl
private typedef ShaderBytes = hl.Bytes;
#else
private typedef ShaderBytes = cpp.RawPointer<cpp.UInt8>;
#end

/** Applies the OpenFL shader state to the active SDL render callback. **/
@:noCompletion
@:access(openfl.display.BitmapData)
@:access(openfl.display.Shader)
@:access(openfl.display.ShaderParameter)
@:access(openfl.geom.ColorTransform)
class FlightDesktopOpenGLShaders
{
	private final gl:NativeStage3DGL;
	private final programs:Map<String, Int> = [];
	private final projection:Array<Float> = [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, -0.001, 0, 0, 0, 0, 1];
	private var viewport:Array<Int>;
	private var shader:Shader;
	private var program:Int;
	private var alpha:Float;
	private var color:ColorTransform;
	private var hasColor:Bool;
	private var alphaArray:Bool;
	private var colorArray:Bool;
	private var bitmap:BitmapData;
	private var bitmapOverride:Bool;
	private var smooth:Bool;
	private var repeat:Bool;
	private var matrix:Array<Float>;
	private var projectionTransform:Matrix;
	private var scale:Float;

	public function new(gl:NativeStage3DGL) this.gl = gl;

	public function begin(scale:Float, ?projectionTransform:Matrix):Void
	{
		this.scale = scale;
		this.projectionTransform = projectionTransform;
		viewport = gl.getViewport();
		shader = null;
		program = 0;
	}

	public function end():Void
	{
		viewport = null;
		shader = null;
		program = 0;
		bitmap = null;
		color = null;
		matrix = null;
		projectionTransform = null;
	}

	public function setShader(value:Shader):Void
	{
		if (viewport == null || (shader == value && (shader == null || (program != 0 && !shader.__glSourceDirty)))) return;
		shader = value;
		program = 0;
		alpha = 1;
		color = null;
		hasColor = false;
		alphaArray = false;
		colorArray = false;
		bitmap = null;
		bitmapOverride = false;
		matrix = null;
		if (value == null)
		{
			gl.useProgram(null);
			return;
		}
		value.__init();
		final vertex = value.glVertexSource;
		final fragment = value.glFragmentSource;
		if (vertex == null || fragment == null) throw new haxe.Exception("The OpenFL render shader needs vertex and fragment sources.");
		final key = vertex.length + ":" + vertex + fragment;
		program = programs.get(key) ?? 0;
		if (program == 0)
		{
			final source = Bytes.ofString(haxe.Json.stringify({
				vertex: FlightWebShaderSource.renderEventSource(vertex, false, true),
				fragment: FlightWebShaderSource.renderEventSource(fragment, true, true)
			}));
			program = DesktopRenderShaderAbi.program(pointer(source), source.length);
			if (program == 0) throw new haxe.Exception("Could not compile the OpenFL render shader.");
			programs.set(key, program);
		}
		value.glProgram = program;
		gl.useProgram(program);
		for (parameter in value.__paramFloat)
			parameter.index = parameter.__isUniform ? gl.getUniformLocation(program, parameter.name) : gl.getAttribLocation(program, parameter.name);
	}

	public function setAlpha(value:Float):Void alpha = value;
	public function setHasColor(value:Bool):Void hasColor = value;
	public function setMatrix(value:Array<Float>):Void matrix = value;
	public function useAlphaArray():Void alphaArray = true;
	public function useColorArray():Void colorArray = true;

	public function setColor(value:ColorTransform):Void
	{
		color = value;
		hasColor = value != null && !value.__isDefault(true);
	}

	public function setBitmap(value:BitmapData, smooth:Bool, repeat:Bool):Void
	{
		bitmap = value;
		bitmapOverride = true;
		this.smooth = smooth;
		this.repeat = repeat;
	}

	public function getMatrix(transform:Matrix):Array<Float>
	{
		if (viewport == null) return null;
		if (projectionTransform != null)
		{
			transform = transform.clone();
			transform.concat(projectionTransform);
		}
		final sx = 2 * scale / viewport[2];
		final sy = -2 * scale / viewport[3];
		final snap = transform.b == 0 && transform.c == 0 && Math.abs(transform.a - 1) < 0.001 && Math.abs(transform.d - 1) < 0.001;
		projection[0] = transform.a * sx;
		projection[1] = transform.b * sy;
		projection[4] = transform.c * sx;
		projection[5] = transform.d * sy;
		projection[12] = (snap ? Math.round(transform.tx) : transform.tx) * sx - 1;
		projection[13] = (snap ? Math.round(transform.ty) : transform.ty) * sy + 1;
		return projection;
	}

	public function setViewport():Void
	{
		if (viewport != null) gl.viewport(viewport[0], viewport[1], viewport[2], viewport[3]);
	}

	public function update():Void
	{
		if (program == 0 || shader == null) return;
		final uniforms:Dynamic = shader.__getFlightUniforms() ?? {};
		final attributes:Array<{index:Int, value:Array<Float>}> = [];
		final inputs = shader.__inputBitmapData;
		for (unit in 0...inputs.length)
		{
			final input = inputs[unit];
			if (gl.getUniformLocation(program, input.name) < 0) continue;
			final primary = input == shader.__texture || input == shader.__bitmap;
			final useBitmap = primary && bitmapOverride;
			final image = useBitmap ? bitmap : input.input;
			if (!DesktopRenderShaderAbi.texture(image == null ? null : image.__flightBitmap, unit,
				useBitmap ? smooth : input.filter == LINEAR, useBitmap ? repeat : input.wrap == REPEAT))
				throw new haxe.Exception('Could not bind OpenFL render shader input ${input.name}.');
			Reflect.setField(uniforms, input.name, unit);
			if (primary && image != null) Reflect.setField(uniforms, "openfl_TextureSize", [image.width, image.height]);
		}
		Reflect.setField(uniforms, "openfl_HasColorTransform", hasColor ? 1 : 0);
		if (matrix != null) Reflect.setField(uniforms, "openfl_Matrix", matrix);
		for (parameter in shader.__paramFloat)
		{
			if (parameter.__isUniform || parameter.index < 0) continue;
			attributes.push({index: parameter.index, value: attributeValue(parameter)});
		}
		final data = Bytes.ofString(haxe.Json.stringify({uniforms: uniforms, attributes: attributes}));
		if (!DesktopRenderShaderAbi.parameters(program, pointer(data), data.length))
			throw new haxe.Exception("Could not apply OpenFL render shader parameters.");
		gl.activeTexture(gl.TEXTURE0);
	}

	private function attributeValue(parameter:openfl.display.ShaderParameter<Float>):Array<Float>
	{
		if (parameter == shader.__position || parameter == shader.__textureCoord || parameter.__useArray) return null;
		if (parameter == shader.__alpha) return alphaArray ? null : [alpha];
		if (parameter == shader.__colorMultiplier)
			return colorArray ? null : (color == null ? [1, 1, 1, 1] : [color.redMultiplier, color.greenMultiplier, color.blueMultiplier, color.alphaMultiplier]);
		if (parameter == shader.__colorOffset)
			return colorArray ? null : (color == null ? [0, 0, 0, 0] : [color.redOffset, color.greenOffset, color.blueOffset, color.alphaOffset]);
		return parameter.value ?? [0];
	}

	private static inline function pointer(bytes:Bytes):ShaderBytes
		return #if hl bytes.getData().bytes #else cpp.Pointer.ofArray(bytes.getData()).raw #end;
}

#if cpp
@:include("openfl_desktop_scene.h")
#end
private extern class DesktopRenderShaderAbi
{
	#if hl @:hlNative("flight", "openfl_desktop_render_shader_program") #else @:native("openfl_desktop_render_shader_program") #end
	static function program(source:ShaderBytes, length:Int):Int;
	#if hl @:hlNative("flight", "openfl_desktop_render_shader_parameters") #else @:native("openfl_desktop_render_shader_parameters") #end
	static function parameters(program:Int, data:ShaderBytes, length:Int):Bool;
	#if hl @:hlNative("flight", "openfl_desktop_render_shader_texture") #else @:native("openfl_desktop_render_shader_texture") #end
	static function texture(bitmap:BitmapHandle, unit:Int, smooth:Bool, repeat:Bool):Bool;
}
#end
