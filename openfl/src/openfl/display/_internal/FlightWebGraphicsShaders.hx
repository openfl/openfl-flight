package openfl.display._internal;

#if openfl_flight_web
import flight.esm.Node;
import flight.esm.Path;
import flight.esm.Shape;
import flight.esm.Scene2D;
import flight.esm.Texture;
import flight.esm.Textureatlas;
import flight.esm.Trianglebatch;
import flight.esm.quadbatch.Contract as QuadBatches;
import flight.esm.render.Contract as RenderContract;
import flight.esm.render_gl.Contract as GlContract;
import flight.esm.scene2d_gl.Contract as SceneContract;
import flight.esm.types.adjustments_contract.Types.ColorScaleBias;
import flight.esm.types.bitmap.Types.Bitmap as FlightBitmap;
import flight.esm.types.effects_contract.Types.CustomShaderEffect;
import flight.esm.types.path.Types.PathMesh;
import flight.esm.types.quadbatch.Types.QuadBatch;
import flight.esm.types.render_contract.Types.RenderProxy2D;
import flight.esm.types.render_contract.Types.Scene2DRenderer;
import flight.esm.types.render_gl.Types.GlRenderState;
import flight.esm.types.render_gl.Types.GlShapeMesh;
import flight.esm.types.render_gl.Types.GlShapeMeshBinding;
import flight.esm.types.shape.Types.Shape as FlightShape;
import flight.esm.types.scene2d_contract.Types.Sprite as FlightSprite;
import flight.esm.types.texture_contract.Types.Texture2D;
import flight.esm.types.trianglebatch.Types.TriangleBatch;
import js.html.webgl.RenderingContext as GL;
import js.lib.Float32Array;
import js.lib.Uint16Array;
import js.lib.Uint32Array;
import js.lib.WeakMap;
import openfl.display.BitmapData;
import openfl.display.Graphics;
import openfl.display.Shader;
import openfl.display.ShaderInput;
import openfl.display.TriangleCulling;
import openfl.display3D.Context3DWrapMode;
import openfl.display3D.Context3DMipFilter;
import openfl.display3D.Context3DTextureFilter;
import openfl.geom.Matrix;
import openfl.geom.Rectangle;

private typedef ShaderPaint =
{
	final vertex:String;
	final fragment:String;
	final inputs:Array<ShaderTexture>;
	final uniforms:Dynamic;
	final bitmap:BitmapData;
	final texture:Texture2D;
	final inverse:Matrix;
	final clipBitmap:Bool;
	final quads:Array<ShaderQuadBatch>;
	var revision:Float;
	var fills:Array<GlShapeMesh>;
	var strokes:Array<GlShapeMesh>;
	// The strokes, for Flight's shape renderer, when one is painted with a bitmap or a gradient
	@:optional var strokeShape:FlightShape;
}

private typedef ShaderQuadBatch =
{
	final firstQuad:Int;
	final batch:QuadBatch;
	final slots:Array<Int>;
	// Each quad's source rectangle and transform at full precision: x, y, width, height, a, b, c, d, tx, ty
	final exact:Array<Float>;
	var sources:Float32Array;
	// Texture coordinates for the texture size in uvSize, as OpenFL computes them
	var uv:Float32Array;
	var uvSize:String;
	var mesh:GlShapeMesh;
}

private typedef ShaderTexture =
{
	final name:String;
	final bitmap:BitmapData;
	final texture:Texture2D;
}

private typedef SpritePaint =
{
	final shader:Shader;
	final bitmap:BitmapData;
	final rect:Rectangle;
	final mesh:GlShapeMesh;
}

private enum TrianglePaint
{
	StockTriangles(batch:TriangleBatch, alpha:Float);
	ShaderTriangles(meshes:Array<ShaderTriangleMesh>);
}

private typedef ShaderTriangleMesh =
{
	final mesh:GlShapeMesh;
	final uvt:Float32Array;
	final slots:Array<Int>;
	final slotLimit:Int;
}

private typedef ShaderAttribute =
{
	final name:String;
	final location:Int;
	final components:Int;
	var buffer:Dynamic;
}

private typedef DisplayShaderBinding =
{
	> GlShapeMeshBinding,
	final attributes:Array<ShaderAttribute>;
	final integerUniforms:Map<String, Bool>;
}

/** Draws OpenFL shader-painted fill regions through Flight's existing shape mesh pass. **/
@:noCompletion
@:access(openfl.display.Shader)
@:access(openfl.display.BitmapData)
class FlightWebGraphicsShaders
{
	private static final paints = new WeakMap<ShaderPaint>();
	private static final spritePaints = new WeakMap<SpritePaint>();
	private static final trianglePaints = new WeakMap<TrianglePaint>();
	private static var shapeOwners:WeakMap<Graphics>;
	// Each input's textures by sampler state (filter, mip filter, wrap), as a draw may change them
	private static final inputTextures = new WeakMap<Map<String, Texture2D>>();

	public static function attach(shape:FlightShape, shader:Shader, matrix:Matrix):Void
	{
		final effect:CustomShaderEffect = cast shader.__getFlightEffect();
		final inputs = getShaderTextures(shader);
		final input = inputs[0];
		final inverse = matrix == null ? new Matrix() : matrix.clone();
		inverse.invert();
		// Converted once per shader source: HaxeFlixel sets a shader on every quad batch, every frame
		if (shader.__webPaintFragment == null)
		{
			final customVertex = shader.glVertexSource != null;
			final precision = FlightWebShaderSource.webPrecision(shader);
			shader.__webPaintVertex = customVertex ? FlightWebShaderSource.displayVertex(shader.glVertexSource, false, precision) : FlightWebShaderSource.paintVertex;
			shader.__webPaintFragment = customVertex ? FlightWebShaderSource.displayFragment(shader.glFragmentSource, false, precision)
				: FlightWebShaderSource.paintFragment(shader.glFragmentSource);
		}
		paints.set(shape, {
			vertex: shader.__webPaintVertex,
			fragment: shader.__webPaintFragment,
			inputs: inputs,
			uniforms: effect.uniforms,
			bitmap: input == null ? null : input.bitmap,
			texture: input == null ? null : input.texture,
			inverse: inverse,
			clipBitmap: false,
			quads: [],
			revision: -1,
			fills: [],
			strokes: []
		});
	}

	public static function attachBitmap(shape:FlightShape, bitmap:BitmapData, texture:Texture2D, matrix:Matrix, clipBitmap:Bool = false):Void
	{
		final inverse = matrix == null ? new Matrix() : matrix.clone();
		inverse.invert();
		paints.set(shape, {
			vertex: FlightWebShaderSource.paintVertex, fragment: BITMAP_FRAGMENT, inputs: [], uniforms: null, bitmap: bitmap, texture: texture,
			inverse: inverse, clipBitmap: clipBitmap, quads: [], revision: -1, fills: [], strokes: []
		});
	}

	public static function isShaderShape(shape:FlightShape):Bool return paints.has(shape);

	public static function isCustomShaderShape(shape:FlightShape):Bool
	{
		final paint = paints.get(shape);
		return paint != null && paint.fragment != BITMAP_FRAGMENT;
	}

	public static function createTriangles(shape:FlightShape, positions:Array<Float>, indices:Array<Float>, uvt:Array<Float>,
			culling:TriangleCulling):TrianglePaint
	{
		final custom = isCustomShaderShape(shape);
		if (custom && uvt == null) return null;
		final commands:Array<Dynamic> = shape.data.commands;
		var fill = -1;
		var stroke = false;
		var index = 0;
		while (index < commands.length)
		{
			switch (commands[index])
			{
				case "beginFill", "beginTextureFill", "beginGradientFill": fill = index;
				case "endFill": fill = -1;
				case "lineStyle", "lineGradientStyle": stroke = true;
				case "endStroke": stroke = false;
				default:
			}
			index += 2 + Std.int(commands[index + 1]);
		}
		if (fill < 0 || (stroke && !custom)) return null;

		final vertexCount = positions.length >> 1;
		var colors:Uint32Array = null;
		var texture:Texture2D = null;
		var coords:Float32Array = null;
		var alpha = 1.0;
		switch (commands[fill])
		{
			case "beginFill" if (uvt == null):
				// A packed 0xRRGGBBAA color: the batch takes it opaque with the opacity apart
				final color:Float = commands[fill + 2];
				final opacity = color % 256;
				alpha = opacity / 255;
				if (!(alpha > 0)) return null;
				colors = new Uint32Array(vertexCount);
				colors.fill(Std.int(color - opacity + 255));
			case "beginTextureFill", "beginFill" if (uvt != null && uvt.length >= vertexCount * 2):
				if (custom)
				{
					if (commands[fill] != "beginFill" || commands[fill + 1] != 2) return null;
				}
				else
				{
					if (commands[fill] != "beginTextureFill") return null;
					texture = cast commands[fill + 2];
				}
				final stride = uvt.length >= vertexCount * 3 ? 3 : 2;
				coords = new Float32Array(vertexCount * 3);
				for (vertex in 0...vertexCount)
				{
					final u = uvt[vertex * stride];
					final v = uvt[vertex * stride + 1];
					if (!custom && !(u >= 0 && u <= 1 && v >= 0 && v <= 1)) return null;
					coords[vertex * 3] = u;
					coords[vertex * 3 + 1] = v;
					coords[vertex * 3 + 2] = custom && stride == 3 ? uvt[vertex * stride + 2] : 1;
				}
			default: return null;
		}

		final faceCount = Std.int((indices == null ? vertexCount : indices.length) / 3);
		final faces = new Array<Int>();
		for (face in 0...faceCount)
		{
			final start = face * 3;
			final a = indices == null ? start : Std.int(indices[start]);
			final b = indices == null ? start + 1 : Std.int(indices[start + 1]);
			final c = indices == null ? start + 2 : Std.int(indices[start + 2]);
			if (a < 0 || a >= vertexCount || b < 0 || b >= vertexCount || c < 0 || c >= vertexCount) continue;
			final area = (positions[b * 2] - positions[a * 2]) * (positions[c * 2 + 1] - positions[a * 2 + 1])
				- (positions[c * 2] - positions[a * 2]) * (positions[b * 2 + 1] - positions[a * 2 + 1]);
			if (!Math.isFinite(area) || area == 0) continue;
			if (custom)
			{
				if ((culling == TriangleCulling.POSITIVE && area > 0) || (culling == TriangleCulling.NEGATIVE && area < 0)) continue;
				if (!validTriangleUVT(coords, a) || !validTriangleUVT(coords, b) || !validTriangleUVT(coords, c)) continue;
			}
			else if (coords != null)
			{
				final uvArea = (coords[b * 3] - coords[a * 3]) * (coords[c * 3 + 1] - coords[a * 3 + 1])
					- (coords[c * 3] - coords[a * 3]) * (coords[b * 3 + 1] - coords[a * 3 + 1]);
				if (uvArea == 0) continue;
			}
			faces.push(a);
			faces.push(b);
			faces.push(c);
		}
		if (faces.length == 0) return null;
		if (custom) return ShaderTriangles(shaderTriangleMeshes(positions, coords, faces));

		final batch = Trianglebatch.createTriangleBatch();
		Trianglebatch.resizeTriangleBatch(batch, vertexCount, faces.length);
		Trianglebatch.setTriangleBatchPositionRange(batch, 0, new Float32Array(positions));
		Trianglebatch.setTriangleBatchIndexRange(batch, 0, new Uint32Array(faces));
		if (coords != null) Trianglebatch.setTriangleBatchUvRange(batch, 0, coords);
		if (colors != null) Trianglebatch.setTriangleBatchColorRange(batch, 0, colors);
		batch.data.culling = cast (culling : String);
		batch.data.texture = texture;
		return StockTriangles(batch, alpha);
	}

	private static function validTriangleUVT(uvt:Float32Array, vertex:Int):Bool
	{
		final offset = vertex * 3;
		return Math.isFinite(uvt[offset]) && Math.isFinite(uvt[offset + 1]) && Math.isFinite(uvt[offset + 2]) && uvt[offset + 2] != 0;
	}

	private static function shaderTriangleMeshes(positions:Array<Float>, uvt:Float32Array, faces:Array<Int>):Array<ShaderTriangleMesh>
	{
		final meshes = new Array<ShaderTriangleMesh>();
		var start = 0;
		while (start < faces.length)
		{
			// Each chunk contains complete triangles with 16-bit mesh indices.
			final count = Std.int(Math.min(65535, faces.length - start));
			final vertices = new Float32Array(count * 2);
			final indices = new Uint16Array(count);
			final coordinates = new Float32Array(count * 3);
			final slots = faces.slice(start, start + count);
			var slotLimit = 0;
			for (index in 0...count)
			{
				final slot = slots[index];
				indices[index] = index;
				vertices[index * 2] = positions[slot * 2];
				vertices[index * 2 + 1] = positions[slot * 2 + 1];
				for (lane in 0...3) coordinates[index * 3 + lane] = uvt[slot * 3 + lane];
				if (slot >= slotLimit) slotLimit = slot + 1;
			}
			meshes.push({
				mesh: {vertices: vertices, indices: indices, color: 0xFFFFFFFF, alpha: 1},
				uvt: coordinates, slots: slots, slotLimit: slotLimit
			});
			start += count;
		}
		return meshes;
	}

	public static function attachTriangles(shape:FlightShape, paint:TrianglePaint):Void
	{
		trianglePaints.set(shape, paint);
	}

	public static function appendQuad(shape:FlightShape, index:Int, count:Int, x:Float, y:Float, width:Float, height:Float,
			a:Float, b:Float, c:Float, d:Float, tx:Float, ty:Float):Void
	{
		final batches = paints.get(shape).quads;
		// Four vertices per quad keep each batch within the Flight mesh's 16-bit index range.
		final first = (index >> 14) << 14;
		var batch = batches[batches.length - 1];
		if (batch == null || batch.firstQuad != first)
		{
			final node = QuadBatches.createQuadBatch();
			node.data.atlas = Textureatlas.createTextureAtlas();
			QuadBatches.setQuadBatchTransformType(node, "matrix3x2");
			QuadBatches.reserveQuadBatch(node, Std.int(Math.min(16384, count - first)));
			batch = {firstQuad: first, batch: node, sources: null, slots: [], exact: [], uv: null, uvSize: null, mesh: null};
			batches.push(batch);
		}
		final node = batch.batch;
		final slot = Std.int(node.data.instanceCount);
		node.data.atlas.regions.push(Textureatlas.createTextureAtlasRegion({id: slot, x: x, y: y, width: width, height: height}));
		QuadBatches.resizeQuadBatch(node, slot + 1);
		QuadBatches.setQuadBatchInstanceMatrix(node, slot, slot, a, b, c, d, tx, ty);
		batch.slots.push(index);
		for (value in [x, y, width, height, a, b, c, d, tx, ty]) batch.exact.push(value);
		batch.mesh = null;
		batch.uv = null;
	}

	// As OpenFL's Context3DGraphics: each corner's texture coordinate is the source rectangle edge divided by the
	// texture size in double precision, rounded once on upload. Dividing in the shader instead rounds differently, and
	// a pixel center that falls exactly on a texel edge then samples the texel on the other side.
	private static function quadTextureCoordinates(batch:ShaderQuadBatch, width:Float, height:Float):Void
	{
		final size = width + "x" + height;
		if (batch.uv != null && batch.uvSize == size) return;
		if (batch.mesh == null) batch.mesh = quadMesh(batch);
		final sources = batch.sources;
		final uv = new Float32Array(sources.length);
		final quads = sources.length >> 3;
		if (quads * 10 == batch.exact.length)
		{
			for (quad in 0...quads)
			{
				final e = quad * 10, p = quad * 8;
				final x = batch.exact[e], y = batch.exact[e + 1];
				final u0 = x / width, v0 = y / height;
				final u1 = (x + batch.exact[e + 2]) / width, v1 = (y + batch.exact[e + 3]) / height;
				uv[p] = u0;
				uv[p + 1] = v0;
				uv[p + 2] = u1;
				uv[p + 3] = v0;
				uv[p + 4] = u0;
				uv[p + 5] = v1;
				uv[p + 6] = u1;
				uv[p + 7] = v1;
			}
		}
		else
		{
			for (index in 0...sources.length) uv[index] = sources[index] / ((index & 1) == 0 ? width : height);
		}
		batch.uv = uv;
		batch.uvSize = size;
	}

	private static function quadMesh(batch:ShaderQuadBatch):GlShapeMesh
	{
		final triangles = QuadBatches.createQuadBatchTriangles();
		QuadBatches.expandQuadBatchTriangles(triangles, batch.batch);
		final length = Std.int(triangles.vertexCount) * 2;
		batch.sources = new Float32Array(length);
		final vertices = triangles.positions.subarray(0, length);
		final indices = new Uint16Array(Std.int(triangles.indexCount));
		// The expansion skips no quad when every slot produced four vertices, so quads and slots align.
		final exactCorners = (Std.int(triangles.vertexCount) >> 2) * 10 == batch.exact.length;
		for (quad in 0...(Std.int(triangles.vertexCount) >> 2))
		{
			final vertex = quad * 4;
			// Restore OpenFL's corner order and diagonal for custom per-vertex attributes.
			for (lane in 0...2)
			{
				final back = (vertex + 2) * 2 + lane;
				final swap = vertices[back];
				vertices[back] = vertices[back + 2];
				vertices[back + 2] = swap;
				// With no texture bound, the expansion leaves these UVs in source pixels.
				batch.sources[vertex * 2 + lane] = triangles.uvs[vertex * 3 + lane];
				batch.sources[(vertex + 1) * 2 + lane] = triangles.uvs[(vertex + 1) * 3 + lane];
				batch.sources[back] = triangles.uvs[(vertex + 3) * 3 + lane];
				batch.sources[back + 2] = triangles.uvs[(vertex + 2) * 3 + lane];
			}
			// As OpenFL's Context3DGraphics: each corner is computed in double precision from the quad's
			// transform and rounded once on upload. Flight stores the transform as 32-bit floats first, which
			// moves an edge that falls on a half pixel to the other side of the pixel center.
			if (exactCorners)
			{
				final e = quad * 10;
				final w = batch.exact[e + 2], h = batch.exact[e + 3];
				final a = batch.exact[e + 4], b = batch.exact[e + 5], c = batch.exact[e + 6], d = batch.exact[e + 7];
				final tx = batch.exact[e + 8], ty = batch.exact[e + 9];
				final p = vertex * 2;
				vertices[p] = tx;
				vertices[p + 1] = ty;
				vertices[p + 2] = w * a + tx;
				vertices[p + 3] = w * b + ty;
				vertices[p + 4] = h * c + tx;
				vertices[p + 5] = h * d + ty;
				vertices[p + 6] = w * a + h * c + tx;
				vertices[p + 7] = w * b + h * d + ty;
			}
			final offset = quad * 6;
			indices[offset] = vertex;
			indices[offset + 1] = vertex + 1;
			indices[offset + 2] = vertex + 2;
			indices[offset + 3] = vertex + 2;
			indices[offset + 4] = vertex + 1;
			indices[offset + 5] = vertex + 3;
		}
		return {
			vertices: vertices,
			indices: indices,
			color: 0xFFFFFFFF,
			alpha: 1
		};
	}

	public static function attachSprite(sprite:FlightSprite, shader:Shader, bitmap:BitmapData, rect:Rectangle):Void
	{
		if (shader == null || shader.glFragmentSource == null || bitmap == null || rect == null || rect.width <= 0 || rect.height <= 0)
		{
			spritePaints.delete(sprite);
			return;
		}
		final current = spritePaints.get(sprite);
		if (current != null && current.shader == shader && current.bitmap == bitmap && current.rect.equals(rect)) return;
		final mesh:GlShapeMesh = {
			vertices: new Float32Array([0, 0, rect.width, 0, 0, rect.height, rect.width, rect.height]),
			indices: new Uint16Array([0, 1, 2, 2, 1, 3]),
			color: 0xFFFFFF,
			alpha: 1
		};
		spritePaints.set(sprite, {shader: shader, bitmap: bitmap, rect: rect.clone(), mesh: mesh});
	}

	public static function copy(source:FlightShape, dest:FlightShape, copyQuads:Bool = true):Void
	{
		if (copyQuads)
		{
			final triangles = trianglePaints.get(source);
			if (triangles != null) trianglePaints.set(dest, triangles);
		}
		final paint = paints.get(source);
		if (paint != null) paints.set(dest, {
			vertex: paint.vertex, fragment: paint.fragment, inputs: paint.inputs, uniforms: paint.uniforms, bitmap: paint.bitmap, texture: paint.texture,
			inverse: paint.inverse, clipBitmap: paint.clipBitmap, quads: copyQuads ? paint.quads : [], revision: -1, fills: [], strokes: []
		});
	}

	public static function copyScale9(source:FlightShape, dest:FlightShape):Void
	{
		final paint = paints.get(source);
		if (paint == null || paint.fragment != BITMAP_FRAGMENT) return;
		final repeat = paint.texture.sampler.wrapU == "repeat";
		final before = new Rectangle();
		final after = new Rectangle();
		if (!Shape.getShapeBounds(cast before, source, "fill") || !Shape.getShapeBounds(cast after, dest, "fill")
			|| before.isEmpty() || after.isEmpty() || paint.bitmap.width == 0 || paint.bitmap.height == 0)
		{
			copy(source, dest, false);
			return;
		}
		final sx = after.width / before.width;
		final sy = after.height / before.height;
		final width = paint.bitmap.width;
		final height = paint.bitmap.height;
		final commands = dest.data.commands;
		var index = 0;
		while (index < commands.length)
		{
			if (commands[index] == "beginTextureFill")
			{
				final original:Matrix = cast commands[index + 3];
				final matrix = original == null ? new Matrix() : new Matrix(original.a, original.b, original.c, original.d, original.tx, original.ty);
				matrix.scale(sx, sy);
				// Keep the texture phase at the start of the fill when its extent changes.
				matrix.tx += after.x % (width * sx) - (before.x % width) * sx;
				matrix.ty += after.y % (height * sy) - (before.y % height) * sy;
				commands[index + 3] = cast matrix;
				attachBitmap(dest, paint.bitmap, paint.texture, matrix, !repeat);
				return;
			}
			index += 2 + Std.int(commands[index + 1]);
		}
	}

	public static function recordInputs(node:{}, out:Array<Dynamic>):Void
	{
		final paint = paints.get(node);
		if (paint != null)
		{
			recordBitmap(paint.bitmap, out);
			for (i in 1...paint.inputs.length) recordBitmap(paint.inputs[i].bitmap, out);
		}
		final sprite = spritePaints.get(node);
		if (sprite != null)
		{
			recordBitmap(sprite.bitmap, out);
			if (sprite.shader.__glSourceDirty) sprite.shader.__init();
			final inputs = sprite.shader.__getFlightTileInputs();
			for (i in 1...inputs.length) recordBitmap(inputs[i].input, out);
		}
	}

	private static function recordBitmap(bitmap:BitmapData, out:Array<Dynamic>):Void
	{
		final source:FlightBitmap = bitmap == null ? null : bitmap.__flightBitmap;
		if (source == null) return;
		out.push(source);
		out.push(source.version);
	}

	public static function setShapeOwner(shape:FlightShape, graphics:Graphics):Void
	{
		// Static Sprite initialization can create Graphics before this module's initializers run.
		if (shapeOwners == null) shapeOwners = new WeakMap<Graphics>();
		shapeOwners.set(shape, graphics);
	}

	public static function getShapeOwner(shape:FlightShape):Graphics
		return shapeOwners?.get(shape);

	public static function enable(state:GlRenderState, didDraw:Graphics->Bool->Void):Void
	{
		final programs = new Map<String, DisplayShaderBinding>();
		final applyBlendMode = state.applyBlendMode;
		state.applyBlendMode = (state, blendMode) -> {
			if (blendMode == "Subtract")
			{
				// Subtract color while preserving the destination alpha in offscreen targets.
				final gl = state.gl;
				gl.blendEquationSeparate(gl.FUNC_REVERSE_SUBTRACT, gl.FUNC_ADD);
				gl.blendFuncSeparate(gl.ONE, gl.ONE, gl.ZERO, gl.ONE);
				GlContract.getGlRenderStateRuntime(state).context.currentBlendSignature = null;
			}
			else applyBlendMode(state, blendMode);
		};
		SceneContract.registerGlColorAdjustmentMaterialFeature(state);
		final fallback = SceneContract.glShapeRenderer;
		final renderer:Scene2DRenderer = {
			format: fallback.format,
			createData: fallback.createData,
			destroyData: fallback.destroyData,
			submit: (state, proxy) -> {
				final glState:GlRenderState = cast state;
				final shape:FlightShape = cast proxy.source;
				final graphics = getShapeOwner(shape);
				var shaderTriangles = null;
				final triangles = trianglePaints.get(shape);
				if (triangles != null) switch (triangles)
				{
					case StockTriangles(batch, alpha) if (Std.isOfType(glState.gl, js.html.webgl.WebGL2RenderingContext)):
						final batchProxy:RenderProxy2D = js.Syntax.code("({...{0}, source: {1}, alpha: {2}})", proxy, batch, proxy.alpha * alpha);
						SceneContract.glTriangleBatchRenderer.submit(state, batchProxy);
						if (graphics != null) didDraw(graphics, false);
						return;
					case ShaderTriangles(meshes): shaderTriangles = meshes;
					default:
				}
				final paint = paints.get(shape);
				var software = false;
				if (paint == null || (paint.fragment == BITMAP_FRAGMENT && hasTexturedTriangles(shape.data.commands)))
				{
					software = !SceneContract.drawGlMeshShape(glState, proxy);
					if (software) SceneContract.drawGlRasterShape(glState, proxy);
				}
				else draw(glState, proxy, shape, paint, programs, shaderTriangles);
				if (graphics != null && shape.data.commands.length > 0) didDraw(graphics, software);
			}
		};
		RenderContract.registerNodeRenderer(state, Shape.ShapeKind, cast renderer);
		final spriteFallback = SceneContract.glSpriteRenderer;
		final sprites:Scene2DRenderer = {
			format: spriteFallback.format,
			createData: spriteFallback.createData,
			destroyData: spriteFallback.destroyData,
			isDirty: spriteFallback.isDirty,
			submit: (state, proxy) -> {
				final sprite:FlightSprite = cast proxy.source;
				final paint = spritePaints.get(sprite);
				if (paint == null) spriteFallback.submit(state, proxy);
				else drawSprite(cast state, proxy, sprite, paint, programs);
			}
		};
		RenderContract.registerNodeRenderer(state, Scene2D.SpriteKind, cast sprites);
		GlContract.registerGlRenderStateTeardown(state, state -> {
			final gl:Dynamic = state.gl;
			for (binding in programs)
			{
				for (attribute in binding.attributes)
					if (attribute.buffer != null) gl.deleteBuffer(attribute.buffer);
				gl.deleteProgram(binding.program);
			}
		});
	}

	private static function draw(state:GlRenderState, proxy:RenderProxy2D, shape:FlightShape, paint:ShaderPaint,
			programs:Map<String, DisplayShaderBinding>, triangles:Array<ShaderTriangleMesh>):Void
	{
		final hasQuads = paint.quads.length > 0;
		final hasTriangles = triangles != null;
		final revision = Node.getNodeLocalContentRevision(shape);
		if (paint.revision != revision)
		{
			paint.revision = revision;
			paint.fills = [];
			paint.strokes = [];
			var commands = paint.fragment == BITMAP_FRAGMENT ? solidBitmapFillCommands(shape.data.commands) : shape.data.commands;
			if (commands.indexOf("drawTriangles") >= 0)
			{
				final expanded = [];
				Shape.expandShapeDrawTrianglesCommands(expanded, commands);
				commands = expanded;
			}
			if (!hasQuads && !hasTriangles)
			{
				final fills = Shape.getShapeFillRegions(commands);
				if (fills != null)
					for (fill in fills) appendMesh(paint.fills, Path.tessellatePath(fill.path), fill.color);
			}
			// The stroke meshes are solid colors: a stroke painted with a bitmap or a gradient is drawn by Flight's shape
			// renderer, from the shape's commands without its fills
			paint.strokeShape = paintedStrokeShape(shape.data.commands);
			final strokes = paint.strokeShape == null ? Shape.getShapeStrokeRegions(commands) : null;
			if (strokes != null)
				for (stroke in strokes) appendMesh(paint.strokes, Path.tessellateStrokePath(stroke.path, stroke.style), stroke.color);
		}

		if (hasQuads || hasTriangles || paint.fills.length > 0)
		{
			final gl:Dynamic = state.gl;
			final vertex = hasQuads ? FlightWebShaderSource.quadVertex(paint.vertex)
				: hasTriangles ? FlightWebShaderSource.triangleVertex(paint.vertex) : paint.vertex;
			final binding = getBinding(state, programs, vertex, paint.fragment);
			final program = binding.program;
			final bindPaint = (_:GlRenderState) -> {
				final bitmap = paint.bitmap == null ? null : paint.bitmap.__flightBitmap;
				final width = bitmap == null ? 1 : bitmap.width;
				final height = bitmap == null ? 1 : bitmap.height;
				bindExtraTextures(state, program, paint.inputs, 1);
				if (paint.inputs.length > 0) gl.uniform1i(gl.getUniformLocation(program, paint.inputs[0].name), 0);
				if (paint.texture != null && bitmap != null)
				{
					Texture.setTextureSource(paint.texture, bitmap);
					GlContract.resolveGlTexture(state, paint.texture, true, "srgb");
				}
				else GlContract.bindGlTextureRealization(state, null);
				gl.uniform2f(gl.getUniformLocation(program, "openfl_TextureSize"), width, height);
				if (paint.fragment == BITMAP_FRAGMENT) gl.uniform1i(gl.getUniformLocation(program, "u_clipBitmap"), paint.clipBitmap ? 1 : 0);
				if (hasQuads)
				{
					// The quad batches carry texture coordinates already divided by the texture size.
					for (batch in paint.quads) quadTextureCoordinates(batch, width, height);
					gl.uniform2f(gl.getUniformLocation(program, "u_openflQuadTextureSize"), 1, 1);
				}
				else if (!hasTriangles)
				{
					final inverse = paint.inverse;
					gl.uniform3f(gl.getUniformLocation(program, "u_brushX"), inverse.a / width, inverse.c / width, inverse.tx / width);
					gl.uniform3f(gl.getUniformLocation(program, "u_brushY"), inverse.b / height, inverse.d / height, inverse.ty / height);
				}
				setColorTransform(gl, program, hasQuads || hasTriangles ? proxy.colorScaleBias : null);
				setUniforms(gl, binding, paint.uniforms);
			};
			if (hasQuads)
			{
				for (batch in paint.quads)
				{
					if (batch.mesh == null) batch.mesh = quadMesh(batch);
					drawMeshBatch(state, proxy, [batch.mesh], binding, paint.uniforms, bindPaint, batch);
				}
			}
			else if (hasTriangles)
			{
				for (batch in triangles)
					drawMeshBatch(state, proxy, [batch.mesh], binding, paint.uniforms, bindPaint, null, batch);
			}
			else
			{
				drawMeshBatch(state, proxy, paint.fills, binding, paint.uniforms, bindPaint);
			}
		}
		if (paint.strokeShape != null)
		{
			final strokeProxy:RenderProxy2D = js.Syntax.code("({...{0}, source: {1}})", proxy, paint.strokeShape);
			if (!SceneContract.drawGlMeshShape(state, strokeProxy)) SceneContract.drawGlRasterShape(state, strokeProxy);
		}
		else SceneContract.drawGlShapeMeshes(state, proxy, paint.strokes);
	}

	// The shape's commands without its fills, when a stroke in them is painted with a bitmap or a gradient
	private static function paintedStrokeShape(commands:Array<Dynamic>):FlightShape
	{
		if (commands.indexOf("lineTextureStyle") < 0 && commands.indexOf("lineGradientStyle") < 0) return null;
		final strokeShape = Shape.createShape();
		final result:Array<Dynamic> = strokeShape.data.commands;
		var index = 0;
		while (index < commands.length)
		{
			final end = index + 2 + Std.int(commands[index + 1]);
			switch (commands[index])
			{
				case "beginFill", "beginTextureFill", "beginGradientFill", "endFill":
				default:
					for (token in index...end) result.push(commands[token]);
			}
			index = end;
		}
		Node.invalidateContent(strokeShape);
		return strokeShape;
	}

	private static function drawSprite(state:GlRenderState, proxy:RenderProxy2D, sprite:FlightSprite, paint:SpritePaint,
			programs:Map<String, DisplayShaderBinding>):Void
	{
		final bitmap = paint.bitmap.__flightBitmap;
		if (bitmap == null || sprite.data.texture == null) return;
		final gl:Dynamic = state.gl;
		final shader = paint.shader;
		// Converted once per shader source, as attach does
		if (shader.__webTileFragment == null)
		{
			final customVertex = shader.glVertexSource != null;
			final precision = FlightWebShaderSource.webPrecision(shader);
			shader.__webTileVertex = customVertex ? FlightWebShaderSource.displayVertex(shader.glVertexSource, true, precision) : FlightWebShaderSource.paintVertex;
			shader.__webTileFragment = customVertex ? FlightWebShaderSource.displayFragment(shader.glFragmentSource, true, precision)
				: FlightWebShaderSource.tileFragment(shader.glFragmentSource);
		}
		final vertex = shader.__webTileVertex;
		final fragment = shader.__webTileFragment;
		final binding = getBinding(state, programs, vertex, fragment);
		final program = binding.program;
		final effect:CustomShaderEffect = cast shader.__getFlightEffect();
		drawMeshBatch(state, proxy, [paint.mesh], binding, effect.uniforms, _ -> {
			final inputs = getShaderTextures(shader, true);
			final atlasInput = inputs.length == 0 ? "openfl_Texture" : inputs[0].name;
			bindExtraTextures(state, program, inputs, 1);
			GlContract.resolveGlTexture(state, sprite.data.texture, true, "srgb");
			gl.uniform1i(gl.getUniformLocation(program, atlasInput), 0);
			gl.uniform2f(gl.getUniformLocation(program, "openfl_TextureSize"), bitmap.width, bitmap.height);
			gl.uniform3f(gl.getUniformLocation(program, "u_brushX"), 1 / bitmap.width, 0, paint.rect.x / bitmap.width);
			gl.uniform3f(gl.getUniformLocation(program, "u_brushY"), 0, 1 / bitmap.height, paint.rect.y / bitmap.height);
			setUniforms(gl, binding, effect.uniforms);
			setColorTransform(gl, program, proxy.colorScaleBias);
		});
	}

	private static function setColorTransform(gl:Dynamic, program:Dynamic, color:ColorScaleBias):Void
	{
		final r = color == null ? 1.0 : color.redScale;
		final g = color == null ? 1.0 : color.greenScale;
		final b = color == null ? 1.0 : color.blueScale;
		final a = color == null ? 1.0 : color.alphaScale;
		final dr = color == null ? 0.0 : color.redBias;
		final dg = color == null ? 0.0 : color.greenBias;
		final db = color == null ? 0.0 : color.blueBias;
		final da = color == null ? 0.0 : color.alphaBias;
		gl.uniform1i(gl.getUniformLocation(program, "openfl_HasColorTransform"), color == null ? 0 : 1);
		gl.uniform4f(gl.getUniformLocation(program, "openfl_ColorMultiplierv"), r, g, b, a);
		gl.uniform4f(gl.getUniformLocation(program, "openfl_ColorOffsetv"), dr, dg, db, da);
		gl.uniform4f(gl.getUniformLocation(program, "openfl_ColorMultiplier"), r, g, b, a);
		gl.uniform4f(gl.getUniformLocation(program, "openfl_ColorOffset"), dr * 255, dg * 255, db * 255, da * 255);
	}

	private static function getShaderTextures(shader:Shader, tile:Bool = false):Array<ShaderTexture>
	{
		final inputs = tile ? shader.__getFlightTileInputs() : shader.__inputBitmapData;
		return [for (input in inputs) {
			name: input.name, bitmap: input.input, texture: getInputTexture(input)
		}];
	}

	private static function getInputTexture(input:ShaderInput<BitmapData>):Texture2D
	{
		var variants = inputTextures.get(input);
		if (variants == null)
		{
			variants = new Map<String, Texture2D>();
			inputTextures.set(input, variants);
		}
		final filter = input.filter ?? Context3DTextureFilter.NEAREST;
		final mipFilter = input.mipFilter ?? Context3DMipFilter.MIPNONE;
		final wrap = input.wrap ?? Context3DWrapMode.CLAMP;
		final key = FlightWebSampler.inputKey(filter, mipFilter, wrap);
		var texture = variants.get(key);
		if (texture == null)
		{
			texture = Texture.createTexture2D({sampler: FlightWebSampler.forInput(filter, mipFilter, wrap)});
			variants.set(key, texture);
		}
		return texture;
	}

	private static function bindExtraTextures(state:GlRenderState, program:Dynamic, inputs:Array<ShaderTexture>, start:Int):Void
	{
		final gl:Dynamic = state.gl;
		for (unit in start...inputs.length)
		{
			final input = inputs[unit];
			final location = gl.getUniformLocation(program, input.name);
			if (location == null) continue;
			gl.activeTexture(gl.TEXTURE0 + unit);
			final bitmap = input.bitmap == null ? null : input.bitmap.__flightBitmap;
			if (bitmap != null)
			{
				Texture.setTextureSource(input.texture, bitmap);
				GlContract.resolveGlTexture(state, input.texture, true, "srgb");
			}
			else GlContract.bindGlTextureRealization(state, null);
			gl.uniform1i(location, unit);
		}
		gl.activeTexture(gl.TEXTURE0);
	}

	private static function getBinding(state:GlRenderState, programs:Map<String, DisplayShaderBinding>, vertex:String, fragment:String):DisplayShaderBinding
	{
		final key = vertex + "\u0000" + fragment;
		var binding = programs.get(key);
		if (binding != null) return binding;
		final gl:Dynamic = state.gl;
		final stock = SceneContract.ensureGlShapeMeshProgram(state);
		final program = GlContract.createGlProgram(state.gl, vertex, fragment, "OpenFL display shader");
		final attributes:Array<ShaderAttribute> = [];
		for (index in 0...gl.getProgramParameter(program, gl.ACTIVE_ATTRIBUTES))
		{
			final active = gl.getActiveAttrib(program, index);
			if (active.name == "a_position") continue;
			final components = switch (active.type : Int)
			{
				case GL.FLOAT: 1;
				case GL.FLOAT_VEC2: 2;
				case GL.FLOAT_VEC3: 3;
				case GL.FLOAT_VEC4: 4;
				default: 0;
			}
			if (components > 0) attributes.push({
				name: active.name, location: gl.getAttribLocation(program, active.name), components: components, buffer: null
			});
		}
		final integerUniforms:Map<String, Bool> = [];
		for (index in 0...gl.getProgramParameter(program, gl.ACTIVE_UNIFORMS))
		{
			final active = gl.getActiveUniform(program, index);
			if (active.type == GL.BOOL || active.type == GL.INT) integerUniforms.set(active.name, true);
		}
		binding = {
			program: program, vertexBuffer: stock.vertexBuffer, indexBuffer: stock.indexBuffer,
			positionLocation: gl.getAttribLocation(program, "a_position"),
			matrixLocation: gl.getUniformLocation(program, "u_matrix"),
			colorLocation: gl.getUniformLocation(program, "u_color"),
			attributes: attributes,
			integerUniforms: integerUniforms
		};
		programs.set(key, binding);
		return binding;
	}

	// As OpenFL's OpenGLRenderer.__getMatrix with PixelSnapping.AUTO, which Context3DGraphics and Context3DShape draw
	// with: an unrotated, unscaled shape is drawn at its world translation rounded to whole pixels. Flight draws at the
	// exact translation, so a quad at x.5 lands half a pixel from stock and rasterizes one column over.
	private static function drawMeshBatch(state:GlRenderState, proxy:RenderProxy2D, meshes:Array<GlShapeMesh>, binding:DisplayShaderBinding,
			values:Dynamic, onProgramBound:GlRenderState->Void, ?atlas:ShaderQuadBatch, ?triangle:ShaderTriangleMesh):Void
	{
		final t = proxy.transform2D;
		final snap = t.b == 0 && t.c == 0 && t.a > 0.999 && t.a < 1.001 && t.d > 0.999 && t.d < 1.001;
		if (!snap)
		{
			drawMeshBatchAt(state, proxy, meshes, binding, values, onProgramBound, atlas, triangle);
			return;
		}
		final tx = t.tx;
		final ty = t.ty;
		t.tx = Math.round(tx);
		t.ty = Math.round(ty);
		try
		{
			drawMeshBatchAt(state, proxy, meshes, binding, values, onProgramBound, atlas, triangle);
		}
		catch (error:Dynamic)
		{
			t.tx = tx;
			t.ty = ty;
			throw error;
		}
		t.tx = tx;
		t.ty = ty;
	}

	private static function drawMeshBatchAt(state:GlRenderState, proxy:RenderProxy2D, meshes:Array<GlShapeMesh>, binding:DisplayShaderBinding,
			values:Dynamic, onProgramBound:GlRenderState->Void, ?atlas:ShaderQuadBatch, ?triangle:ShaderTriangleMesh):Void
	{
		if (binding.attributes.length == 0)
		{
			SceneContract.drawGlShapeMeshBatch(state, proxy, meshes, binding, onProgramBound);
			return;
		}

		final gl:Dynamic = state.gl;
		var vertexOffset = atlas == null ? 0 : atlas.slots[0] * 4;
		for (mesh in meshes)
		{
			final vertexCount = Std.int(mesh.vertices.length / 2);
			SceneContract.drawGlShapeMeshBatch(state, proxy, [mesh], binding, state -> {
				onProgramBound(state);
				for (attribute in binding.attributes)
				{
					if (attribute.name == "a_openflQuadSource")
						uploadAttribute(gl, attribute, atlas.uv != null ? atlas.uv : atlas.sources);
					else if (attribute.name == "a_openflTriangleUVT")
						uploadAttribute(gl, attribute, triangle.uvt);
					else
						bindAttribute(gl, attribute, Reflect.field(values, attribute.name), vertexOffset, vertexCount, atlas?.slots, triangle);
				}
			});
			for (attribute in binding.attributes) gl.disableVertexAttribArray(attribute.location);
			vertexOffset += vertexCount;
		}
	}

	private static function bindAttribute(gl:Dynamic, attribute:ShaderAttribute, value:Dynamic, vertexOffset:Int, vertexCount:Int,
			?quadSlots:Array<Int>, ?triangle:ShaderTriangleMesh):Void
	{
		final values:Array<Float> = value == null ? [] : Std.isOfType(value, Array) ? cast value : [value];
		final components = attribute.components;
		final lastVertex = if (triangle != null) triangle.slotLimit
			else if (quadSlots != null) (quadSlots[quadSlots.length - 1] + 1) * 4
			else vertexOffset + vertexCount;
		final end = lastVertex * components;
		if (values.length > attribute.components && values.length >= end)
		{
			final data = if (triangle != null)
			{
				final gathered = new Float32Array(vertexCount * components);
				for (index in 0...vertexCount)
					for (component in 0...components)
						gathered[index * components + component] = values[triangle.slots[index] * components + component];
				gathered;
			}
			else if (lastVertex - vertexOffset == vertexCount) new Float32Array(values.slice(vertexOffset * components, end)) else {
				final gathered = new Float32Array(vertexCount * components);
				final stride = 4 * components;
				for (quad in 0...quadSlots.length)
					for (component in 0...stride)
						gathered[quad * stride + component] = values[quadSlots[quad] * stride + component];
				gathered;
			};
			uploadAttribute(gl, attribute, data);
		}
		else
		{
			gl.disableVertexAttribArray(attribute.location);
			gl.vertexAttrib4f(attribute.location, values.length > 0 ? values[0] : 0, values.length > 1 ? values[1] : 0,
				values.length > 2 ? values[2] : 0, values.length > 3 ? values[3] : 1);
		}
	}

	private static function uploadAttribute(gl:Dynamic, attribute:ShaderAttribute, data:Float32Array):Void
	{
		if (attribute.buffer == null) attribute.buffer = gl.createBuffer();
		gl.bindBuffer(gl.ARRAY_BUFFER, attribute.buffer);
		gl.bufferData(gl.ARRAY_BUFFER, data, gl.STREAM_DRAW);
		gl.enableVertexAttribArray(attribute.location);
		gl.vertexAttribPointer(attribute.location, attribute.components, gl.FLOAT, false, 0, 0);
	}

	private static function hasTexturedTriangles(commands:Array<Dynamic>):Bool
	{
		var index = 0;
		while (index < commands.length)
		{
			if (commands[index] == "drawTriangles" && commands[index + 4] != null) return true;
			index += 2 + Std.int(commands[index + 1]);
		}
		return false;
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
				result.push(1);
				result.push(4294967295.0);
			}
			else
			{
				for (token in index...end) result.push(commands[token]);
			}
			index = end;
		}
		return result;
	}

	// A region's color is packed RGBA, so the mesh takes its alpha from it, as Flight's mesh shape renderer does
	private static function appendMesh(out:Array<GlShapeMesh>, mesh:PathMesh, color:Float):Void
	{
		if (mesh != null && mesh.vertices.length <= 2 * 65536)
			out.push({vertices: new Float32Array(mesh.vertices), indices: new Uint16Array(mesh.indices), color: color, alpha: 1});
	}

	private static function setUniforms(gl:Dynamic, binding:DisplayShaderBinding, uniforms:Dynamic):Void
	{
		if (uniforms == null) return;
		for (name in Reflect.fields(uniforms))
		{
			if (name == "openfl_TextureSize") continue;
			final location = gl.getUniformLocation(binding.program, name);
			if (location == null) continue;
			final value:Dynamic = Reflect.field(uniforms, name);
			if (binding.integerUniforms.exists(name))
			{
				if (Std.isOfType(value, Array)) gl.uniform1iv(location, value);
				else gl.uniform1i(location, value);
			}
			else if (!Std.isOfType(value, Array)) gl.uniform1f(location, value);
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
		uniform bool u_clipBitmap;
		uniform vec4 u_color;
		out vec4 fragColor;
		void main() {
			if (u_clipBitmap && (any(lessThan(v_texCoord, vec2(0.0))) || any(greaterThanEqual(v_texCoord, vec2(1.0))))) discard;
			fragColor = texture(openfl_Texture, v_texCoord) * u_color.a;
		}";

}
#end
