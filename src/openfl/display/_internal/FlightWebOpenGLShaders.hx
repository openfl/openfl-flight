package openfl.display._internal;

#if openfl_flight_web
import flight.esm.Texture;
import flight.esm.render_gl.Contract as Gl;
import flight.esm.types.render_gl.Types.GlRenderState;
import openfl.display.BitmapData;
import openfl.display.Shader;
import openfl.geom.ColorTransform;
import openfl.geom.Matrix;

@:access(openfl.display.BitmapData)
@:access(openfl.display.Shader)
@:access(openfl.display.ShaderParameter)
@:noCompletion
class FlightWebOpenGLShaders
{
	private final state:GlRenderState;
	private final gl:Dynamic;
	private final programs:Map<String, Dynamic> = [];
	private var shader:Shader;
	private var alpha:Float = 1;
	private var colorTransform:ColorTransform;
	private var hasColorTransform:Bool;
	private var bitmap:BitmapData;
	private var smoothing:Bool;
	private var repeat:Bool;
	private var matrix:Array<Float>;
	private var width:Float;
	private var height:Float;

	public function new(state:GlRenderState)
	{
		this.state = state;
		gl = state.gl;
		Gl.registerGlRenderStateTeardown(state, _ -> {
			for (program in programs) gl.deleteProgram(program);
			programs.clear();
		});
	}

	public function begin(width:Float, height:Float):Void
	{
		this.width = width;
		this.height = height;
		setShader(null);
	}

	public function setShader(value:Shader):Void
	{
		shader = value;
		alpha = 1;
		colorTransform = null;
		hasColorTransform = false;
		bitmap = null;
		matrix = null;
	}

	public function setAlpha(value:Float):Void alpha = value;

	public function setBitmap(value:BitmapData, smooth:Bool, repeat:Bool):Void
	{
		bitmap = value;
		smoothing = smooth;
		this.repeat = repeat;
	}

	public function setColorTransform(value:ColorTransform):Void
	{
		colorTransform = value;
		hasColorTransform = value != null && (value.redMultiplier != 1 || value.greenMultiplier != 1 || value.blueMultiplier != 1
			|| value.alphaMultiplier != 1 || value.redOffset != 0 || value.greenOffset != 0 || value.blueOffset != 0 || value.alphaOffset != 0);
	}

	public function setHasColorTransform(value:Bool):Void hasColorTransform = value;
	public function setMatrix(value:Array<Float>):Void matrix = value;

	public function getMatrix(value:Matrix):Array<Float>
	{
		final sx = 2.0 / width;
		final sy = -2.0 / height;
		return [value.a * sx, value.b * sy, 0, 0, value.c * sx, value.d * sy, 0, 0,
			0, 0, 1, 0, value.tx * sx - 1, value.ty * sy + 1, 0, 1];
	}

	public function update():Void
	{
		if (shader == null) return;
		final effect:Dynamic = shader.__getFlightEffect();
		final vertex = shader.glVertexSource;
		final fragment = shader.glFragmentSource;
		if (vertex == null || fragment == null) return;
		final key = vertex.length + ":" + vertex + fragment;
		var program = programs.get(key);
		if (program == null)
		{
			program = Gl.createGlProgram(state.gl, translate(vertex, false), translate(fragment, true), "OpenFL RenderEvent shader");
			programs.set(key, program);
		}
		gl.useProgram(program);
		shader.glProgram = program;
		for (parameter in shader.__paramFloat)
		{
			if (!parameter.__isUniform) parameter.index = gl.getAttribLocation(program, parameter.name);
		}

		if (effect != null && effect.uniforms != null)
		{
			for (name in Reflect.fields(effect.uniforms))
			{
				final location = gl.getUniformLocation(program, name);
				if (location == null) continue;
				final values:Dynamic = Reflect.field(effect.uniforms, name);
				if (Std.isOfType(values, Array))
				{
					switch ((cast values : Array<Float>).length)
					{
						case 2: gl.uniform2fv(location, values);
						case 3: gl.uniform3fv(location, values);
						case 4: gl.uniform4fv(location, values);
						default:
					}
				}
				else gl.uniform1f(location, values);
			}
		}
		for (parameter in [shader.__position, shader.__textureCoord])
			if (parameter != null && parameter.index >= 0) gl.enableVertexAttribArray(parameter.index);
		if (shader.__alpha != null && shader.__alpha.index >= 0)
		{
			gl.disableVertexAttribArray(shader.__alpha.index);
			gl.vertexAttrib1f(shader.__alpha.index, alpha);
		}
		final color = colorTransform;
		setColorAttribute(shader.__colorMultiplier, color == null ? [1, 1, 1, 1] :
			[color.redMultiplier, color.greenMultiplier, color.blueMultiplier, color.alphaMultiplier]);
		setColorAttribute(shader.__colorOffset, color == null ? [0, 0, 0, 0] :
			[color.redOffset, color.greenOffset, color.blueOffset, color.alphaOffset]);
		gl.uniform1i(gl.getUniformLocation(program, "openfl_HasColorTransform"), hasColorTransform ? 1 : 0);
		gl.uniformMatrix4fv(gl.getUniformLocation(program, "openfl_Matrix"), false, matrix == null ? getMatrix(new Matrix()) : matrix);

		if (bitmap != null && bitmap.__flightBitmap != null)
		{
			final sampler = repeat ? Texture.createTilingSampler() :
				(smoothing ? Texture.createClampLinearSampler() : Texture.createPixelArtSampler());
			gl.activeTexture(gl.TEXTURE0);
			Gl.bindGlBitmapTexture(state, bitmap.__flightBitmap, sampler, smoothing);
			gl.uniform1i(gl.getUniformLocation(program, "openfl_Texture"), 0);
			gl.uniform2f(gl.getUniformLocation(program, "openfl_TextureSize"), bitmap.width, bitmap.height);
		}
	}

	private function setColorAttribute(parameter:openfl.display.ShaderParameter<Float>, values:Array<Float>):Void
	{
		if (parameter == null || parameter.index < 0) return;
		gl.disableVertexAttribArray(parameter.index);
		gl.vertexAttrib4fv(parameter.index, values);
	}

	private static function translate(source:String, fragment:Bool):String
	{
		if (~/^\s*#version\s+300\s+es\b/.match(source)) return source;
		source = ~/^\s*#version[^\r\n]*[\r\n]+/.replace(source, "");
		source = ~/\bvarying\b/g.replace(source, fragment ? "in" : "out");
		source = ~/\battribute\b/g.replace(source, "in");
		source = ~/\btexture2D\b/g.replace(source, "texture");
		source = ~/\bgl_FragColor\b/g.replace(source, "openfl_fragmentColor");
		return "#version 300 es\nprecision highp float;\n" + (fragment ? "out vec4 openfl_fragmentColor;\n" : "") + source;
	}
}
#end
