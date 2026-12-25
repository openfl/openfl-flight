import flight.FlightNode;
import haxe.io.Bytes;
import openfl.display._internal.BitmapSpriteTexture;
import openfl.display._internal.BitmapStorage;
import openfl.display._internal.BitmapStorage.BitmapHandle;
import openfl.display._internal.FlightDesktopHost;
import openfl.display._internal.FlightDesktopHost.FlightDesktopBackend;
import openfl.display._internal.FlightDesktopTiles;
import openfl.display._internal.TileNodes;
import openfl.display._internal.TileNodes.TileRenderOptions;
import openfl.display3D._internal.Stage3DGL.GLContext;
import openfl.geom.ColorTransform;
import openfl.geom.Rectangle;

class NativeTileRenderingSmoke
{
	static function main():Void
	{
		final backend:FlightDesktopBackend = Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND") == "winit" ? WINIT : SDL;
		final host = new FlightDesktopHost("OpenFL native tile rendering", 48, 16, true, Sys.args()[0], "openfl-tile-rendering", backend);
		final frame = new TileFrame(host);
		final root = TileNodes.createContainer();
		final group = TileNodes.createContainer();
		final atlas = BitmapStorage.createPremultiplied(12, 6, 0x603020FF);
		final overlay = BitmapStorage.createPremultiplied(2, 2, 0x001000FF);
		final color = new ColorTransform(0, 1, 1, 1, 10);
		final options:TileRenderOptions = {alphaEnabled: false, blendModeEnabled: true, colorTransformEnabled: true};
		var faded:FlightNode = null;
		var tinted:FlightNode = null;
		var shaded:FlightNode = null;
		var subtract:FlightNode = null;
		var hidden:FlightNode = null;
		var failure:Null<haxe.Exception> = null;
		try
		{
			for (y in 0...6)
				for (x in 6...12) BitmapStorage.write(atlas, x, y, 0x204060FF);
			NativeBitmapSceneContent.addBitmap(root, 0, 0, 48, 16, 0x807060);
			TileNodes.add(root, group);
			TileNodes.setClip(group, 39, 6);
			faded = TileAtlasScene.addTile(group, atlas, 0, 0);
			tinted = TileAtlasScene.addTile(group, atlas, 7, 0);
			shaded = TileAtlasScene.addTile(group, atlas, 14, 6);
			subtract = TileAtlasScene.addTile(group, atlas, 21, 0);
			hidden = TileAtlasScene.addTile(group, atlas, 28, 6);
			TileAtlasScene.addTile(group, atlas, 36, 6).free();
			TileNodes.setAppearance(faded, 0.25, null, true, options);
			TileNodes.setAppearance(subtract, 1, SUBTRACT, true, options);
			TileNodes.setAppearance(hidden, 0, null, true, options);
			TileNodes.setColor(tinted, color);
			final source = "varying vec2 openfl_TextureCoordv;
				varying float openfl_Alphav;
				uniform sampler2D openfl_Texture;
				uniform sampler2D overlay;
				uniform float gain;
				vec4 readTexture(sampler2D, vec2);
				vec4 readTexture(sampler2D image, vec2 coord) {
					return texture2D(image, coord);
				}
				vec4 combine(sampler2D atlas, sampler2D accent, vec2 coord) {
					vec4 base = readTexture(atlas, coord).bgra;
					base.rgb += readTexture((accent), vec2(0.5)).rgb;
					return base;
				}
				void main() {
					gl_FragColor = combine(openfl_Texture, overlay, openfl_TextureCoordv) * openfl_Alphav * gain;
				}";
			final vertex = "attribute vec4 openfl_Position;
				attribute vec2 openfl_TextureCoord;
				attribute float openfl_Alpha;
				uniform mat4 openfl_Matrix;
				varying vec2 openfl_TextureCoordv;
				varying float openfl_Alphav;
				void main() {
					gl_Position = openfl_Matrix * (openfl_Position + vec4(1.0, 0.0, 0.0, 0.0));
					openfl_TextureCoordv = openfl_TextureCoord;
					openfl_Alphav = openfl_Alpha;
				}";
			final shaderSources = FlightDesktopTiles.encodeShaderSources(source, vertex, true, ["gain"], ["openfl_Texture", "overlay"]);
			FlightDesktopTiles.setShader(shaded, shaderSources, {gain: 1.0}, ["openfl_Texture", "overlay"]);
			FlightDesktopTiles.setShaderInput(shaded, 1, overlay, false);

			frame.draw(root);
			frame.checkPixel(2, 0x603020);
			frame.checkPixel(9, 0x0A3020);
			frame.checkPixel(14, 0x807060);
			frame.checkPixel(16, 0x605020);
			frame.checkPixel(23, 0x204040);
			frame.checkPixel(30, 0x807060);
			frame.checkPixel(37, 0x204060);
			frame.checkPixel(40, 0x807060);

			options.blendModeEnabled = false;
			TileNodes.setAppearance(subtract, 1, SUBTRACT, true, options);
			TileNodes.setColor(tinted, null);
			FlightDesktopTiles.setShader(shaded, null, null);
			TileNodes.setClip(group, 42, 6);
			frame.draw(root);
			frame.checkPixel(9, 0x603020);
			frame.checkPixel(16, 0x204060);
			frame.checkPixel(23, 0x603020);
			frame.checkPixel(40, 0x204060);

			TileNodes.setColor(tinted, new ColorTransform(0, 1, 1, 1, 10, 0, 0, -255));
			frame.draw(root);
			frame.checkPixel(9, 0x807060);
		}
		catch (error:haxe.Exception)
		{
			failure = error;
		}
		FlightNode.freeNullable(faded);
		FlightNode.freeNullable(tinted);
		FlightNode.freeNullable(shaded);
		FlightNode.freeNullable(subtract);
		FlightNode.freeNullable(hidden);
		group.free();
		root.free();
		frame.close();
		host.close();
		BitmapStorage.dispose(atlas);
		BitmapStorage.dispose(overlay);
		if (failure != null) throw failure;
		Sys.println('PASS $backend tile alpha, color transform, subtract blend, clipping, and custom shader');
	}
}

@:access(openfl.display._internal.FlightDesktopHost)
private class TileFrame
{
	private final host:FlightDesktopHost;
	private final gl:GLContext;
	private var captured:BitmapHandle;

	public function new(host:FlightDesktopHost)
	{
		this.host = host;
		gl = host.backend == SDL ? new GLContext(() -> host.makeGlContextCurrent()) : null;
		if (gl == null && !FlightDesktopTiles.enableCapture(host.renderTarget))
			throw "Could not enable Winit tile frame capture.";
	}

	public function draw(root:FlightNode):Void
	{
		if (gl != null)
		{
			if (!host.drawGlScene(root, () -> {}) || gl.getError() != 0) throw "Could not render the SDL tile scene.";
			return;
		}
		if (!host.pump(true) || !host.renderScene(root)) throw "Could not render the Winit tile scene.";
		BitmapStorage.dispose(captured);
		captured = FlightDesktopTiles.capture(host.renderTarget);
		if (captured == null) throw "Could not read the Winit tile scene.";
	}

	public function checkPixel(x:Int, expected:Int):Void
	{
		var result:Int;
		if (gl == null) result = BitmapStorage.read(captured, x, 2) >>> 8;
		else
		{
			final pixel = Bytes.alloc(4);
			gl.readPixels(x, 13, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, pixel);
			result = pixel.get(0) << 16 | pixel.get(1) << 8 | pixel.get(2);
		}
		if (result != expected) throw 'Tile pixel at x=$x was ${StringTools.hex(result, 6)}, expected ${StringTools.hex(expected, 6)}.';
	}

	public function close():Void BitmapStorage.dispose(captured);
}

private class TileAtlasScene
{
	public static function addTile(group:FlightNode, atlas:BitmapHandle, x:Int, sourceX:Int):FlightNode
	{
		final sprite = flight.Scene2D.createSprite();
		final local = flight.Geometry.createMatrix(1, 0, 0, 1, x, 0);
		flight.Node.setNodeLocalMatrix(sprite, local);
		flight.Geometry.freeMatrix(local);
		BitmapSpriteTexture.assign(sprite, atlas, false, new Rectangle(sourceX, 0, 6, 6));
		TileNodes.add(group, sprite);
		return sprite;
	}
}
