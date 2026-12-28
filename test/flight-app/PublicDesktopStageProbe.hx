import openfl.Lib;
import openfl.desktop.NativeApplication;
import openfl.display.Application;
import openfl.display.Bitmap;
import openfl.display.BitmapData;
import openfl.display.BitmapDataChannel;
import openfl.display.GraphicsShader;
import openfl.display.Shape;
import openfl.display.Sprite;
import openfl.display.StageQuality;
import openfl.display.Tile;
import openfl.display.Tilemap;
import openfl.display.Tileset;
import openfl.events.ErrorEvent;
import openfl.events.Event;
import openfl.events.MouseEvent;
import openfl.filters.BevelFilter;
import openfl.filters.BitmapFilterShader;
import openfl.filters.BlurFilter;
import openfl.filters.ColorMatrixFilter;
import openfl.filters.ConvolutionFilter;
import openfl.filters.DisplacementMapFilter;
import openfl.filters.DisplacementMapFilterMode;
import openfl.filters.DropShadowFilter;
import openfl.filters.GlowFilter;
import openfl.filters.ShaderFilter;
import openfl.geom.ColorTransform;
import openfl.geom.Matrix;
import openfl.geom.Point;
import openfl.geom.Rectangle;
import openfl.text.Font;
import openfl.text.TextField;
import openfl.text.TextFormat;

class PublicDesktopStageProbe
{
	static function main():Void
	{
		final app = new Application();
		final backend = Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND");
		final window = app.createWindow(cast {title: "OpenFL Flight frame smoke", width: 160, height: 100,
			resizable: true, storageRoot: Sys.args()[1], flightBackend: backend, context: {background: 0x111111}});
		final stage = window.stage;
		final root = Lib.current;
		if (Lib.application != app || root.stage != stage || root.parent != stage || stage.nativeWindow.stage != stage)
			throw "The public desktop application did not attach its document and native window to Stage.";
		final nativeApplication = NativeApplication.nativeApplication;
		app.meta.set("packageName", "test.openfl.desktop-stage");
		if (nativeApplication.applicationID != "test.openfl.desktop-stage") throw "NativeApplication did not read the live package name.";
		var exiting = false;
		nativeApplication.addEventListener(Event.EXITING, _ -> exiting = true);
		stage.frameRate = 45;
		if (window.frameRate != 45) throw "Stage frameRate did not reach the desktop window.";
		stage.quality = StageQuality.LOW;

		final sample = new BitmapData(2, 1, false, 0xFFFF0000);
		sample.setPixel(1, 0, 0x0000FF);
		final sampledBitmap = new Bitmap(sample);
		Reflect.setField(sampledBitmap, "smoothing", true);
		sampledBitmap.x = 4;
		sampledBitmap.y = 44;
		sampledBitmap.scaleX = sampledBitmap.scaleY = 6;
		root.addChild(sampledBitmap);
		final sampledTiles = new Tilemap(12, 6, new Tileset(sample, [new Rectangle(0, 0, 2, 1)]));
		sampledTiles.x = 22;
		sampledTiles.y = 44;
		sampledTiles.addTile(new Tile(0, 0, 0, 6, 6));
		root.addChild(sampledTiles);
		final sampledFill = new StageSamplingFixture(root);
		StageScale9Fixture.add(root, 126, 42);
		StageScale9BitmapFixture.add(root, 173, 44);
		StageScale9GradientFixture.add(root, 168, 34);
		StageScale9GradientFixture.addSpread(root, 167, 64);
		StageScale9GradientFixture.addRadial(root, 166, 5);
		BitmapMaskFixture.add(root, 4, 54, false);
		BitmapMaskFixture.add(root, 4, 66, true);
		final displacementMap = addDisplacementFilters(root);
		final shaderMap = addShaderFilter(root);
		final bitmapShader = new StageBitmapShaderFixture(root, 92, 86);

		final sprite = new Sprite();
		sprite.x = 76;
		sprite.y = 20;
		sprite.graphics.beginFill(0x29A86F);
		sprite.graphics.drawRect(0, 0, 30, 24);
		sprite.graphics.endFill();
		root.addChild(sprite);

		final bitmap = new Bitmap(new BitmapData(20, 20, true, 0xFF994010));
		bitmap.x = 115;
		bitmap.y = 20;
		root.addChild(bitmap);

		final atlas = new BitmapData(12, 12, true, 0xFF2255CC);
		final tiles = new Tilemap(20, 20, new Tileset(atlas, [new Rectangle(0, 0, 12, 12)]), false);
		tiles.x = 145;
		tiles.y = 20;
		tiles.addTile(new Tile(0));
		root.addChild(tiles);

		final font = Font.fromFile(Sys.args()[0]);
		if (font == null) throw "The public desktop Stage could not load the fixture font.";
		final caption = new TextField();
		caption.x = 10;
		caption.y = 78;
		caption.width = 64;
		caption.height = 20;
		caption.defaultTextFormat = new TextFormat(font.fontName, 13, 0xFFFFFF);
		caption.text = "Flight";
		caption.scaleX = 1.05;
		root.addChild(caption);
		if (caption.text != "Flight" || caption.numLines != 1 || caption.textWidth <= 0)
			throw "The desktop Stage did not lay out the public TextField.";

		final mixed = new Shape();
		mixed.x = 88;
		mixed.y = 65;
		mixed.graphics.beginFill(0x40CC66);
		mixed.graphics.drawRect(0, 0, 8, 14);
		mixed.graphics.endFill();
		final pattern = new BitmapData(8, 8, false, 0xFFFFAA33);
		mixed.graphics.beginBitmapFill(pattern, new Matrix(1, 0, 0, 1, 12, 0), false);
		mixed.graphics.drawRect(12, 0, 12, 14);
		mixed.graphics.endFill();
		final gradient = new Matrix();
		gradient.createGradientBox(28, 14, 0, 28, 0);
		mixed.graphics.beginGradientFill(LINEAR, [0xFF0000, 0x0000FF], [1.0, 1.0], [0, 255], gradient);
		mixed.graphics.drawRect(28, 0, 28, 14);
		mixed.graphics.endFill();
		root.addChild(mixed);

		final cache = new Sprite();
		cache.x = 158;
		cache.y = 80;
		cache.cacheAsBitmap = true;
		root.addChild(cache);
		final matrix = new ColorMatrixFilter([
			0, 0, 0, 0, 0,
			0, 0, 0, 0, 0,
			2, 0, 0, 0, 0,
			2, 0, 0, 0, 0
		]);
		final blur = new BlurFilter(2, 2);
		final filtered = redSquare(0);
		filtered.filters = [blur, matrix];
		cache.addChild(filtered);
		final reversed = redSquare(22);
		reversed.filters = [matrix, blur];
		cache.addChild(reversed);
		if (!filtered.cacheAsBitmap || filtered.getBounds(filtered).width != 10)
			throw "Filters did not preserve the public bounds and implicit cache contract.";

		final wideBlur = redSquare(146);
		wideBlur.y = 92;
		wideBlur.filters = [new BlurFilter(4, 0), matrix];
		root.addChild(wideBlur);
		StageScale9TriangleFixture.add(root, 168, 76);

		final masked = new Shape();
		masked.x = 10;
		masked.y = 103;
		masked.graphics.beginFill(0x33AA55);
		masked.graphics.drawRect(0, 0, 24, 13);
		masked.graphics.endFill();
		masked.scrollRect = new Rectangle(0, 0, 19, 13);
		root.addChild(masked);
		final mask = new Shape();
		mask.x = 15;
		mask.y = 104;
		mask.graphics.beginFill(0xDD3311);
		mask.graphics.moveTo(0, 0);
		mask.graphics.lineTo(18, 0);
		mask.graphics.lineTo(0, 18);
		mask.graphics.lineTo(0, 0);
		mask.graphics.endFill();
		root.addChild(mask);
		masked.mask = mask;

		final backdrop = new Shape();
		backdrop.graphics.beginFill(0x666666);
		backdrop.graphics.drawRect(36, 101, 24, 10);
		backdrop.graphics.endFill();
		root.addChild(backdrop);
		final blendParent = new Sprite();
		StageBlendFixture.add(root, 0, 0, MULTIPLY, 1, 0.12);
		StageBlendFixture.add(root, 50, 0, ADD, 1, 0.12);
		StageBlendFixture.add(root, 100, 0, MULTIPLY, 0.5, 0.12);
		StageBlendFixture.add(root, 150, 0, ADD, 0.5, 0.12);
		StageBlendFixture.add(root, 0, 116, OVERLAY, 1, 0.12);
		StageBlendFixture.add(root, 50, 116, HARDLIGHT, 1, 0.12);
		StageBlendFixture.add(root, 100, 116, DIFFERENCE, 1, 0.12);
		StageBlendFixture.add(root, 150, 116, LAYER, 1, 0.12, ERASE);
		final commandBlend = StageBlendFixture.addCommands(root, 50, 27);
		blendParent.blendMode = MULTIPLY;
		final blendBranch = new Sprite();
		blendParent.addChild(blendBranch);
		root.addChild(blendParent);
		final inheritedBlend = new Bitmap(new BitmapData(10, 10, false, 0xFFAA6655));
		inheritedBlend.x = 37;
		inheritedBlend.y = 101;
		inheritedBlend.blendMode = null;
		blendBranch.addChild(inheritedBlend);
		final explicitBlend = new Bitmap(new BitmapData(10, 10, false, 0xFF441111));
		explicitBlend.x = 49;
		explicitBlend.y = 101;
		explicitBlend.blendMode = ADD;
		blendBranch.addChild(explicitBlend);
		final colorParent = new Sprite();
		colorParent.x = 62;
		colorParent.y = 101;
		colorParent.transform.colorTransform = new ColorTransform(0.5, 1, 1, 1, 8);
		final colored = new Bitmap(new BitmapData(10, 10, false, 0xFFA05028));
		colored.transform.colorTransform = new ColorTransform(1, 0.5, 0.5, 1, 32);
		colorParent.addChild(colored);
		final solid = new Shape();
		solid.graphics.beginFill(0xA05028);
		solid.graphics.drawRect(-60, 0, 6, 10);
		solid.graphics.endFill();
		solid.transform.colorTransform = new ColorTransform(1, 0.5, 0.5, 1, 32);
		colorParent.addChild(solid);
		final mixedTint = new Shape();
		mixedTint.graphics.beginFill(0xA05028);
		mixedTint.graphics.drawRect(22, 0, 5, 8);
		mixedTint.graphics.endFill();
		final mixedPaint = new Matrix();
		mixedPaint.createGradientBox(5, 6, 0, 22, 11);
		mixedTint.graphics.beginGradientFill(LINEAR, [0xFFFFFF, 0xAAAAAA], [1, 1], [0, 255], mixedPaint);
		mixedTint.graphics.drawRect(22, 11, 5, 6);
		mixedTint.graphics.endFill();
		mixedTint.transform.colorTransform = solid.transform.colorTransform;
		colorParent.addChild(mixedTint);
		root.addChild(colorParent);
		final concatenated = colored.transform.concatenatedColorTransform;
		if (concatenated.redMultiplier != 1 || concatenated.redOffset != 0)
			throw "The public concatenated color transform did not start at identity.";
		concatenated.redOffset = 250;

		var convolution:ConvolutionFilter = null;
		// The capture driver checks the presented scene before sending the first click.
		var clickDeadline = Math.POSITIVE_INFINITY;
		var pendingPresent:Null<String> = null;
		stage.addEventListener(MouseEvent.MOUSE_MOVE, event -> {
			Sys.println('OPENFL_FLIGHT_STAGE_POINTER ${event.stageX} ${event.stageY}');
		});
		stage.addEventListener(MouseEvent.MOUSE_DOWN, event -> {
			clickDeadline = Sys.time() + 20;
			Sys.println('OPENFL_FLIGHT_STAGE_DOWN ${event.stageX} ${event.stageY}');
		});
		@:privateAccess window.__sharedWindow.render.subscribe(_ -> {
			if (pendingPresent == null) return;
			Sys.println('OPENFL_FLIGHT_STAGE_DRAWN $pendingPresent');
			pendingPresent = null;
		});
		stage.addEventListener(MouseEvent.CLICK, event -> {
			if (event.stageX == 163 && event.stageY == 85)
			{
				filtered.filters = [];
				convolution.divisor = 2;
				if (filtered.cacheAsBitmap) throw "Removing filters did not release the implicit cache.";
				mask.x = 21;
				blendParent.blendMode = NORMAL;
				commandBlend.cacheAsBitmap = true;
				colorParent.transform.colorTransform = new ColorTransform(0.5, 1, 1, 1);
				displacementMap.fillRect(new Rectangle(0, 0, 4, 4), 0x80FF8000);
				if (shaderMap != null) shaderMap.fillRect(new Rectangle(0, 0, 2, 1), 0x80006400);
				bitmapShader.parent.shader = null;
				if (colored.transform.concatenatedColorTransform != concatenated || concatenated.redOffset != 250)
					throw "Rendering replaced the public concatenated color transform.";
				stage.quality = StageQuality.HIGH;
				sampledFill.draw(true);
				stage.invalidate();
				pendingPresent = "163 85";
			}
			if (event.stageX == 28 && event.stageY == 114)
			{
				masked.mask = null;
				bitmapShader.setParentTint([1, 1, 0]);
				bitmapShader.explicit.shader = null;
				commandBlend.cacheAsBitmap = false;
				commandBlend.graphics.clear();
				commandBlend.graphics.beginFill(0x331177);
				commandBlend.graphics.drawRect(0, 0, 10, 6);
				commandBlend.graphics.endFill();
				pendingPresent = "28 114";
			}
		});

		final tinted = redSquare(74);
		tinted.y = 100;
		tinted.transform.colorTransform = new ColorTransform(0.5, 1, 1, 0.5);
		tinted.filters = [new ColorMatrixFilter()];
		root.addChild(tinted);

		final glowing = redSquare(95);
		glowing.y = 100;
		glowing.filters = [new GlowFilter(0x00FF00, 1, 4, 4, 3)];
		root.addChild(glowing);

		final shadowed = redSquare(115);
		shadowed.y = 100;
		shadowed.filters = [new DropShadowFilter(6, 0, 0x00FF00, 1, 0, 0)];
		root.addChild(shadowed);

		final beveled = redSquare(156);
		beveled.y = 102;
		beveled.filters = [new BevelFilter(3, 0, 0xFFFFFF, 1, 0, 1, 0, 0)];
		root.addChild(beveled);

		final convolved = new Shape();
		convolved.x = 184;
		convolved.y = 104;
		convolved.graphics.beginFill(0x0000FF);
		convolved.graphics.drawRect(0, 0, 10, 8);
		convolved.graphics.beginFill(0xFFFFFF);
		convolved.graphics.drawRect(4, 0, 1, 8);
		convolved.graphics.endFill();
		// Flash units for what OpenFL 9.5.2 read from ConvolutionFilter(1, 1, kernel, -3, 0.125): a 3x3 kernel,
		// divisor 1 and bias 32 per channel. The expected stage pixels are unchanged.
		convolved.filters = [new ColorMatrixFilter([0.0]), new ConvolutionFilter(3, 3,
			[0, 0, 0, 0, 0, 1, 0, 0, 0], 1, 32, false, false, 0xFF5500, 1)];
		convolution = cast convolved.filters[1];
		root.addChild(convolved);

		final masked = new BitmapData(2, 1, true, 0);
		final mask = new BitmapData(2, 1, true, 0xFF000000);
		masked.copyPixels(atlas, new Rectangle(0, 0, 2, 1), new Point(-1, 0), mask);
		if (masked.getPixel32(0, 0) != 0xFF2255CC || masked.getPixel32(1, 0) != 0)
			throw "Public BitmapData did not clip the masked copy.";
		masked.dispose();
		mask.dispose();

		final shader = new DesktopPaintShader();
		shader.bitmap.input = new BitmapData(2, 2, true, 0xFF204060);
		shader.overlay.input = new BitmapData(2, 2, true, 0xFF001000);
		final original = new Sprite();
		original.graphics.beginShaderFill(shader);
		original.graphics.drawRect(0, 0, 12, 10);
		original.graphics.endFill();
		final painted = new Sprite();
		painted.x = 110;
		painted.y = 52;
		painted.graphics.copyFrom(original.graphics);
		original.graphics.clear();
		root.addChild(painted);

		var contextReady = backend != "sdl";
		if (!contextReady)
		{
			final layer = stage.stage3Ds[0];
			layer.x = 40.75;
			layer.y = 52.25;
			layer.addEventListener(ErrorEvent.ERROR, event -> throw cast(event, ErrorEvent).text);
			layer.addEventListener(Event.CONTEXT3D_CREATE, _ -> {
				final context = layer.context3D;
				context.configureBackBuffer(24, 16, 4);
				context.clear(1, 0, 1, 1);
				final gl = window.__openDesktopGl();
				final limits:Array<Int> = gl.getParameter(gl.MAX_VIEWPORT_DIMS);
				if (context.maxBackBufferWidth != limits[0] || context.maxBackBufferHeight != limits[1])
					throw "Stage3D did not report both SDL viewport limits.";
				for (size in [[limits[0] + 1, 16], [24, limits[1] + 1]])
				{
					var rejected = false;
					try context.configureBackBuffer(size[0], size[1], 0, false) catch (error:openfl.errors.Error) rejected = error.message == "Bad Input Size";
					if (!rejected || context.backBufferWidth != 24 || context.backBufferHeight != 16 || gl.getError() != gl.NO_ERROR)
						throw "Stage3D did not preserve the back buffer after rejecting an oversized dimension.";
				}
				final image = new BitmapData(1, 1, false);
				context.drawToBitmapData(image);
				if (image.getPixel32(0, 0) != 0xFFFF00FF) throw "Stage3D did not read back the active SDL back buffer.";
				final texture = context.createTexture(1, 1, BGRA, false);
				texture.uploadFromBitmapData(image);
				texture.dispose();
				image.dispose();
				context.present();
				contextReady = true;
				stage.invalidate();
			});
			layer.requestContext3D();
		}

		var resized = false;
		var presented = false;
		var clicked = false;
		var framePhase = 0;
		stage.addEventListener(Event.RESIZE, _ -> {
			if (stage.stageWidth != 200 || stage.stageHeight != 120) throw "The native window resize did not reach Stage.";
			resized = true;
		});
		root.addEventListener(Event.ENTER_FRAME, _ -> {
			if (Sys.time() >= clickDeadline) throw "Timed out waiting for the desktop click.";
			if (framePhase != 0 && framePhase != 3 && framePhase != 4) throw "A new frame began before the previous frame advanced.";
			framePhase = 1;
			if (!presented) stage.invalidate();
		});
		root.addEventListener(Event.FRAME_CONSTRUCTED, _ -> {
			if (framePhase != 1) throw "FRAME_CONSTRUCTED did not follow ENTER_FRAME.";
			framePhase = 2;
		});
		root.addEventListener(Event.EXIT_FRAME, _ -> {
			if (framePhase != 2) throw "EXIT_FRAME did not follow FRAME_CONSTRUCTED.";
			framePhase = 3;
		});
		root.addEventListener(Event.RENDER, _ -> {
			if (framePhase != 3) throw "RENDER did not follow EXIT_FRAME.";
			framePhase = 4;
			if (resized && contextReady && !presented)
			{
				presented = true;
				Sys.println("OPENFL_FLIGHT_NATIVE_FRAME_READY");
			}
		});
		sprite.addEventListener(MouseEvent.CLICK, event -> {
			if (event.target != sprite || event.stageX != 85 || event.stageY != 28 || event.localX != 9 || event.localY != 8)
				throw "The desktop click did not reach the transformed Sprite.";
			clicked = true;
			// As in stock Lime, exit dispatches Lime's onExit and then ends the process with the code.
			app.onExit.add(code -> {
				if (code != 29 || !presented || exiting) throw "The native exit request did not report its code, or dispatched EXITING.";
				Sys.println('PASS public desktop Stage on $backend');
			});
			nativeApplication.exit(29);
		});
		haxe.Timer.delay(() -> window.resize(200, 120), 20);
		app.exec();
		throw "The native exit request returned instead of ending the process with its code.";
	}

	static function redSquare(x:Int):Shape
	{
		final square = new Shape();
		square.x = x;
		square.graphics.beginFill(0xFF0000);
		square.graphics.drawRect(0, 0, 10, 10);
		square.graphics.endFill();
		return square;
	}

	static function addDisplacementFilters(root:Sprite):BitmapData
	{
		final map = new BitmapData(4, 8, true, 0xFF808000);
		map.fillRect(new Rectangle(0, 0, 4, 4), 0xFF008000);
		final cachedParent = new Sprite();
		cachedParent.x = 44;
		cachedParent.y = 4;
		cachedParent.cacheAsBitmap = true;
		root.addChild(cachedParent);
		final swap = new ColorMatrixFilter([
			0, 0, 1, 0, 0,
			0, 1, 0, 0, 0,
			1, 0, 0, 0, 0,
			0, 0, 0, 1, 0
		]);
		final modes = [DisplacementMapFilterMode.CLAMP, DisplacementMapFilterMode.COLOR, DisplacementMapFilterMode.IGNORE,
			DisplacementMapFilterMode.WRAP, DisplacementMapFilterMode.COLOR, DisplacementMapFilterMode.COLOR];
		final colors = [0x880000, 0x008800, 0x000088, 0x888800];
		for (index in 0...modes.length)
		{
			final shape = new Shape();
			shape.x = 12 * index;
			for (column in 0...colors.length)
			{
				shape.graphics.beginFill(colors[column]);
				shape.graphics.drawRect(column * 2, 0, 2, 8);
				shape.graphics.endFill();
			}
			final filter = new DisplacementMapFilter(map, new Point(2, 0), BitmapDataChannel.RED, BitmapDataChannel.GREEN,
				8, 0, modes[index], 0xA04480, 1);
			shape.filters = switch (index)
			{
				case 4: [filter, swap];
				case 5: [swap, filter];
				default: [filter];
			};
			cachedParent.addChild(shape);
		}

		final vertical = new Shape();
		vertical.x = 72;
		vertical.cacheAsBitmapMatrix = new Matrix();
		for (row in 0...colors.length)
		{
			vertical.graphics.beginFill(colors[row]);
			vertical.graphics.drawRect(0, row * 2, 8, 2);
			vertical.graphics.endFill();
		}
		vertical.filters = [new DisplacementMapFilter(map, new Point(0, 2), BitmapDataChannel.GREEN, BitmapDataChannel.RED,
			0, 8, DisplacementMapFilterMode.CLAMP)];
		cachedParent.addChild(vertical);
		return map;
	}

	static function addShaderFilter(root:Sprite):BitmapData
	{
		final shape = new Shape();
		shape.x = 134;
		shape.y = 4;
		shape.graphics.beginFill(0x800000);
		shape.graphics.drawRect(0, 0, 8, 6);
		shape.graphics.endFill();
		shape.graphics.beginFill(0x008000);
		shape.graphics.drawRect(0, 6, 8, 6);
		shape.graphics.endFill();
		final overlay = new BitmapData(2, 2, true, 0x80240004);
		overlay.fillRect(new Rectangle(0, 0, 2, 1), 0x80003000);
		final shader = new DesktopEffectShader();
		shader.data.overlay.input = overlay;
		shader.data.overlay.filter = openfl.display3D.Context3DTextureFilter.NEAREST;
		shader.data.swizzle.value = [true];
		shader.data.taps.value = [2, 3];
		shader.data.gain.value = [1.0];
		shader.data.basis.value = [1.0, 0.0, 0.0, 1.0];
		shape.filters = [new ShaderFilter(shader)];
		root.addChild(shape);
		final constant = redSquare(146);
		constant.y = 4;
		final extension = new ShaderFilter(new DesktopConstantFilter());
		extension.leftExtension = 2;
		extension.topExtension = 1;
		constant.filters = [extension];
		root.addChild(constant);
		final transparent = redSquare(158);
		transparent.y = 4;
		final multiply = new ShaderFilter(new DesktopConstantFilter());
		multiply.blendMode = MULTIPLY;
		transparent.filters = [multiply];
		root.addChild(transparent);
		return overlay;
	}
}

private class DesktopEffectShader extends BitmapFilterShader
{
	@:glFragmentSource("
			varying vec2 openfl_TextureCoordv;
			uniform sampler2D openfl_Texture;
			uniform sampler2D overlay;
			uniform vec2 openfl_TextureSize;
			uniform bool swizzle;
			uniform ivec2 taps;
			uniform float gain;
			uniform mat2 basis;
			void main() {
				vec4 color = texture2D(openfl_Texture, openfl_TextureCoordv);
				vec3 rgb = swizzle && taps.x == 2 ? color.bgr : color.rgb;
			if (openfl_TextureSize.x != 9.0 || openfl_TextureSize.y != 13.0) rgb = vec3(1, 0, 1);
				gl_FragColor = vec4(rgb * gain + texture2D(overlay, basis * openfl_TextureCoordv).rgb, color.a);
			}")
	public function new() super();
}

private class DesktopConstantFilter extends BitmapFilterShader
{
	@:glFragmentSource("void main() { gl_FragColor = vec4(0.125, 0.25, 0.5, 1.0); }")
	public function new() super();
}

private class DesktopPaintShader extends GraphicsShader
{
	@:glVertexSource("#pragma header
		void main() {
			#pragma body
			gl_Position = openfl_Matrix * (openfl_Position + vec4(1.0, 0.0, 0.0, 0.0));
		}")
	@:glFragmentSource("#pragma header
		uniform sampler2D overlay;
		void main() {
			vec4 sampled = texture2D(bitmap, openfl_TextureCoordv).bgra;
			gl_FragColor = vec4(sampled.rgb + texture2D(overlay, openfl_TextureCoordv).rgb, sampled.a);
		}")
	public function new() super();
}
