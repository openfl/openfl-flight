package openfl.display._internal;

#if openfl_flight_web
import flight.esm.Node;
import flight.esm.Path;
import flight.esm.Shape;
import flight.esm.Texture;
import flight.esm.render.Contract as RenderContract;
import flight.esm.render_gl.Contract as GlContract;
import flight.esm.scene2d_gl.Contract as SceneContract;
import flight.esm.types.bitmap.Types.Bitmap as FlightBitmap;
import flight.esm.types.effects_contract.Types.CustomShaderEffect;
import flight.esm.types.path.Types.PathMesh;
import flight.esm.types.render_contract.Types.RenderProxy2D;
import flight.esm.types.render_contract.Types.Scene2DRenderer;
import flight.esm.types.render_gl.Types.GlRenderState;
import flight.esm.types.render_gl.Types.GlShapeMesh;
import flight.esm.types.render_gl.Types.GlShapeMeshBinding;
import flight.esm.types.shape.Types.Shape as FlightShape;
import flight.esm.types.texture_contract.Types.Texture2D;
import js.lib.Float32Array;
import js.lib.Uint16Array;
import js.lib.WeakMap;
import openfl.display.BitmapData;
import openfl.display.Shader;
import openfl.geom.Matrix;

private typedef ShaderPaint =
{
	final fragment:String;
	final uniforms:Dynamic;
	final bitmap:BitmapData;
	final texture:Texture2D;
	final inverse:Matrix;
	var revision:Float;
	var fills:Array<GlShapeMesh>;
	var strokes:Array<GlShapeMesh>;
}

/** Draws OpenFL shader-painted fill regions through Flight's existing shape mesh pass. **/
@:noCompletion
@:access(openfl.display.Shader)
@:access(openfl.display.BitmapData)
class FlightWebGraphicsShaders
{
	private static final paints = new WeakMap<ShaderPaint>();

	public static function attach(shape:FlightShape, shader:Shader, matrix:Matrix):Void
	{
		final effect:CustomShaderEffect = cast shader.__getFlightEffect();
		final input = shader.__inputBitmapData[0];
		final inverse = matrix == null ? new Matrix() : matrix.clone();
		inverse.invert();
		final texture = input == null ? null : Texture.createTexture2D({
			sampler: input.filter == LINEAR ? Texture.createClampLinearSampler() : Texture.createPixelArtSampler()
		});
		paints.set(shape, {
			fragment: FlightWebShaderSource.paintFragment(shader.glFragmentSource),
			uniforms: effect.uniforms,
			bitmap: input == null ? null : input.input,
			texture: texture,
			inverse: inverse,
			revision: -1,
			fills: [],
			strokes: []
		});
	}

	public static function attachBitmap(shape:FlightShape, bitmap:BitmapData, texture:Texture2D, matrix:Matrix):Void
	{
		final inverse = matrix == null ? new Matrix() : matrix.clone();
		inverse.invert();
		paints.set(shape, {
			fragment: BITMAP_FRAGMENT, uniforms: null, bitmap: bitmap, texture: texture,
			inverse: inverse, revision: -1, fills: [], strokes: []
		});
	}

	public static function isShaderShape(shape:FlightShape):Bool return paints.has(shape);

	public static function copy(source:FlightShape, dest:FlightShape):Void
	{
		final paint = paints.get(source);
		if (paint != null) paints.set(dest, {
			fragment: paint.fragment, uniforms: paint.uniforms, bitmap: paint.bitmap, texture: paint.texture,
			inverse: paint.inverse, revision: -1, fills: [], strokes: []
		});
	}

	public static function inputBitmap(shape:{}):FlightBitmap
	{
		final paint = paints.get(shape);
		return paint == null || paint.bitmap == null ? null : paint.bitmap.__flightBitmap;
	}

	public static function enable(state:GlRenderState):Void
	{
		final programs = new Map<String, GlShapeMeshBinding>();
		final fallback = SceneContract.glShapeRenderer;
		final renderer:Scene2DRenderer = {
			format: fallback.format,
			createData: fallback.createData,
			destroyData: fallback.destroyData,
			submit: (state, proxy) -> {
				final shape:FlightShape = cast proxy.source;
				final paint = paints.get(shape);
				if (paint == null) fallback.submit(state, proxy);
				else draw(cast state, proxy, shape, paint, programs);
			}
		};
		RenderContract.registerNodeRenderer(state, Shape.ShapeKind, cast renderer);
		GlContract.registerGlRenderStateTeardown(state, state -> {
			final gl:Dynamic = state.gl;
			for (binding in programs) gl.deleteProgram(binding.program);
		});
	}

	private static function draw(state:GlRenderState, proxy:RenderProxy2D, shape:FlightShape, paint:ShaderPaint,
			programs:Map<String, GlShapeMeshBinding>):Void
	{
		final revision = Node.getNodeLocalContentRevision(shape);
		if (paint.revision != revision)
		{
			paint.revision = revision;
			paint.fills = [];
			paint.strokes = [];
			final commands = paint.fragment == BITMAP_FRAGMENT ? solidBitmapFillCommands(shape.data.commands) : shape.data.commands;
			final fills = Shape.getShapeFillRegions(commands);
			if (fills != null)
				for (fill in fills) appendMesh(paint.fills, Path.tessellatePath(fill.path), fill.color, fill.alpha);
			final strokes = Shape.getShapeStrokeRegions(commands);
			if (strokes != null)
				for (stroke in strokes) appendMesh(paint.strokes, Path.tessellateStrokePath(stroke.path, stroke.style), stroke.color, stroke.alpha);
		}

		if (paint.fills.length > 0)
		{
			final gl:Dynamic = state.gl;
			var binding = programs.get(paint.fragment);
			if (binding == null)
			{
				final stock = SceneContract.ensureGlShapeMeshProgram(state);
				final program = GlContract.createGlProgram(state.gl, VERTEX, paint.fragment, "OpenFL Graphics shader fill");
				binding = {
					program: program, vertexBuffer: stock.vertexBuffer, indexBuffer: stock.indexBuffer,
					positionLocation: gl.getAttribLocation(program, "a_position"),
					matrixLocation: gl.getUniformLocation(program, "u_matrix"),
					colorLocation: gl.getUniformLocation(program, "u_color")
				};
				programs.set(paint.fragment, binding);
			}
			final program = binding.program;
			SceneContract.drawGlShapeMeshBatch(state, proxy, paint.fills, binding, _ -> {
				final bitmap = paint.bitmap == null ? null : paint.bitmap.__flightBitmap;
				final width = bitmap == null ? 1 : bitmap.width;
				final height = bitmap == null ? 1 : bitmap.height;
				gl.activeTexture(gl.TEXTURE0);
				if (paint.texture != null && bitmap != null)
				{
					Texture.setTextureSource(paint.texture, bitmap);
					GlContract.resolveGlTexture(state, paint.texture, false, "srgb");
				}
				else GlContract.bindGlTextureRealization(state, null);
				gl.uniform2f(gl.getUniformLocation(program, "openfl_TextureSize"), width, height);
				final inverse = paint.inverse;
				gl.uniform3f(gl.getUniformLocation(program, "u_brushX"), inverse.a / width, inverse.c / width, inverse.tx / width);
				gl.uniform3f(gl.getUniformLocation(program, "u_brushY"), inverse.b / height, inverse.d / height, inverse.ty / height);
				setFloatUniforms(gl, program, paint.uniforms);
			});
		}
		SceneContract.drawGlShapeMeshes(state, proxy, paint.strokes);
	}

	// The Canvas renderer consumes the original texture commands. The GL tessellator
	// needs a solid fill to recover the same path before the bitmap brush is applied.
	private static function solidBitmapFillCommands(commands:Array<Dynamic>):Array<Dynamic>
	{
		final result:Array<Dynamic> = [];
		var index = 0;
		while (index < commands.length)
		{
			final end = index + 2 + Std.int(commands[index + 1]);
			if (commands[index] == "beginTextureFill")
			{
				result.push("beginFill");
				result.push(2);
				result.push(0xFFFFFF);
				result.push(1);
			}
			else
			{
				for (token in index...end) result.push(commands[token]);
			}
			index = end;
		}
		return result;
	}

	private static function appendMesh(out:Array<GlShapeMesh>, mesh:PathMesh, color:Float, alpha:Float):Void
	{
		if (mesh != null && mesh.vertices.length <= 2 * 65536)
			out.push({vertices: new Float32Array(mesh.vertices), indices: new Uint16Array(mesh.indices), color: color, alpha: alpha});
	}

	private static function setFloatUniforms(gl:Dynamic, program:Dynamic, uniforms:Dynamic):Void
	{
		if (uniforms == null) return;
		for (name in Reflect.fields(uniforms))
		{
			if (name == "openfl_TextureSize") continue;
			final location = gl.getUniformLocation(program, name);
			if (location == null) continue;
			final value:Dynamic = Reflect.field(uniforms, name);
			if (!Std.isOfType(value, Array)) gl.uniform1f(location, value);
			else switch ((cast value : Array<Float>).length)
			{
				case 2: gl.uniform2fv(location, value);
				case 3: gl.uniform3fv(location, value);
				case 4: gl.uniform4fv(location, value);
				default: gl.uniform1fv(location, value);
			}
		}
	}

	private static inline final BITMAP_FRAGMENT = "#version 300 es
		precision highp float;
		in vec2 v_texCoord;
		uniform sampler2D openfl_Texture;
		uniform vec4 u_color;
		out vec4 fragColor;
		void main() { fragColor = texture(openfl_Texture, v_texCoord) * u_color.a; }";

	private static final VERTEX = "#version 300 es
		in vec2 a_position;
		uniform mat3 u_matrix;
		uniform vec3 u_brushX;
		uniform vec3 u_brushY;
		out vec2 v_texCoord;
		void main() {
			vec3 local = vec3(a_position, 1.0);
			vec3 clip = u_matrix * local;
			gl_Position = vec4(clip.xy, 0.0, 1.0);
			v_texCoord = vec2(dot(u_brushX, local), dot(u_brushY, local));
		}";
}
#end
