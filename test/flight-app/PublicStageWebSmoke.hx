import js.Browser;
import js.html.CanvasElement;
import js.html.PointerEvent;
import js.html.WheelEvent;
import js.lib.Uint8Array;
import flight.esm.Signals;
import flight.esm.scene2d_gl.Contract as SceneGL;
import openfl.Lib;
import openfl.Vector;
import openfl.display.Application;
import openfl.display.Bitmap;
import openfl.display.BitmapData;
import openfl.display.BitmapDataChannel;
import openfl.display.BlendMode;
import openfl.display.DisplayObjectContainer;
import openfl.display.DisplayObjectShader;
import openfl.display.GraphicsShader;
import openfl.display.PNGEncoderOptions;
import openfl.display.Shape;
import openfl.display.SimpleButton;
import openfl.display.Sprite;
import openfl.display.StageAlign;
import openfl.display.StageScaleMode;
import openfl.display.Tile;
import openfl.display.TileContainer;
import openfl.display.Tilemap;
import openfl.display.Tileset;
import openfl.display.Window;
import openfl.errors.Error;
import openfl.events.Event;
import openfl.events.EventDispatcher;
import openfl.events.MouseEvent;
import openfl.external.ExternalInterface;
import openfl.filters.ColorMatrixFilter;
import openfl.filters.DisplacementMapFilter;
import openfl.filters.DisplacementMapFilterMode;
import openfl.filters.GlowFilter;
import openfl.filters.BitmapFilterShader;
import openfl.filters.ShaderFilter;
import openfl.geom.ColorTransform;
import openfl.events.UncaughtErrorEvent;
import openfl.geom.Matrix;
import openfl.geom.Point;
import openfl.geom.Rectangle;
import openfl.ui.Mouse;
import openfl.utils.ByteArray;

class PublicStageWebSmoke
{
	static function main():Void
	{
		checkDetachedDraw();
		checkVectorMaskDraw();
		if (ExternalInterface.objectID != null) throw "ExternalInterface found an element before creating a Window.";
		ExternalInterface.addCallback("beforeWindow", () -> false);
		final app = new Application();
		final window = app.createWindow({width: 160, height: 100, resizable: true, context: {background: 0x111111}});
		final stage = window.stage;
		// These unqualified cases must resolve exactly as they do in FlxG.initRenderMethod.
		final tileRenderer = switch (stage.window.context.type)
		{
			case OPENGL, OPENGLES, WEBGL: true;
			default: false;
		};
		if (!tileRenderer || window.context.webgl == null) throw "The browser Stage did not expose its WebGL context.";
		final root = Lib.current;
		if (Lib.application != app || root.stage != stage || root.parent != stage)
			throw "Lib.current is detached from the application Stage.";
		final canvas:CanvasElement = cast Browser.document.querySelector("canvas");
		canvas.id = "openfl-stage-probe";
		ExternalInterface.addCallback("echoOpenFL", (value:String) -> value + " on Stage");
		final echo = Reflect.field(canvas, "echoOpenFL");
		if (!ExternalInterface.available || ExternalInterface.objectID != canvas.id || Reflect.hasField(canvas, "beforeWindow")
			|| !Reflect.isFunction(echo) || Reflect.callMethod(canvas, echo, ["OpenFL"]) != "OpenFL on Stage"
			|| ExternalInterface.call("document.getElementById", canvas.id) != canvas)
			throw "ExternalInterface did not use the public browser Window element.";
		checkUncaughtErrors(root);
		checkInteractionMetadata(root, canvas);
		StageScale9Fixture.add(root, 88, 30);
		checkMouseRouting(root, canvas);
		checkScaledPointer(root, canvas);
		checkButton(root, canvas);

		final sprite = new Sprite();
		sprite.x = 6;
		sprite.y = 3;
		sprite.doubleClickEnabled = true;
		sprite.graphics.beginFill(0x164BDC);
		sprite.graphics.drawRect(8, 6, 45, 30);
		sprite.graphics.endFill();
		final events = new Array<String>();
		for (type in [Event.ADDED, Event.ADDED_TO_STAGE, Event.ENTER_FRAME, Event.FRAME_CONSTRUCTED, Event.EXIT_FRAME, Event.RENDER])
		{
			sprite.addEventListener(type, event -> {
				if (!events.contains(event.type)) events.push(event.type);
				if (event.type == Event.RENDER)
				{
					final expected = [Event.ADDED, Event.ADDED_TO_STAGE, Event.ENTER_FRAME, Event.FRAME_CONSTRUCTED, Event.EXIT_FRAME, Event.RENDER];
					if (events.join(",") != expected.join(",") || sprite.stage != stage) throw 'Unexpected Stage event order $events';
					Browser.document.body.dataset.flightApp = "ready";
				}
			});
		}
		sprite.addEventListener(MouseEvent.MOUSE_DOWN, event -> {
			if (event.target != sprite || event.currentTarget != sprite || event.stageX != 28 || event.stageY != 12
				|| event.localX != 22 || event.localY != 9 || !event.buttonDown)
			{
				throw 'Wrong hit target or coordinates ${event.stageX},${event.stageY},${event.localX},${event.localY}';
			}
		});
		final clicks = new Array<String>();
		for (type in [MouseEvent.MOUSE_UP, MouseEvent.CLICK, MouseEvent.DOUBLE_CLICK])
		{
			sprite.addEventListener(type, event -> {
				if (event.target != sprite || event.currentTarget != sprite || event.buttonDown) throw "Unexpected click state";
				clicks.push(event.type);
				if (event.type == MouseEvent.DOUBLE_CLICK)
				{
					if (clicks.join(",") != "mouseUp,click,mouseUp,click,doubleClick") throw 'Unexpected click order $clicks';
					Browser.document.body.dataset.flightApp = "pass";
				}
			});
		}
		root.addChild(sprite);

		final bitmapData = new BitmapData(18, 14, true, 0xff994010);
		bitmapData.fillRect(new Rectangle(2, 2, 10, 10), 0xffbb304c);
		if (bitmapData.getPixel32(5, 5) != 0xffbb304c) throw "BitmapData pixel mutation failed";
		final encoded = bitmapData.encode(bitmapData.rect, new PNGEncoderOptions());
		if (encoded == null) throw "BitmapData PNG encoding failed";
		final position = encoded.position;
		final rawAlpha = new ByteArray();
		for (_ in 0...(bitmapData.width * bitmapData.height)) rawAlpha.writeByte(128);
		BitmapData.loadFromBytes(encoded, rawAlpha).onError(error -> throw error).onComplete(masked -> {
			if (masked.width != bitmapData.width || masked.height != bitmapData.height || (masked.getPixel32(5, 5) >>> 24) != 128
				|| encoded.position != position || rawAlpha.position != rawAlpha.length) throw "BitmapData PNG alpha decode failed";
			final base64 = haxe.crypto.Base64.encode(encoded);
			BitmapData.loadFromBase64(base64, "image/png").onError(error -> throw error).onComplete(decoded -> {
				if (decoded.getPixel32(5, 5) != 0xffbb304c) throw "BitmapData base64 decode changed the pixel";
				Browser.document.body.dataset.bitmapDecode = "pass";
			});
		});
		final bitmap = new Bitmap(bitmapData);
		bitmap.x = 80;
		bitmap.y = 15;
		root.addChild(bitmap);

		final shape = new Shape();
		shape.graphics.beginFill(0xf0a040);
		shape.graphics.drawRoundRect(0, 0, 22, 14, 14, 6);
		shape.graphics.endFill();
		shape.x = 120;
		shape.y = 16;
		root.addChild(shape);
		final capture = new BitmapData(32, 24, true, 0);
		capture.draw(shape, new Matrix(1, 0, 0, 1, 3, 2));
		if (capture.getPixel32(10, 8) != 0xfff0a040 || capture.getPixel32(0, 0) != 0)
			throw "BitmapData.draw did not capture the attached Shape in local coordinates.";

		final hidden = new Sprite();
		hidden.x = 40;
		hidden.y = 28;
		hidden.visible = false;
		hidden.transform.colorTransform = new ColorTransform(0, 1, 1, 1);
		hidden.alpha = 0.25;
		root.addChild(hidden);
		final graphic = new Shape();
		graphic.graphics.beginFill(0x1144aa);
		graphic.graphics.drawRect(0, 0, 8, 8);
		graphic.graphics.endFill();
		graphic.x = 4;
		graphic.y = 3;
		hidden.addChild(graphic);
		final image = new Bitmap(bitmapData);
		image.x = 16;
		hidden.addChild(image);
		final hiddenBitmap = new Bitmap(new BitmapData(3, 3, false, 0xFFFFFF));
		hiddenBitmap.visible = false;
		hidden.addChild(hiddenBitmap);
		final treeCapture = new BitmapData(40, 20, true, 0);
		treeCapture.draw(hidden, new Matrix(1, 0, 0, 1, 2, 1));
		if (treeCapture.getPixel32(8, 6) != 0xff1144aa || treeCapture.getPixel32(23, 6) != 0xffbb304c
			|| treeCapture.getPixel32(3, 2) != 0 || hidden.visible || hidden.alpha != 0.25 || hidden.transform.colorTransform.redMultiplier != 0)
			throw "BitmapData.draw did not render the hidden root and preserve descendant visibility.";

		final atlas = new BitmapData(20, 10, true, 0xff994010);
		atlas.fillRect(new Rectangle(10, 0, 10, 10), 0xff22cc88);
		final tiles = new Tilemap(40, 20, new Tileset(atlas, [new Rectangle(10, 0, 10, 10)]), false);
		tiles.addTile(new Tile(0));
		tiles.x = 82;
		tiles.y = 70;
		root.addChild(tiles);
		checkCache(window, root);
		checkStageMask(window, root);
		checkNodeFilters(window, root);
		checkGraphicsBlendOverride(window, root);
		checkShaderFilter(window, root);
		checkGraphicsShaderFill(window, root);
		checkDisplacementMapFilter(window, root);
		checkTileRendering(window, root);
		stage.invalidate();
	}

	private static function checkDetachedDraw():Void
	{
		final parent = new Sprite();
		parent.x = 60;
		parent.y = 70;
		parent.scrollRect = new Rectangle(1, 0, 5, 4);
		final child = new Shape();
		child.x = 1;
		child.graphics.beginFill(0xAA2200);
		child.graphics.drawRect(0, 0, 9, 4);
		child.graphics.endFill();
		parent.addChild(child);
		final bitmap = new BitmapData(10, 12, true, 0);
		bitmap.draw(parent, new Matrix(0, 1, -1, 0, 6, 2), new ColorTransform(0, 1, 1, 1, 0, 0, 0xBB),
			null, new Rectangle(0, 0, 10, 6));
		if (bitmap.getPixel32(4, 3) != 0xFF0022BB || bitmap.getPixel32(7, 3) != 0
			|| bitmap.getPixel32(4, 7) != 0 || parent.x != 60 || parent.y != 70)
			throw "BitmapData.draw did not preserve rotated clipping for a detached display tree.";
		Browser.document.body.dataset.detachedDraw = "pass";
	}

	private static function checkTileRendering(window:Window, root:DisplayObjectContainer):Void
	{
		final backing = new Shape();
		backing.graphics.beginFill(0x807060);
		backing.graphics.drawRect(75, 91, 47, 6);
		backing.graphics.endFill();
		root.addChild(backing);
		final atlas = new BitmapData(12, 6, false, 0x603020);
		atlas.fillRect(new Rectangle(6, 0, 6, 6), 0xFF204060);
		final map = new Tilemap(39, 6, new Tileset(atlas, [new Rectangle(0, 0, 6, 6), new Rectangle(6, 0, 6, 6)]), false);
		map.x = 75;
		map.y = 91;
		map.tileAlphaEnabled = false;
		root.addChild(map);

		final faded = new Tile(0);
		faded.alpha = 0.25;
		map.addTile(faded);
		final group = new TileContainer(7);
		group.colorTransform = new ColorTransform(0, 1, 1, 1, 10);
		map.addTile(group);
		group.addTile(new Tile(0));
		final shaded = new Tile(1, 14);
		final tileShader = new MultiInputTileShader();
		tileShader.overlay.input = new BitmapData(1, 1, true, 0xFF001000);
		tileShader.paintOffset.value = [0.0, 0.0, 4.0, 4.0];
		tileShader.useOffset.value = [true];
		shaded.shader = tileShader;
		map.addTile(shaded);
		final subtract = new Tile(0, 21);
		subtract.blendMode = BlendMode.SUBTRACT;
		map.addTile(subtract);
		final hidden = new Tile(1, 28);
		hidden.alpha = 0;
		map.addTile(hidden);
		map.addTile(new Tile(1, 36));

		final captured = new BitmapData(44, 6, true, 0);
		captured.draw(map);
		if (captured.getPixel32(2, 2) != 0xFF603020 || captured.getPixel32(37, 2) != 0xFF204060 || captured.getPixel32(40, 2) != 0)
			throw "BitmapData.draw did not apply tile flags and the Tilemap clip.";

		final gl:Dynamic = (@:privateAccess window.__webWindow.frame).context;
		var step = 0;
		Signals.connectSignalTracked(cast window.onRender, _ -> {
			switch (step++)
			{
				case 0:
					checkCachePixel(gl, 77, 93, 0x603020);
					checkCachePixel(gl, 84, 93, 0x0A3020);
					checkCachePixel(gl, 89, 93, 0x807060);
					checkCachePixel(gl, 91, 93, 0x605020);
					checkCachePixel(gl, 90, 91, 0x605020);
					checkCachePixel(gl, 90, 96, 0x807060);
					checkCachePixel(gl, 98, 93, 0x204040);
					checkCachePixel(gl, 105, 93, 0x807060);
					checkCachePixel(gl, 112, 93, 0x204060);
					checkCachePixel(gl, 115, 93, 0x807060);
					map.tileAlphaEnabled = true;
					map.tileBlendModeEnabled = false;
					map.tileColorTransformEnabled = false;
					map.shader = new SwizzleTileShader();
					shaded.shader = new DisplayObjectShader();
					map.width = 42;
				case 1:
					checkCachePixel(gl, 77, 93, 0x686060);
					checkCachePixel(gl, 84, 93, 0x203060);
					checkCachePixel(gl, 91, 93, 0x204060);
					checkCachePixel(gl, 98, 93, 0x203060);
					checkCachePixel(gl, 115, 93, 0x604020);
					root.removeChild(map);
					root.removeChild(backing);
					Browser.document.body.dataset.tileRendering = "pass";
				default:
			}
		});
	}

	private static function checkVectorMaskDraw():Void
	{
		final parent = new Sprite();
		final target = new Shape();
		target.x = 3;
		target.y = 2;
		target.graphics.beginFill(0x33AA55);
		target.graphics.drawRect(0, 0, 8, 8);
		target.graphics.endFill();
		parent.addChild(target);

		final mask = new Shape();
		mask.x = 4;
		mask.y = 3;
		mask.graphics.beginFill(0xFF0000);
		mask.graphics.moveTo(0, 0);
		mask.graphics.lineTo(7, 0);
		mask.graphics.lineTo(0, 7);
		mask.graphics.lineTo(0, 0);
		mask.graphics.endFill();
		parent.addChild(mask);
		target.mask = mask;

		final bitmap = new BitmapData(16, 12, true, 0);
		bitmap.draw(parent);
		if (bitmap.getPixel32(5, 4) != 0xFF33AA55 || bitmap.getPixel32(9, 8) != 0 || bitmap.getPixel32(3, 2) != 0)
			throw "BitmapData.draw did not use the translated vector mask without painting it.";
		target.scrollRect = new Rectangle(2, 0, 4, 8);
		bitmap.fillRect(bitmap.rect, 0);
		bitmap.draw(parent);
		if (bitmap.getPixel32(5, 4) != 0xFF33AA55 || bitmap.getPixel32(8, 4) != 0 || !mask.visible || target.mask != mask)
			throw "BitmapData.draw did not intersect a vector mask with the scroll rectangle.";
		Browser.document.body.dataset.vectorMaskDraw = "pass";
	}

	private static function checkCache(window:Window, root:DisplayObjectContainer):Void
	{
		final shape = new Shape();
		shape.graphics.beginFill(0x2244AA);
		shape.graphics.drawRect(2, 1, 9, 7);
		shape.graphics.endFill();
		shape.x = 45;
		shape.y = 65;
		final requested = new Matrix(2, 0, 0, 2);
		shape.cacheAsBitmapMatrix = requested;
		if (shape.cacheAsBitmapMatrix == requested || shape.cacheAsBitmapMatrix != shape.cacheAsBitmapMatrix)
			throw "cacheAsBitmapMatrix did not retain its own matrix instance.";
		shape.cacheAsBitmap = true;
		root.addChild(shape);
		final frame = @:privateAccess window.__webWindow.frame;
		final gl:Dynamic = frame.context;
		var step = 0;
		var snapshot:Array<Dynamic> = null;
		var previous:flight.esm.types.render_contract.Types.RenderCache = null;
		Signals.connectSignalTracked(cast window.onRender, _ -> {
			final entry = @:privateAccess frame.bitmapCaches.entries.get(shape);
			switch (step++)
			{
				case 0:
					if (entry == null) throw "The public bitmap cache was not created.";
					previous = entry.cache;
					final target = SceneGL.getGlRenderCacheTarget(@:privateAccess frame.state, entry.cache);
					if (target == null || target.width != 18 || target.height != 14) throw "cacheAsBitmapMatrix did not scale the raster target.";
					snapshot = entry.content;
					checkCachePixel(gl, 50, 69);
					shape.x = 55;
				case 1:
					if (entry.content != snapshot) throw "An explicit cache matrix should retain its raster when translated.";
					checkCachePixel(gl, 60, 69);
					shape.graphics.clear();
					shape.graphics.beginFill(0x884433);
					shape.graphics.drawRect(2, 1, 9, 7);
					shape.graphics.endFill();
					shape.cacheAsBitmapMatrix = null;
				case 2:
					final target = SceneGL.getGlRenderCacheTarget(@:privateAccess frame.state, entry.cache);
					if (target == null || target.width != 9 || target.height != 7) throw "Clearing the cache matrix did not use the default raster size.";
					checkCachePixel(gl, 60, 69, 0x884433);
					shape.cacheAsBitmap = false;
				case 3:
					if (entry != null || SceneGL.getGlRenderCacheTarget(@:privateAccess frame.state, previous) != null)
						throw "Disabling cacheAsBitmap retained its render target.";
					checkCachePixel(gl, 60, 69, 0x884433);
					root.removeChild(shape);
					Browser.document.body.dataset.bitmapCache = "pass";
				default:
			}
		});
	}

	private static function checkStageMask(window:Window, root:DisplayObjectContainer):Void
	{
		final target = new Shape();
		target.x = 4;
		target.y = 82;
		target.graphics.beginFill(0x33AA55);
		target.graphics.drawRect(0, 0, 16, 12);
		target.graphics.endFill();
		target.cacheAsBitmap = true;
		root.addChild(target);

		final mask = new Shape();
		mask.x = 8;
		mask.y = 83;
		mask.graphics.beginFill(0xDD3311);
		mask.graphics.moveTo(0, 0);
		mask.graphics.lineTo(10, 0);
		mask.graphics.lineTo(0, 10);
		mask.graphics.lineTo(0, 0);
		mask.graphics.endFill();
		root.addChild(mask);
		target.mask = mask;

		final frame = @:privateAccess window.__webWindow.frame;
		final gl:Dynamic = frame.context;
		var step = 0;
		var originalCache:Array<Dynamic> = null;
		Signals.connectSignalTracked(cast window.onRender, _ -> {
			switch (step++)
			{
				case 0:
					originalCache = @:privateAccess frame.bitmapCaches.entries.get(target).content;
					checkCachePixel(gl, 9, 84, 0x33AA55);
					checkCachePixel(gl, 16, 91, 0x111111);
					checkCachePixel(gl, 5, 85, 0x111111);
					if (!mask.visible) throw "Mask ownership changed the public visibility property.";
				case 1:
					if (@:privateAccess frame.bitmapCaches.entries.get(target).content != originalCache)
						throw "An unchanged mask caused the display cache to redraw.";
					mask.x = 12;
				case 2:
					checkCachePixel(gl, 9, 84, 0x111111);
					checkCachePixel(gl, 13, 84, 0x33AA55);
					target.scrollRect = new Rectangle(0, 0, 9, 12);
				case 3:
					checkCachePixel(gl, 12, 84, 0x33AA55);
					checkCachePixel(gl, 15, 84, 0x111111);
					target.mask = null;
				case 4:
					checkCachePixel(gl, 14, 84, 0xDD3311);
					checkCachePixel(gl, 9, 84, 0x33AA55);
					checkCachePixel(gl, 19, 92, 0x111111);
					root.removeChild(mask);
					root.removeChild(target);
					Browser.document.body.dataset.stageMask = "pass";
				default:
			}
		});
	}

	private static function checkCachePixel(gl:Dynamic, x:Int, y:Int, color:Int = 0x2244AA):Void
	{
		final pixels = new Uint8Array(4);
		gl.readPixels(x, gl.drawingBufferHeight - y - 1, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, pixels);
		final actual = (pixels[0] << 16) | (pixels[1] << 8) | pixels[2];
		if (actual != color || pixels[3] != 0xFF)
			throw 'Pixel ($x,$y) was ${StringTools.hex(actual, 6)} with alpha ${pixels[3]}, expected ${StringTools.hex(color, 6)} with full alpha.';
	}

	private static function checkNodeFilters(window:Window, root:DisplayObjectContainer):Void
	{
		final group = new Sprite();
		group.x = 130;
		group.y = 64;
		group.cacheAsBitmap = true;
		final shape = new Shape();
		shape.graphics.beginFill(0x00CC00);
		shape.graphics.drawRect(0, 0, 10, 10);
		shape.graphics.endFill();
		group.addChild(shape);
		final glow = new GlowFilter(0xFF0000, 1, 6, 6, 2);
		final matrix = new ColorMatrixFilter([
			0, 0, 0, 0, 0,
			0, 1, 0, 0, 0,
			1, 0, 1, 0, 0,
			0, 0, 0, 1, 0
		]);
		shape.filters = [glow, matrix];
		root.addChild(group);
		final gl:Dynamic = (@:privateAccess window.__webWindow.frame).context;
		final pixels = new Uint8Array(4);
		var step = 0;
		Signals.connectSignalTracked(cast window.onRender, _ -> {
			if (step > 4) return;
			gl.readPixels(128, gl.drawingBufferHeight - 69 - 1, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, pixels);
			switch (step++)
			{
				case 0:
					if (!shape.cacheAsBitmap || pixels[2] < pixels[0] + 12)
						throw 'The filtered child did not paint its blue glow outside the cached parent bounds: $pixels';
					checkCachePixel(gl, 134, 68, 0x00CC00);
					final capture = new BitmapData(20, 20, true, 0);
					capture.draw(group, new Matrix(1, 0, 0, 1, 5, 5));
					final halo = capture.getPixel32(3, 10);
					if (halo >>> 24 == 0 || (halo & 0xFF) <= (halo >>> 16 & 0xFF) || capture.getPixel32(10, 10) != 0xFF00CC00)
						throw "BitmapData.draw did not capture the nested display filters.";
					shape.filters = [matrix, glow];
				case 1:
					if (pixels[0] < pixels[2] + 12) throw 'Filter order did not change the glow color: $pixels';
					(cast shape.filters[1] : GlowFilter).color = 0x0000FF;
				case 2:
					if (pixels[0] < pixels[2] + 12) throw 'Editing the stored glow changed the existing parent cache: $pixels';
					shape.filters = shape.filters;
				case 3:
					if (pixels[2] < pixels[0] + 12) throw 'Reassigning the glow did not refresh the cached parent: $pixels';
					shape.filters = [];
				case 4:
					if (shape.cacheAsBitmap || pixels[0] != 0x11 || pixels[1] != 0x11 || pixels[2] != 0x11)
						throw 'Removing filters did not restore the uncached child: $pixels';
					checkCachePixel(gl, 134, 68, 0x00CC00);
					root.removeChild(group);
					Browser.document.body.dataset.nodeFilters = "pass";
				default:
			}
		});
	}

	private static function checkGraphicsBlendOverride(window:Window, root:DisplayObjectContainer):Void
	{
		final shape = new Shape();
		shape.x = 104;
		shape.y = 40;
		shape.graphics.beginFill(0x224466);
		shape.graphics.drawRect(0, 0, 5, 5);
		shape.graphics.overrideBlendMode(BlendMode.ADD);
		shape.graphics.drawRect(8, 0, 5, 5);
		shape.graphics.overrideBlendMode(BlendMode.NORMAL);
		shape.graphics.drawRect(16, 0, 5, 5);
		shape.graphics.endFill();
		final copy = new Shape();
		copy.x = shape.x;
		copy.y = 52;
		copy.graphics.copyFrom(shape.graphics);
		root.addChild(shape);
		root.addChild(copy);
		final gl:Dynamic = (@:privateAccess window.__webWindow.frame).context;
		var step = 0;
		Signals.connectSignalTracked(cast window.onRender, _ -> {
			switch (step++)
			{
				case 0:
					for (y in [42, 54])
					{
						checkCachePixel(gl, 106, y, 0x224466);
						checkCachePixel(gl, 114, y, 0x335577);
						checkCachePixel(gl, 122, y, 0x224466);
					}
					shape.graphics.clear();
					shape.graphics.beginFill(0x224466);
					shape.graphics.drawRect(8, 0, 5, 5);
					shape.graphics.endFill();
				case 1:
					checkCachePixel(gl, 106, 42, 0x111111);
					checkCachePixel(gl, 114, 42, 0x224466);
					checkCachePixel(gl, 114, 54, 0x335577);
					root.removeChild(shape);
					root.removeChild(copy);
					Browser.document.body.dataset.graphicsBlend = "pass";
				default:
			}
		});
	}

	private static function checkShaderFilter(window:Window, root:DisplayObjectContainer):Void
	{
		final shape = new Shape();
		shape.x = 149;
		shape.y = 64;
		shape.graphics.beginFill(0x800000);
		shape.graphics.drawRect(0, 0, 8, 6);
		shape.graphics.beginFill(0x008000);
		shape.graphics.drawRect(0, 6, 8, 6);
		shape.graphics.endFill();
		final shader = new BitmapFilterShader();
		shader.glFragmentSource = "
			varying vec2 openfl_TextureCoordv;
			uniform sampler2D openfl_Texture;
			uniform vec2 openfl_TextureSize;
			uniform float gain;
			void main(void) {
				vec4 color = texture2D(openfl_Texture, openfl_TextureCoordv);
				gl_FragColor = vec4(color.bgr * gain * (openfl_TextureSize.y / 13.0), color.a);
			}";
		shader.data.gain.value = [0.5];
		shape.filters = [new ShaderFilter(shader)];
		root.addChild(shape);
		final overlay = new BitmapData(2, 2, true, 0x80240004);
		overlay.fillRect(new Rectangle(0, 0, 2, 1), 0x80003000);
		final gl:Dynamic = (@:privateAccess window.__webWindow.frame).context;
		var step = 0;
		Signals.connectSignalTracked(cast window.onRender, _ -> {
			switch (step++)
			{
				case 0:
					checkCachePixel(gl, 153, 66, 0x000040);
					checkCachePixel(gl, 153, 72, 0x004000);
					shader.data.gain.value = [1.0];
					shape.filters = [new ShaderFilter(shader)];
				case 1:
					checkCachePixel(gl, 153, 66, 0x000080);
					checkCachePixel(gl, 153, 72, 0x008000);
					final multiple = new BitmapFilterShader();
					multiple.glFragmentSource = StringTools.replace(shader.glFragmentSource, "uniform sampler2D openfl_Texture;",
						"uniform sampler2D overlay; uniform sampler2D openfl_Texture;");
					multiple.glFragmentSource = StringTools.replace(multiple.glFragmentSource, "vec4(color.bgr * gain",
						"vec4(texture2D(overlay, openfl_TextureCoordv).rgb + color.bgr * gain");
					multiple.data.gain.value = [1.0];
					multiple.data.overlay.input = overlay;
					multiple.data.overlay.filter = openfl.display3D.Context3DTextureFilter.NEAREST;
					shape.filters = [new ShaderFilter(multiple)];
				case 2:
					checkCachePixel(gl, 153, 66, 0x001880);
					checkCachePixel(gl, 153, 72, 0x128002);
					overlay.fillRect(new Rectangle(0, 0, 2, 1), 0x80006400);
				case 3:
					checkCachePixel(gl, 153, 66, 0x003280);
					checkCachePixel(gl, 153, 72, 0x128002);
					final constant = new BitmapFilterShader();
					constant.glFragmentSource = "void main() { gl_FragColor = vec4(0.125, 0.25, 0.5, 1.0); }";
					final extension = new ShaderFilter(constant);
					extension.leftExtension = 2;
					shape.filters = [extension];
				case 4:
					checkCachePixel(gl, 148, 66, 0x204080);
					final multiply:ShaderFilter = cast shape.filters[0];
					multiply.blendMode = MULTIPLY;
					shape.filters = [multiply];
				case 5:
					checkCachePixel(gl, 153, 66, 0x111111);
					root.removeChild(shape);
					Browser.document.body.dataset.shaderFilter = "pass";
				default:
			}
		});
	}

	private static function checkGraphicsShaderFill(window:Window, root:DisplayObjectContainer):Void
	{
		final shape = new Shape();
		shape.x = 14;
		shape.y = 60;
		shape.cacheAsBitmap = true;
		final bitmap = new BitmapData(2, 2, true, 0xFF303030);
		bitmap.setPixel32(0, 0, 0xFF800000);
		bitmap.setPixel32(1, 0, 0xFF008000);
		final shader = new SwizzleGraphicsShader();
		final overlay = new BitmapData(1, 1, true, 0xFF001100);
		shader.bitmap.input = bitmap;
		shader.overlay.input = overlay;
		shader.paintOffset.value = [1.0];
		shape.graphics.beginShaderFill(shader, new Matrix(2, 0, 0, 2, 2, 0));
		shape.graphics.drawRect(2, 0, 4, 4);
		shape.graphics.endFill();
		shape.graphics.beginFill(0xAA8844);
		shape.graphics.drawRect(8, 0, 4, 4);
		shape.graphics.endFill();
		root.addChild(shape);
		final gl:Dynamic = (@:privateAccess window.__webWindow.frame).context;
		var step = 0;
		Signals.connectSignalTracked(cast window.onRender, _ -> {
			switch (step++)
			{
				case 0:
					checkCachePixel(gl, 16, 60, 0x111111);
					checkCachePixel(gl, 17, 60, 0x001180);
					checkCachePixel(gl, 19, 60, 0x009100);
					checkCachePixel(gl, 17, 62, 0x304130);
					checkCachePixel(gl, 22, 60, 0xAA8844);
					checkCachePixel(gl, 21, 60, 0x111111);
					bitmap.setPixel32(0, 0, 0xFF880044);
				case 1:
					checkCachePixel(gl, 17, 60, 0x441188);
					overlay.setPixel32(0, 0, 0xFF000022);
				case 2:
					checkCachePixel(gl, 17, 60, 0x4400AA);
					root.removeChild(shape);
					checkGraphicsShaderQuads(window, root);
				default:
			}
		});
	}

	private static function checkGraphicsShaderQuads(window:Window, root:DisplayObjectContainer):Void
	{
		final atlas = new BitmapData(16, 4, false, 0xFF228833);
		atlas.fillRect(new Rectangle(4, 0, 4, 4), 0xFF2244CC);
		atlas.fillRect(new Rectangle(8, 0, 4, 4), 0xFFCC4422);
		final rects = Vector.ofArray([4.0, 0, 4, 4, 8, 0, 4, 4]);
		final source = new Shape();
		final shader = new QuadGraphicsShader();
		shader.bitmap.input = atlas;
		shader.paintOffset.value = [0.0, 0, 0, 0, 20, 20, 20, 20, 3, 3, 3, 3];
		source.graphics.beginShaderFill(shader);
		source.graphics.drawQuads(rects, Vector.ofArray([1, -1, 0]), Vector.ofArray([0.0, 0, 0, 0, 8, 0]));
		source.graphics.endFill();
		final copy = new Shape();
		copy.x = 14;
		copy.y = 60;
		copy.graphics.copyFrom(source.graphics);
		source.graphics.clear();
		root.addChild(copy);

		final bitmapFill = new Shape();
		bitmapFill.x = 14;
		bitmapFill.y = 65;
		bitmapFill.graphics.beginBitmapFill(atlas, new Matrix(1, 0, 0, 1, 20, 0));
		bitmapFill.graphics.drawQuads(rects, Vector.ofArray([0]));
		bitmapFill.graphics.endFill();
		root.addChild(bitmapFill);

		final gl:Dynamic = (@:privateAccess window.__webWindow.frame).context;
		var frame = 0;
		Signals.connectSignalTracked(cast window.onRender, _ -> {
			if (frame++ != 1) return;
			checkCachePixel(gl, 15, 61, 0xCC4422);
			checkCachePixel(gl, 23, 61, 0x111111);
			checkCachePixel(gl, 26, 61, 0x2244CC);
			checkCachePixel(gl, 19, 66, 0x2244CC);
			root.removeChild(copy);
			root.removeChild(bitmapFill);
			Browser.document.body.dataset.graphicsShaderFill = "pass";
		});
	}

	private static function checkDisplacementMapFilter(window:Window, root:DisplayObjectContainer):Void
	{
		final shape = new Shape();
		shape.x = 147;
		shape.y = 82;
		final colors = [0x880000, 0x008800, 0x000088, 0x888800];
		for (x in 0...colors.length)
		{
			shape.graphics.beginFill(colors[x]);
			shape.graphics.drawRect(x, 0, 1, 4);
		}
		shape.graphics.endFill();
		final map = new BitmapData(2, 4, false, 0x008000);
		final filter = new DisplacementMapFilter(map, new Point(1, 0), BitmapDataChannel.RED, BitmapDataChannel.GREEN,
			4, 0, DisplacementMapFilterMode.CLAMP, 0x884488, 1);
		shape.filters = [filter];
		root.addChild(shape);
		final gl:Dynamic = (@:privateAccess window.__webWindow.frame).context;
		final nextModes = [DisplacementMapFilterMode.COLOR, DisplacementMapFilterMode.IGNORE, DisplacementMapFilterMode.WRAP];
		// The map shifts every column by exactly the image width, outside the image in every mode.
		// Guarded OpenFL 9.5.2 clamps every mode: colors[0] for each mode, then the background 0x111111 once the map
		// shifts right. That stays the stock record; Flash's edge modes are asserted instead (flight-gaps.md, Flash
		// displacement edge modes): CLAMP repeats the edge column, COLOR substitutes color and alpha, and IGNORE
		// and a whole-width WRAP both show the undisplaced columns.
		final stock = [colors[0], colors[0], colors[0], colors[0], 0x111111];
		final flash:Array<Array<Int>> = [[for (_ in colors) colors[0]], [for (_ in colors) 0x884488], colors, colors, colors];
		var step = 0;
		Signals.connectSignalTracked(cast window.onRender, _ -> {
			if (step > nextModes.length + 1) return;
			for (x in 147...151) checkCachePixel(gl, x, 83, flash[step][x - 147]);
			if (step < nextModes.length)
			{
				filter.mode = nextModes[step];
				shape.filters = [filter];
			}
			else if (step == nextModes.length) map.fillRect(map.rect, 0xFFFF8000);
			else
			{
				root.removeChild(shape);
				Browser.document.body.dataset.displacementMap = "pass";
			}
			step++;
		});
	}

	static function checkInteractionMetadata(root:Sprite, canvas:CanvasElement):Void
	{
		final initialMenu = new js.html.MouseEvent("contextmenu", {cancelable: true});
		if (!canvas.dispatchEvent(initialMenu) || initialMenu.defaultPrevented)
			throw "The Stage must allow the default context menu initially.";
		root.stage.showDefaultContextMenu = false;
		final hiddenMenu = new js.html.MouseEvent("contextmenu", {cancelable: true});
		if (canvas.dispatchEvent(hiddenMenu) || !hiddenMenu.defaultPrevented)
			throw "Disabling the default context menu must cancel the original DOM event.";
		root.stage.showDefaultContextMenu = true;

		final sprite = new Sprite();
		final area = new Rectangle(1.5, 2.5, 30.5, 40.5);
		sprite.needsSoftKeyboard = true;
		sprite.softKeyboardInputAreaOfInterest = area;
		root.addChild(sprite);
		root.stage.focus = sprite;
		if (!sprite.needsSoftKeyboard || sprite.softKeyboardInputAreaOfInterest != area || sprite.requestSoftKeyboard())
			throw "The attached Sprite must preserve the OpenFL soft keyboard metadata.";
		if (Reflect.hasField(sprite, "contextMenu")) throw "OpenFL 9.5.2 has no public InteractiveObject.contextMenu field.";
		root.stage.focus = null;
		root.removeChild(sprite);
	}

	static function checkButton(root:Sprite, canvas:CanvasElement):Void
	{
		function artwork():Shape
		{
			final shape = new Shape();
			shape.x = 14;
			shape.scaleX = 2;
			shape.graphics.beginFill(0xBF0040);
			shape.graphics.drawRect(0, 0, 10, 10);
			shape.graphics.endFill();
			return shape;
		}

		final visual = artwork();
		final button = new SimpleButton(visual, null, visual, visual);
		button.x = 40;
		button.y = 50;
		button.rotation = 90;
		root.addChild(button);
		final point = button.localToGlobal(new Point(23, 5));
		if (!button.hitTestPoint(point.x, point.y, true) || button.hitTestPoint(41, 51, true))
			throw "The current visual hit state must be tested in its effective coordinate space.";

		final detached = artwork();
		button.hitTestState = detached;
		if (!button.hitTestPoint(point.x, point.y, true)) throw "The transformed detached hit state was missed.";
		final otherParent = new Sprite();
		otherParent.x = 200;
		otherParent.scaleY = 2;
		otherParent.addChild(detached);
		root.addChild(otherParent);
		if (!button.hitTestPoint(point.x, point.y, true)) throw "The transformed hit state was missed after reparenting.";
		button.hitTestState = null;
		if (button.hitTestPoint(point.x, point.y, true)) throw "OpenFL hitTestPoint requires an explicit hit state.";

		final bounds = canvas.getBoundingClientRect();
		final menuUp = artwork();
		final menuDown = artwork();
		final entry = new SimpleButton(menuUp, null, menuDown, menuUp);
		entry.x = 82;
		entry.y = 65;
		root.addChild(entry);
		var entryClicks = 0;
		var outsideReleases = 0;
		entry.addEventListener(MouseEvent.CLICK, _ -> entryClicks++);
		button.addEventListener(MouseEvent.RELEASE_OUTSIDE, _ -> outsideReleases++);
		function dispatch(type:String, x:Float, y:Float):Void
		{
			canvas.dispatchEvent(new PointerEvent(type,
				{clientX: Math.round(bounds.left + x), clientY: Math.round(bounds.top + y), pointerType: "mouse", button: 0}));
		}
		button.trackAsMenu = true;
		dispatch("pointerdown", point.x, point.y);
		dispatch("pointermove", 105, 70);
		canvas.dispatchEvent(new WheelEvent("wheel"));
		if (@:privateAccess entry.__currentState != menuDown) throw "Dragging into a menu entry must show its down state.";
		dispatch("pointerup", 105, 70);
		if (entryClicks != 1 || outsideReleases != 1) throw "A menu release must reach the hovered entry and the original target.";
		button.trackAsMenu = false;
		dispatch("pointerdown", point.x, point.y);
		dispatch("pointerup", 105, 70);
		if (entryClicks != 1 || outsideReleases != 2) throw "A normal release must not click a different button.";
		root.removeChild(entry);
		root.removeChild(otherParent);

		var frame = 0;
		Signals.connectSignalTracked(cast root.stage.window.onRender, _ -> {
			switch (frame++)
			{
				case 0:
					dispatch("pointermove", point.x, point.y);
					canvas.dispatchEvent(new WheelEvent("wheel"));
					if (canvas.style.cursor != "pointer") throw "The button cursor did not reach the browser.";
					Reflect.setField(button, "useHandCursor", false);
				case 1:
					if (canvas.style.cursor != "default") throw "Changing useHandCursor must refresh a stationary pointer.";
					button.useHandCursor = true;
				case 2:
					if (canvas.style.cursor != "pointer") throw "Restoring useHandCursor must restore the button cursor.";
					Reflect.setField(button, "enabled", false);
				case 3:
					if (canvas.style.cursor != "default") throw "Disabling a hovered button must refresh the pointer.";
					button.enabled = true;
					Mouse.hide();
					if (canvas.style.cursor != "none") throw "The hovered button must honor Mouse.hide().";
					Mouse.show();
					if (canvas.style.cursor != "pointer") throw "Showing the pointer must restore the button cursor.";
					root.removeChild(button);
					Browser.document.body.dataset.buttonCursor = "pass";
				default:
			}
		});
	}

	static function checkScaledPointer(root:Sprite, canvas:CanvasElement):Void
	{
		final stage = root.stage;
		stage.align = StageAlign.BOTTOM_RIGHT;
		stage.scaleMode = StageScaleMode.SHOW_ALL;
		stage.window.resize(400, 200);
		final tile = new Sprite();
		tile.x = 10;
		tile.graphics.beginFill(0);
		tile.graphics.drawRect(0, 0, 20, 20);
		root.addChild(tile);

		final captured = new Array<String>();
		tile.addEventListener(MouseEvent.MOUSE_MOVE, event -> {
			if (event.stageX != 15 || event.stageY != 12 || event.localX != 5 || event.localY != 12 || !event.shiftKey || event.altKey)
				throw "The coalesced movement must preserve its transformed coordinates and modifiers.";
			captured.push(event.type);
		});
		tile.addEventListener(MouseEvent.MOUSE_DOWN, event -> {
			if (event.shiftKey || !event.altKey) throw "The button event must retain its own modifiers.";
			captured.push(event.type);
		});
		tile.addEventListener(MouseEvent.MOUSE_OUT, event -> {
			if (event.relatedObject != null) throw "OpenFL over/out events leave relatedObject null.";
			captured.push(event.type);
		});
		final bounds = canvas.getBoundingClientRect();
		final clientX = Std.int(bounds.left + 110);
		final clientY = Std.int(bounds.top + 24);
		canvas.dispatchEvent(new PointerEvent("pointermove", {clientX: clientX, clientY: clientY, pointerType: "mouse", shiftKey: true}));
		canvas.dispatchEvent(new PointerEvent("pointerdown", {clientX: clientX, clientY: clientY, pointerType: "mouse", altKey: true}));
		canvas.dispatchEvent(new PointerEvent("pointerup", {clientX: clientX, clientY: clientY, pointerType: "mouse"}));
		tile.visible = false;
		canvas.dispatchEvent(new WheelEvent("wheel"));
		if (captured.join(",") != "mouseMove,mouseDown,mouseOut") throw 'Unexpected stationary-pointer transition $captured';

		root.removeChild(tile);
		stage.window.resize(160, 100);
		stage.scaleMode = StageScaleMode.NO_SCALE;
		stage.align = StageAlign.TOP_LEFT;
	}

	static function checkUncaughtErrors(root:Sprite):Void
	{
		final errors = root.loaderInfo.uncaughtErrorEvents;
		final dispatcher = new EventDispatcher();
		final failure = new Error("listener failed");
		var recovered = 0;
		var continued = 0;
		function nested(_:UncaughtErrorEvent):Void throw "Uncaught-error listener failed";
		function handle(event:UncaughtErrorEvent):Void
		{
			if (event.error != failure || event.target != errors || !event.cancelable) throw "Wrong uncaught error event";
			recovered++;
			event.preventDefault();
		}

		errors.addEventListener(UncaughtErrorEvent.UNCAUGHT_ERROR, nested);
		errors.addEventListener(UncaughtErrorEvent.UNCAUGHT_ERROR, handle);
		errors.addEventListener("uncaughtErrorProbe", _ -> {});
		dispatcher.addEventListener("probe", _ -> throw failure);
		dispatcher.addEventListener("probe", _ -> continued++);
		dispatcher.dispatchEvent(new Event("probe"));
		if (recovered != 1 || continued != 1) throw "Handled errors must continue dispatch without recursively reporting the error listener.";

		errors.removeEventListener(UncaughtErrorEvent.UNCAUGHT_ERROR, nested);
		errors.removeEventListener(UncaughtErrorEvent.UNCAUGHT_ERROR, handle);
		try dispatcher.dispatchEvent(new Event("probe")) catch (error:Dynamic)
		{
			if (error == failure && continued == 1) return;
			throw error;
		}
		throw "The listener failure must propagate when uncaught-error handling is disabled.";
	}

	static function checkMouseRouting(root:Sprite, canvas:CanvasElement):Void
	{
		final captured = new Array<String>();
		final branches = [new Sprite(), new Sprite()];
		final leaves = [new Sprite(), new Sprite()];
		for (i in 0...2)
		{
			final branch = branches[i];
			final leaf = leaves[i];
			branch.x = i * 60;
			leaf.graphics.beginFill(0);
			leaf.graphics.drawRect(0, 0, 30, 30);
			branch.addChild(leaf);
			root.addChild(branch);
			for (type in [MouseEvent.ROLL_OVER, MouseEvent.ROLL_OUT])
			{
				branch.addEventListener(type, event -> {
					if (event.bubbles || event.target != branch) throw "Roll events must target the changed ancestor directly.";
					captured.push(type + " parent" + i);
				});
			}
			for (type in [MouseEvent.MOUSE_MOVE, MouseEvent.MOUSE_OVER, MouseEvent.MOUSE_OUT, MouseEvent.ROLL_OVER, MouseEvent.ROLL_OUT,
				MouseEvent.CLICK, MouseEvent.MIDDLE_CLICK, MouseEvent.RIGHT_CLICK, MouseEvent.RELEASE_OUTSIDE, MouseEvent.DOUBLE_CLICK])
				leaf.addEventListener(type, _ -> captured.push(type + " leaf" + i));
		}

		final bounds = canvas.getBoundingClientRect();
		function pointer(type:String, x:Int, button:Int = 0):Void
		{
			canvas.dispatchEvent(new PointerEvent(type,
				{clientX: Std.int(bounds.left + x), clientY: Std.int(bounds.top + 10), pointerType: "mouse", button: button}));
		}
		function wheel(delta:Int):WheelEvent
		{
			final event = new WheelEvent("wheel", {cancelable: true, deltaY: delta, deltaMode: 1});
			final dispatched = canvas.dispatchEvent(event);
			if (dispatched == event.defaultPrevented) throw "Browser did not return the wheel cancellation state.";
			return event;
		}

		leaves[1].addEventListener(MouseEvent.MOUSE_WHEEL, event -> {
			if (!event.cancelable || event.target != leaves[1] || event.localX != 10 || event.localY != 10)
				throw "Wheel dispatch used the wrong target or coordinates.";
			if (event.delta == -3) event.preventDefault();
			else if (event.delta != 2) throw "Wheel dispatch used the wrong delta.";
		});

		pointer("pointermove", 10);
		wheel(1);
		captured.resize(0);
		pointer("pointermove", 70);
		if (!wheel(3).defaultPrevented || wheel(-2).defaultPrevented)
			throw "Stage wheel cancellation did not preserve the originating DOM event default.";
		final expected = "mouseMove leaf1,mouseOut leaf0,rollOut parent0,rollOut leaf0,rollOver parent1,rollOver leaf1,mouseOver leaf1";
		if (captured.join(",") != expected) throw 'Unexpected mouse transition order $captured';

		captured.resize(0);
		pointer("pointerdown", 10);
		pointer("pointerdown", 70, 1);
		pointer("pointerdown", 70, 2);
		pointer("pointerup", 70, 1);
		pointer("pointerup", 70, 2);
		pointer("pointerup", 70);
		final clicks = captured.filter(type -> !StringTools.startsWith(type, "roll") && !StringTools.startsWith(type, "mouse"));
		if (clicks.join(",") != "middleClick leaf1,rightClick leaf1,releaseOutside leaf0") throw 'Unexpected button release order $clicks';

		captured.resize(0);
		leaves[0].doubleClickEnabled = true;
		leaves[1].doubleClickEnabled = true;
		pointer("pointerdown", 10);
		pointer("pointerup", 10);
		pointer("pointerdown", 70);
		pointer("pointerup", 70);
		leaves[1].doubleClickEnabled = false;
		pointer("pointerdown", 70);
		pointer("pointerup", 70);
		pointer("pointerdown", 70);
		pointer("pointerup", 70);
		if (captured.contains("doubleClick leaf1")) throw "Double click crossed targets or reached a disabled target.";
		for (branch in branches) root.removeChild(branch);
	}
}

private class SwizzleGraphicsShader extends GraphicsShader
{
	@:glVertexSource("#pragma header
		attribute float paintOffset;
		varying vec2 paintCoord;
		void main() {
			#pragma body
			paintCoord = openfl_TextureCoord;
			gl_Position = openfl_Matrix * (openfl_Position + vec4(paintOffset, 0.0, 0.0, 0.0));
		}")
	@:glFragmentSource("#pragma header
		varying vec2 paintCoord;
		uniform sampler2D overlay;
		void main() {
			vec4 sampled = texture2D(bitmap, paintCoord).bgra;
			gl_FragColor = vec4(sampled.rgb + texture2D(overlay, paintCoord).rgb, sampled.a);
		}")
	public function new() super();
}

private class QuadGraphicsShader extends GraphicsShader
{
	@:glVertexSource("#pragma header
		attribute float paintOffset;
		void main() {
			#pragma body
			gl_Position = openfl_Matrix * (openfl_Position + vec4(paintOffset, 0.0, 0.0, 0.0));
		}")
	@:glFragmentSource("#pragma header
		void main() {
			gl_FragColor = texture2D(bitmap, openfl_TextureCoordv);
		}")
	public function new() super();
}

private class MultiInputTileShader extends DisplayObjectShader
{
	@:glVertexSource("#pragma header
		attribute float paintOffset;
		uniform bool useOffset;
		void main() {
			#pragma body
			gl_Position = openfl_Matrix * (openfl_Position + vec4(useOffset ? paintOffset : 0.0, 0.0, 0.0, 0.0));
		}")
	@:glFragmentSource("#pragma header
		uniform sampler2D overlay;
		void main() {
			vec4 sampled = texture2D(openfl_Texture, openfl_TextureCoordv).bgra;
			gl_FragColor = vec4(sampled.rgb + texture2D(overlay, openfl_TextureCoordv).rgb, sampled.a) * openfl_Alphav;
		}")
	public function new()
	{
		super();
	}
}

private class SwizzleTileShader extends DisplayObjectShader
{
	@:glFragmentSource("#pragma header
		void main() { gl_FragColor = texture2D(openfl_Texture, openfl_TextureCoordv).bgra * openfl_Alphav; }")
	public function new()
	{
		super();
	}
}
