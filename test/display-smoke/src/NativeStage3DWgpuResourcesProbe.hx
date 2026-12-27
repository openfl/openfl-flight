import haxe.Timer;
import haxe.io.Bytes;
import haxe.io.BytesBuffer;
import haxe.io.Float32Array;
import haxe.io.UInt16Array;
import haxe.io.UInt8Array;
import openfl.Vector;
import openfl.display.Application;
import openfl.display.BitmapData;
import openfl.display3D.Context3D;
import openfl.display3D.IndexBuffer3D;
import openfl.display3D.Program3D;
import openfl.display3D.VertexBuffer3D;
import openfl.display3D.textures.TextureBase;
import openfl.events.ErrorEvent;
import openfl.events.Event;
import openfl.geom.Rectangle;
import openfl.utils.AGALMiniAssembler;
import openfl.utils.ByteArray;

class NativeStage3DWgpuResourcesProbe
{
	private static inline var SIZE = 32;
	private static inline var POSITION = "mov op, va0";
	private static inline var CONSTANT_UV = "mov op, va0\nmov v0, vc0";
	private static inline var SAMPLE_2D = "tex oc, v0, fs0 <2d,nearest,mipnone>";
	private static final directions:Array<Array<Float>> = [
		[1, 0, 0, 1], [-1, 0, 0, 1], [0, 1, 0, 1], [0, -1, 0, 1], [0, 0, 1, 1], [0, 0, -1, 1]
	];

	private final context:Context3D;
	private final winit:Bool;
	private final vertices:VertexBuffer3D;
	private final indices:IndexBuffer3D;
	private final pixels = new BytesBuffer();

	static function main():Void
	{
		final backend = Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND");
		final app = new Application();
		final window = app.createWindow(cast {width: SIZE, height: SIZE, title: "Stage3D resource uploads",
			storageRoot: Sys.args()[0], flightBackend: backend});
		final layer = window.stage.stage3Ds[0];
		var finished = false;
		layer.addEventListener(ErrorEvent.ERROR, (error:ErrorEvent) -> throw error.text);
		layer.addEventListener(Event.CONTEXT3D_CREATE, _ -> {
			final probe = new NativeStage3DWgpuResourcesProbe(layer.context3D, backend == "winit");
			probe.checkBufferViews();
			probe.checkUploadOrdering();
			probe.checkMipmaps();
			probe.checkTextureViewsAndSamplers();
			probe.checkCompressedTextureFormats();
			probe.checkCompressedCube(() -> {
				final result = probe.pixels.getBytes();
				sys.io.File.saveBytes(haxe.io.Path.join([Sys.args()[0], "resources.rgba"]), result);
				Sys.println("resources " + haxe.crypto.Sha256.make(result).toHex());
				Sys.println('PASS Stage3D uploads, independent samplers, mipmaps, cube ATF and disposal on $backend');
				finished = true;
				window.close();
			});
		});
		layer.requestContext3D();
		if (app.exec() != 0 || !finished) throw "Stage3D resource checks did not finish.";
	}

	private function new(context:Context3D, winit:Bool)
	{
		this.context = context;
		this.winit = winit;
		context.configureBackBuffer(SIZE, SIZE, 0, false);
		vertices = context.createVertexBuffer(3, 6);
		indices = context.createIndexBuffer(6);
	}

	private function checkBufferViews():Void
	{
		final vertexData = new ByteArray();
		vertexData.endian = LITTLE_ENDIAN;
		for (index in 0...7) vertexData.writeFloat(99);
		for (value in geometry(32)) vertexData.writeFloat(value);
		vertexData.position = 1;
		vertices.uploadFromByteArray(vertexData, 4, 1, 3);
		final indexData = new ByteArray();
		indexData.endian = LITTLE_ENDIAN;
		for (value in [99, 99, 0, 0, 0, 0, 1, 2]) indexData.writeShort(value);
		indexData.position = 1;
		indices.uploadFromByteArray(indexData, 2, 1, 6);
		if (vertexData.position != 1 || indexData.position != 1) throw "A Stage3D buffer upload moved the source cursor.";
		final program = makeProgram(POSITION, "mov oc, fc0");
		context.setProgram(program);
		context.setProgramConstantsFromVector(FRAGMENT, 0, Vector.ofArray([1., 0., 0., 1.]));
		sample("offset buffer uploads and first index", "ff0000ff", 3);

		// The declared byteLength is ignored on the guarded implementations. The actual view bounds are used.
		vertices.uploadFromTypedArray(Float32Array.fromBytes(vertexData, 28, 18), 1);
		indices.uploadFromTypedArray(UInt16Array.fromBytes(indexData, 10, 3), 1);
		context.setProgramConstantsFromVector(FRAGMENT, 0, Vector.ofArray([0., 1., 0., 1.]));
		sample("vertex and index subviews", "00ff00ff");

		vertices.uploadFromVector(Vector.ofArray(geometry(32)), 0, 3);
		vertices.uploadFromVector(Vector.ofArray([99., 99., 99., 99., 99., 99.].concat(geometry(32))), 1, 1);
		indices.uploadFromVector(Vector.ofArray([0, 1, 2]), 0, 3);
		indices.uploadFromVector(Vector.ofArray([99, 0]), 1, 1);
		indices.uploadFromTypedArray(null);
		vertices.uploadFromTypedArray(null);
		context.setProgramConstantsFromVector(FRAGMENT, 0, Vector.ofArray([0., 0., 1., 1.]));
		sample("shorter vector uploads retain tails", "0000ffff");
		program.dispose();
	}

	private function checkMipmaps():Void
	{
		final texture = context.createTexture(8, 8, BGRA, false);
		for (level in 0...4)
		{
			final size = 8 >> level;
			final color = [0xFF400000, 0xFF008000, 0xFF0000C0, 0xFFFFFFFF][level];
			if (level == 2)
			{
				final useBGRA = winit || (@:privateAccess texture.__glFormat) != (@:privateAccess context.gl).RGBA;
				final data = new ByteArray();
				for (index in 0...3) data.writeByte(42);
				for (index in 0...size * size) writePixel(data, color, useBGRA);
				texture.uploadFromByteArray(data, 3, level);
			}
			else
			{
				final bitmap = new BitmapData(size, size, false, color);
				texture.uploadFromBitmapData(bitmap, level);
				bitmap.dispose();
			}
		}
		final generated = context.createTexture(8, 8, BGRA, false);
		final source = new BitmapData(8, 8, false, 0xFFC08040);
		generated.uploadFromBitmapData(source, 0, true);
		source.dispose();
		final program = makeProgram("mov op, va0\nmov v0, va1", SAMPLE_2D);
		context.setProgram(program);
		context.setVertexBufferAt(1, vertices, 4, FLOAT_2);
		context.setSamplerStateAt(0, REPEAT, NEAREST, MIPNEAREST);
		context.setTextureAt(0, texture);
		sample("uploaded mip level two", "0000c0ff");
		context.setTextureAt(0, generated);
		sample("generated mip chain", "c08040ff");
		final replacement = new BitmapData(8, 8, false, 0xFF204060);
		generated.uploadFromBitmapData(replacement);
		replacement.dispose();
		sample("base upload regenerates mip chain", "204060ff");
		context.setVertexBufferAt(1, null);
		texture.dispose();
		generated.dispose();
		program.dispose();
	}

	private function checkUploadOrdering():Void
	{
		final sampler = makeProgram(CONSTANT_UV, SAMPLE_2D);
		final texture = context.createRectangleTexture(1, 1, BGRA, false);
		final pixel = new BitmapData(1, 1, false, 0xFF0000);
		texture.uploadFromBitmapData(pixel);
		context.setProgram(sampler);
		context.setVertexBufferAt(0, vertices, 0, FLOAT_4);
		context.setProgramConstantsFromVector(VERTEX, 0, Vector.ofArray([0.5, 0.5, 0., 1.]));
		context.setTextureAt(0, texture);
		context.clear();
		context.setScissorRectangle(new Rectangle(0, 0, 10, SIZE));
		context.drawTriangles(indices, 0, 1);

		pixel.setPixel(0, 0, 0x00FF00);
		texture.uploadFromBitmapData(pixel);
		context.setScissorRectangle(new Rectangle(10, 0, 12, SIZE));
		context.drawTriangles(indices, 0, 1);

		final right = geometry(32);
		right[0] = right[12] = 0.375;
		vertices.uploadFromVector(Vector.ofArray(right), 0, 3);
		context.setScissorRectangle(null);
		context.drawTriangles(indices, 0, 1);
		final frame = new BitmapData(SIZE, SIZE, false, 0);
		context.drawToBitmapData(frame);
		if (frame.getPixel(4, 8) != 0xFF0000 || frame.getPixel(16, 8) != 0x00FF00 || frame.getPixel(26, 8) != 0x00FF00)
			throw "An upload changed the results of an earlier Stage3D draw.";
		vertices.uploadFromVector(Vector.ofArray(geometry(32)), 0, 3);
		frame.dispose();
		pixel.dispose();
		texture.dispose();
		sampler.dispose();
	}

	private function checkTextureViewsAndSamplers():Void
	{
		final rectangle = context.createRectangleTexture(3, 2, BGRA, false);
		final useBGRA = winit || (@:privateAccess rectangle.__glFormat) != (@:privateAccess context.gl).RGBA;
		final bytes = new ByteArray();
		for (index in 0...5) bytes.writeByte(42);
		for (index in 0...6) writePixel(bytes, 0xFFB03070, useBGRA);
		bytes.position = 2;
		rectangle.uploadFromByteArray(bytes, 5);
		if (bytes.position != 2) throw "The rectangle upload moved the source cursor.";
		final single = makeProgram(CONSTANT_UV, SAMPLE_2D);
		context.setProgram(single);
		context.setProgramConstantsFromVector(VERTEX, 0, Vector.ofArray([0.5, 0.5, 0., 1.]));
		context.setTextureAt(0, rectangle);
		sample("rectangle ByteArray offset", "b03070ff");
		final source = new ByteArray();
		for (index in 0...7) source.writeByte(42);
		for (index in 0...6) writePixel(source, 0xFF3070B0, useBGRA);
		final view = UInt8Array.fromBytes(source, 7, 24);
		rectangle.uploadFromTypedArray(view);
		sample("rectangle typed subview", "3070b0ff");
		var rejected = false;
		try rectangle.uploadFromTypedArray(view.subarray(0, 23)) catch (_:openfl.errors.RangeError) rejected = true;
		if (!rejected) throw "The insufficient rectangle subview was accepted.";
		sample("rejected upload retains the image", "3070b0ff");
		rectangle.dispose();
		sample("disposed rectangle binds the default sample", "000000ff");
		single.dispose();

		final bitmap = new BitmapData(2, 2, false, 0xFF00FF00);
		bitmap.setPixel(0, 0, 0xFF0000);
		bitmap.setPixel(0, 1, 0xFF0000);
		final texture = context.createTexture(2, 2, BGRA, false);
		texture.uploadFromBitmapData(bitmap);
		// SDL's existing texture-object sampler state needs distinct textures for this control.
		final repeat = winit ? texture : context.createTexture(2, 2, BGRA, false);
		if (!winit) repeat.uploadFromBitmapData(bitmap);
		bitmap.dispose();
		final dual = makeProgram(CONSTANT_UV, "tex ft0, v0, fs0 <2d,nearest,mipnone,clamp>\n"
			+ "tex ft1, v0, fs1 <2d,linear,mipnone,repeat>\nadd oc, ft0, ft1");
		context.setProgram(dual);
		context.setProgramConstantsFromVector(VERTEX, 0, Vector.ofArray([1.125, 0.5, 0., 1.]));
		context.setTextureAt(0, texture);
		context.setTextureAt(1, repeat);
		sample("independent wrap and filter samplers", "bfff00ff");
		context.setTextureAt(1, null);
		sample("unbind keeps the other sampler", "00ff00ff");
		if (!winit) repeat.dispose();
		texture.dispose();
		dual.dispose();
	}

	private function checkCompressedTextureFormats():Void
	{
		vertices.uploadFromVector(Vector.ofArray(geometry(1)), 0, 3);
		indices.uploadFromVector(Vector.ofArray([0, 1, 2]), 0, 3);
		context.setProgramConstantsFromVector(VERTEX, 0, Vector.ofArray([0.5, 0.5, 0., 1.]));
		context.setProgramConstantsFromVector(FRAGMENT, 0, Vector.ofArray([1., 0., 0., 0.]));
		// Copy alpha into green before forcing an opaque output for exact readback.
		final program = makeProgram(CONSTANT_UV,
			"tex ft0, v0, fs0 <2d,nearest,mipnone,dxt5>\nmov ft0.y, ft0.w\nmov ft0.w, fc0.x\nmov oc, ft0");
		context.setProgram(program);
		final texture = context.createTexture(4, 4, COMPRESSED_ALPHA, false);
		texture.uploadCompressedTextureFromByteArray(alphaAtf(), 1);
		context.setTextureAt(0, texture);
		assertSample("BC3 color and alpha", "ff8000ff", 0);
		texture.uploadCompressedTextureFromByteArray(etc2Atf(), 1);
		assertSample("unsupported ETC2 uses an opaque black fallback", "000000ff", 0);
		texture.dispose();
		program.dispose();
	}

	private function checkCompressedCube(done:Void->Void):Void
	{
		final cube = context.createCubeTexture(4, COMPRESSED, false);
		final discarded = context.createCubeTexture(4, COMPRESSED, false);
		final payload = cubeAtf();
		final program = makeProgram(CONSTANT_UV, "tex oc, v0, fs0 <cube,nearest,mipnone,dxt1>");
		final bitmap = new BitmapData(4, 4, false, 0xFF804020);
		for (side in 0...6) cube.uploadFromBitmapData(bitmap, side);
		bitmap.dispose();
		context.setProgram(program);
		context.setTextureAt(0, cube);
		context.setSamplerStateAt(0, CLAMP, NEAREST, MIPNEAREST);
		context.setProgramConstantsFromVector(VERTEX, 0, Vector.ofArray(directions[0]));
		sample("generate raw cube mipmaps", "804020ff");
		discarded.addEventListener(Event.TEXTURE_READY, _ -> throw "A disposed ATF texture dispatched TEXTURE_READY.");
		discarded.uploadCompressedTextureFromByteArray(payload, 1, true);
		discarded.dispose();
		var requested = false;
		cube.addEventListener(Event.TEXTURE_READY, event -> {
			if (!requested || event.target != cube) throw "Cube ATF readiness was not delivered asynchronously to the texture.";
			context.setSamplerStateAt(0, CLAMP, NEAREST, MIPNONE);
			final colors = ["ff0000ff", "00ff00ff", "0000ffff", "00ffffff", "ff00ffff", "ffff00ff"];
			for (index in 0...directions.length)
			{
				context.setProgramConstantsFromVector(VERTEX, 0, Vector.ofArray(directions[index]));
				sample('BC1 cube face $index', colors[index]);
			}
			var rejected = false;
			try cube.uploadCompressedTextureFromByteArray(new ByteArray(), 1) catch (_:openfl.errors.IllegalOperationError) rejected = true;
			if (!rejected) throw "A malformed ATF upload was accepted.";
			sample("rejected ATF retains the compressed cube", "ffff00ff");
			cube.dispose();
			sample("disposed BC1 cube binds the default sample", "000000ff");
			program.dispose();
			vertices.dispose();
			indices.dispose();
			context.dispose(false);
			Timer.delay(done, 25);
		});
		cube.uploadCompressedTextureFromByteArray(payload, 1, true);
		requested = true;
	}

	private function makeProgram(vertex:String, fragment:String):Program3D
		return new AGALMiniAssembler().assemble2(context, 1, vertex, fragment);

	private function sample(label:String, expected:String, firstIndex:Int = 0):Void
	{
		pixels.add(Bytes.ofHex(assertSample(label, expected, firstIndex)));
	}

	private function assertSample(label:String, expected:String, firstIndex:Int):String
	{
		context.setVertexBufferAt(0, vertices, 0, FLOAT_4);
		context.clear(0, 0, 0, 1);
		context.drawTriangles(indices, firstIndex, 1);
		final actual = new BitmapData(1, 1, true, 0);
		context.drawToBitmapData(actual, new Rectangle(8, 8, 1, 1));
		final argb = actual.getPixel32(0, 0);
		actual.dispose();
		final rgba = StringTools.hex((argb << 8) | (argb >>> 24), 8).toLowerCase();
		if (rgba != expected) throw '$label sampled $rgba, expected $expected.';
		return rgba;
	}

	private static function geometry(uv:Float):Array<Float>
	{
		return [-1., -1., 0., 1., 0., 0., 3., -1., 0., 1., uv, 0., -1., 3., 0., 1., 0., uv];
	}

	private static function writePixel(bytes:ByteArray, color:Int, bgra:Bool):Void
	{
		bytes.writeByte(bgra ? color : color >>> 16);
		bytes.writeByte(color >>> 8);
		bytes.writeByte(bgra ? color >>> 16 : color);
		bytes.writeByte(color >>> 24);
	}

	private static function cubeAtf():ByteArray
	{
		final bytes = new ByteArray();
		bytes.writeByte(0);
		bytes.writeUTFBytes("ATF");
		final bodyLength = 4 + 6 * 3 * 17;
		for (value in [0, bodyLength >> 8, bodyLength & 255, 0x83, 2, 2, 3]) bytes.writeByte(value);
		for (color in [0xF800, 0x07E0, 0x001F, 0x07FF, 0xF81F, 0xFFE0])
			for (mip in 0...3)
				for (value in [0, 0, 8, color & 255, color >> 8, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]) bytes.writeByte(value);
		return bytes;
	}

	private static function alphaAtf():ByteArray
	{
		final bytes = new ByteArray();
		bytes.writeByte(0);
		bytes.writeUTFBytes("ATF");
		for (value in [0, 0, 29, 0x05, 2, 2, 1, 0, 0, 16]) bytes.writeByte(value);
		for (value in [128, 0, 0, 0, 0, 0, 0, 0, 0, 0xF8, 0, 0, 0, 0, 0, 0]) bytes.writeByte(value);
		for (_ in 0...9) bytes.writeByte(0);
		return bytes;
	}

	private static function etc2Atf():ByteArray
	{
		final bytes = new ByteArray();
		bytes.writeByte(0);
		bytes.writeUTFBytes("ATF");
		for (value in [0, 0, 0, 255, 3, 0, 0, 0, 36, 0x05, 2, 2, 1]) bytes.writeByte(value);
		for (_ in 0...12) bytes.writeByte(0);
		for (value in [0, 0, 0, 16]) bytes.writeByte(value);
		for (_ in 0...16) bytes.writeByte(0);
		return bytes;
	}
}
