import openfl.display.Application;
import openfl.display.Bitmap;
import openfl.display.BitmapData;
import openfl.display.BitmapDataChannel;
import openfl.display.BlendMode;
import openfl.display.Shape;
import openfl.display.Sprite;
import openfl.filters.BevelFilter;
import openfl.filters.BitmapFilter;
import openfl.filters.BitmapFilterShader;
import openfl.filters.BitmapFilterType;
import openfl.filters.BlurFilter;
import openfl.filters.ColorMatrixFilter;
import openfl.filters.ConvolutionFilter;
import openfl.filters.DisplacementMapFilter;
import openfl.filters.DisplacementMapFilterMode;
import openfl.filters.DropShadowFilter;
import openfl.filters.GlowFilter;
import openfl.filters.ShaderFilter;
import openfl.geom.Point;
import openfl.geom.Rectangle;

class FilterPixelCapture
{
	static inline var CELL_WIDTH = 52;
	static inline var CELL_HEIGHT = 42;
	static inline var WIDTH = CELL_WIDTH * 6;
	static inline var HEIGHT = CELL_HEIGHT * 4;
	static inline var BACKGROUND = 0x203040;

	static function main():Void
	{
		#if harness_capture
		trace(harness.CaptureProvenance.requireReference());
		#end
		#if (sys && !harness_capture)
		final limeApp = new lime.app.Application();
		#elseif js
		final element = js.Browser.document.createDivElement();
		element.style.width = WIDTH + "px";
		element.style.height = HEIGHT + "px";
		js.Browser.document.body.appendChild(element);
		#end
		final app = new Application();
		final window = app.createWindow(cast {
			title: "OpenFL filter samples", width: WIDTH, height: HEIGHT, frameRate: 60,
			context: {
				background: BACKGROUND, hardware: true
				#if js
				, type: lime.graphics.RenderContextType.WEBGL
				#end
			}
			#if js
			, element: element
			#elseif openfl_flight_native_host
			, flightBackend: Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND")
			#end
		});
		final stage = window.stage;
		stage.color = BACKGROUND;
		#if sys
		final captureWindow = #if harness_capture window #else limeApp.window #end;
		#end

		final source = new BitmapData(14, 12, true, 0);
		source.fillRect(new Rectangle(0, 0, 8, 9), 0xFF786048);
		source.fillRect(new Rectangle(8, 2, 6, 10), 0x8060A0E0);
		source.fillRect(new Rectangle(3, 2, 3, 5), 0xFFA06030);
		final map = new BitmapData(14, 12, true, 0xFF008000);
		map.fillRect(new Rectangle(7, 0, 7, 12), 0xFFFF8000);
		final shader = new CaptureShader();
		shader.data.gain.value = [1.0];
		final names = [];
		function add(name:String, filters:Array<BitmapFilter>, cached:Bool = false, masked:Bool = false):Sprite
		{
			final cell = names.length;
			names.push(name);
			final wrapper = new Sprite();
			wrapper.x = cell % 6 * CELL_WIDTH;
			wrapper.y = Std.int(cell / 6) * CELL_HEIGHT;
			wrapper.cacheAsBitmap = cached;
			final group = new Sprite();
			group.x = 19;
			group.y = 13;
			group.addChild(new Bitmap(source.clone()));
			group.filters = filters;
			if (masked)
			{
				final mask = new Shape();
				mask.graphics.beginFill(0);
				mask.graphics.drawRect(19, 13, 7, 8);
				mask.graphics.endFill();
				wrapper.addChild(mask);
				group.mask = mask;
			}
			wrapper.addChild(group);
			stage.addChild(wrapper);
			return group;
		}

		function bevel(type:BitmapFilterType):BevelFilter
			return new BevelFilter(4, 30, 0xFFE0A0, 0.8, 0x3040F0, 0.6, 4, 3, 1, 1, type);
		function shadow(quality:Int, inner:Bool = false):DropShadowFilter
			return new DropShadowFilter(5, 38, 0xE05010, 0.8, 4, 3, 1, quality, inner);
		function glow(quality:Int, inner:Bool = false):GlowFilter
			return new GlowFilter(0x80F030, 0.8, 4, 3, 1, quality, inner);
		function convolution(clamp:Bool):ConvolutionFilter
			return new ConvolutionFilter(3, 3, [0, 0, 0, 0, 0, 1, 0, 0, 0], 1, 0, false, clamp, 0xE020D0, 1);
		function displacement(mode:DisplacementMapFilterMode, point:Point):DisplacementMapFilter
			return new DisplacementMapFilter(map, point, BitmapDataChannel.RED, BitmapDataChannel.GREEN, 8, 0, mode, 0xE020D0, 1);
		function shaderFilter(blend:BlendMode):ShaderFilter
		{
			final filter = new ShaderFilter(shader);
			filter.leftExtension = 3;
			filter.rightExtension = 5;
			filter.topExtension = 2;
			filter.bottomExtension = 4;
			filter.blendMode = blend;
			return filter;
		}
		function color():ColorMatrixFilter
			return new ColorMatrixFilter([1, 0, 0, 0, 16, 0, 0.5, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 0]);

		add("control", []);
		add("blur-low", [new BlurFilter(4, 3, 1)]);
		final highBlur = add("blur-high", [new BlurFilter(4, 3, 3)]);
		add("bevel-inner", [bevel(BitmapFilterType.INNER)]);
		final fullBevel = add("bevel-full", [bevel(BitmapFilterType.FULL)]);
		add("bevel-outer-color", [bevel(BitmapFilterType.OUTER), color()]);
		add("shadow-low", [shadow(1)]);
		final highShadow = add("shadow-high", [shadow(3)]);
		add("shadow-inner", [shadow(1, true)]);
		add("glow-low", [glow(1)]);
		final highGlow = add("glow-high", [glow(3)]);
		add("glow-inner", [glow(1, true)]);
		add("convolution-clamp", [convolution(true)]);
		add("convolution-color", [convolution(false)]);
		add("displacement-wrap", [displacement(DisplacementMapFilterMode.WRAP, new Point())]);
		add("displacement-clamp", [displacement(DisplacementMapFilterMode.CLAMP, new Point())]);
		add("displacement-ignore", [displacement(DisplacementMapFilterMode.IGNORE, new Point())]);
		add("displacement-color-offset", [displacement(DisplacementMapFilterMode.COLOR, new Point(2, -1))]);
		add("shader-multiply", [shaderFilter(BlendMode.MULTIPLY)]);
		final normalShader = add("shader-color", [shaderFilter(BlendMode.NORMAL), color()]);
		add("color-shader", [color(), shaderFilter(BlendMode.NORMAL)]);
		final nested = add("cache-nested", [glow(1)], true);
		final masked = add("cache-masked", [shadow(1)], true, true);
		masked.blendMode = BlendMode.ADD;
		final ordered = add("cache-ordered", [new BlurFilter(4, 3, 1), color()], true);

		final cpuSource = new BitmapData(6, 5, true, 0xFFFFFF00);
		final cpuDest = new BitmapData(6, 5, true, 0);
		for (y in 0...cpuDest.height)
			for (x in 0...cpuDest.width)
				cpuDest.setPixel32(x, y, 0xFF000000 | ((x + 2) * 24 << 16) | ((y + 3) * 24 << 8) | (x + y) * 8);
		final cpuMap = new BitmapData(6, 5, true, 0xFF008000);
		cpuMap.fillRect(new Rectangle(3, 0, 3, 5), 0xFFFF8000);
		for (mode in [DisplacementMapFilterMode.WRAP, DisplacementMapFilterMode.CLAMP, DisplacementMapFilterMode.IGNORE, DisplacementMapFilterMode.COLOR])
		{
			final destination = cpuDest.clone();
			destination.applyFilter(cpuSource, new Rectangle(1, 1, 3, 2), new Point(2, 1),
				new DisplacementMapFilter(cpuMap, new Point(1, 1), BitmapDataChannel.RED, BitmapDataChannel.GREEN, 3, 0, mode, 0xE020D0, 1));
			// Guarded OpenFL 9.5.2 colors. 9.5.2 displaced the receiver's own pixels across the whole bitmap and ignored
			// sourceRect and destPoint, so these are kept as the stock record and not asserted: Flash filters the source
			// region into the destination region only (flight-gaps.md, Flash BitmapData filter sampling and modes).
			final stock = [{x: 2, y: 0, color: 0xFF474807}, {x: 0, y: 1, color: 0xFF9B4823},
				{x: 2, y: 2, color: 0xFF477817}, {x: 4, y: 3, color: 0xFF6C9B30}];
			// Flash writes the sourceRect-sized region at destPoint and leaves every other receiver pixel unchanged.
			// The source is solid yellow and differs from every receiver pixel, so each region pixel must change.
			for (y in 0...cpuDest.height)
				for (x in 0...cpuDest.width)
				{
					final inside = x >= 2 && x < 5 && y >= 1 && y < 3;
					final before = cpuDest.getPixel32(x, y);
					final actual = destination.getPixel32(x, y);
					if (inside == (actual == before))
						throw 'CPU displacement $mode at $x,$y ${inside ? "left the destination region unchanged" : "wrote outside the destination region"}: '
							+ StringTools.hex(actual, 8) + '.';
				}
			trace("FILTER CPU " + mode + " " + [for (y in 0...5) for (x in 0...6) StringTools.hex(destination.getPixel32(x, y), 8)].join(""));
		}

		var frame = 0;
		var phase = 0;
		stage.addEventListener(openfl.events.Event.ENTER_FRAME, _ -> stage.invalidate());
		function sample():Void
		{
			if (phase >= 3) return;
			if (++frame < (phase == 0 ? 1 : 3)) return;
			frame = 0;
			#if js
			final gl:Dynamic = window.context.webgl;
			final pixels = new js.lib.Uint8Array(WIDTH * HEIGHT * 4);
			gl.readPixels(0, gl.drawingBufferHeight - HEIGHT, WIDTH, HEIGHT, gl.RGBA, gl.UNSIGNED_BYTE, pixels);
			function pixel(x:Int, y:Int):Int
			{
				final offset = ((HEIGHT - 1 - y) * WIDTH + x) * 4;
				return (pixels[offset] << 16) | (pixels[offset + 1] << 8) | pixels[offset + 2];
			}
			#else
			final image = captureWindow.readPixels();
			if (image == null) throw "The filter frame was unavailable.";
			function pixel(x:Int, y:Int):Int return image.getPixel32(x, y) >>> 8;
			#end
			final control = pixel(21, 14);
			if (control != 0x786048 || pixel(0, 0) != BACKGROUND)
				throw "Incorrect framebuffer origin or colors " + StringTools.hex(control, 6) + " " + StringTools.hex(pixel(0, 0), 6);
			for (i in 0...names.length)
			{
				final x = i % 6 * CELL_WIDTH;
				final y = Std.int(i / 6) * CELL_HEIGHT;
				final buffer = new StringBuf();
				for (dy in [5, 8, 11, 13, 15, 17, 20, 23, 25, 28, 31, 34])
					for (dx in 0...CELL_WIDTH)
						buffer.add(StringTools.hex(pixel(x + dx, y + dy), 6));
				trace('FILTER FRAME $phase ${names[i]} ' + buffer.toString());
			}
			checkBlur(pixel, phase);
			checkComposition(pixel, phase);
			checkBevelGlowAndShadow(pixel, phase);
			checkPixel("Explicit parent cache and stored child filter", pixel(3 * CELL_WIDTH + 18, 3 * CELL_HEIGHT + 15),
				phase == 2 ? BACKGROUND : 0x325440);
			for (cell in 0...2)
			{
				checkPixel("Convolution interior", pixel(cell * CELL_WIDTH + 31, 2 * CELL_HEIGHT + 23), 0x406890);
				checkPixel("Convolution trailing edge", pixel(cell * CELL_WIDTH + 32, 2 * CELL_HEIGHT + 23), BACKGROUND);
			}
			for (cell in 2...6)
			{
				// Guarded OpenFL 9.5.2 clamps every mode, so its leading edge is 0x786048 in all four cells. That stays the
				// stock record; Flash's edge modes are asserted instead (flight-gaps.md, Flash displacement edge modes).
				final stockLeadingEdge = 0x786048;
				switch (cell)
				{
					case 2: // WRAP takes the left edge's samples from the right side's half-alpha 0x8060A0E0 block.
						checkPixel("Displacement WRAP leading edge", pixel(cell * CELL_WIDTH + 20, 2 * CELL_HEIGHT + 15), 0x406890);
					case 3: // CLAMP repeats the edge column, which is also the stock result.
						checkPixel("Displacement CLAMP leading edge", pixel(cell * CELL_WIDTH + 22, 2 * CELL_HEIGHT + 15), stockLeadingEdge);
					case 4: // IGNORE keeps the undisplaced 0xFFA06030 pixel.
						checkPixel("Displacement IGNORE leading edge", pixel(cell * CELL_WIDTH + 22, 2 * CELL_HEIGHT + 15), 0xA06030);
					default: // COLOR substitutes the filter's color at alpha 1.
						checkPixel("Displacement COLOR leading edge", pixel(cell * CELL_WIDTH + 22, 2 * CELL_HEIGHT + 15), 0xE020D0);
				}
				checkPixel("Displacement offset", pixel(cell * CELL_WIDTH + 26, 2 * CELL_HEIGHT + 15), cell == 5 ? 0x956037 : 0x406890);
			}
			trace('FILTER FLAGS $phase ${nested.cacheAsBitmap} ${masked.cacheAsBitmap} ${ordered.cacheAsBitmap}');
			switch (phase++)
			{
				case 0:
					(cast highBlur.filters[0] : BlurFilter).quality = 1;
					(cast fullBevel.filters[0] : BevelFilter).type = BitmapFilterType.INNER;
					(cast highShadow.filters[0] : DropShadowFilter).quality = 1;
					(cast highGlow.filters[0] : GlowFilter).quality = 1;
					shader.data.gain.value = [0.5];
					(cast normalShader.filters[0] : ShaderFilter).invalidate();
					(cast nested.filters[0] : GlowFilter).color = 0xF020E0;
					(cast masked.getChildAt(0) : Bitmap).bitmapData.setPixel32(2, 1, 0xFFF0C080);
					ordered.filters = [color(), new BlurFilter(4, 3, 1)];
				case 1:
					nested.filters = [];
					masked.cacheAsBitmap = true;
					masked.filters = [];
					ordered.filters = [];
				case 2:
					trace("PASS FilterPixelCapture");
					#if js
					js.Browser.document.body.dataset.flightApp = "pass";
					#else
					captureWindow.close();
					#end
			}
		}
		#if openfl_flight_web
		flight.esm.Signals.connectSignal(cast window.onRender, _ -> sample());
		#elseif js
		window.onRender.add(_ -> sample(), false, -1000);
		app.exec();
		#else
		captureWindow.onRender.add(_ -> sample(), false, -1000);
		app.exec();
		#end
	}
	// The high-quality crop becomes the low-quality crop after the live edit.
	static function checkBlur(pixel:(Int, Int)->Int, phase:Int):Void
	{
		final locations = [{x: 22, y: 15}, {x: 26, y: 15}, {x: 22, y: 20}, {x: 33, y: 15}];
		final low = [0x735840, 0x625852, 0x635243, 0x273D52];
		final high = [0x6C5543, 0x5A5755, 0x615245, 0x293E54];
		for (cell in 1...3)
		{
			final expected = cell == 2 && phase == 0 ? high : low;
			for (i in 0...locations.length)
			{
				final location = locations[i];
				final actual = pixel(cell * CELL_WIDTH + location.x, location.y);
				checkPixel('Blur capture $cell phase $phase at ${location.x},${location.y}', actual, expected[i]);
			}
		}
	}

	static function checkComposition(pixel:(Int, Int)->Int, phase:Int):Void
	{
		checkPixel("Shader before color matrix", pixel(CELL_WIDTH + 31, 3 * CELL_HEIGHT + 15),
			phase == 0 ? 0x884050 : 0x502C38);
		checkPixel("Color matrix before shader", pixel(2 * CELL_WIDTH + 31, 3 * CELL_HEIGHT + 15), 0x804058);
		checkPixel("Ordered filters in the parent cache", pixel(5 * CELL_WIDTH + 22, 3 * CELL_HEIGHT + 20),
			phase == 2 ? 0x786048 : 0x6E3142);
		checkPixel("Additive masked cache presentation", pixel(4 * CELL_WIDTH + 20, 3 * CELL_HEIGHT + 15),
			phase == 0 ? 0x989088 : phase == 1 ? 0x786048 : BACKGROUND);
		if (phase == 2)
			checkPixel("Retained filtered bitmap at the new mask origin", pixel(4 * CELL_WIDTH + 25, 3 * CELL_HEIGHT + 17), 0xF0C080);
	}

	static function checkBevelGlowAndShadow(pixel:(Int, Int)->Int, phase:Int):Void
	{
		checkPixel("Full bevel changes to inner", pixel(4 * CELL_WIDTH + 17, 15), phase == 0 ? 0xB1A27E : BACKGROUND);
		checkPixel("Outer bevel before color matrix", pixel(5 * CELL_WIDTH + 17, 15), 0xBB597E);
		checkPixel("Low quality outer shadow", pixel(33, CELL_HEIGHT + 20), 0x523A37);
		checkPixel("Shadow retains pass counts after quality edit", pixel(CELL_WIDTH + 33, CELL_HEIGHT + 20), 0x39353C);
		checkPixel("Low quality outer glow", pixel(3 * CELL_WIDTH + 18, CELL_HEIGHT + 15), 0x325440);
		checkPixel("Glow recalculates with the previous quality", pixel(4 * CELL_WIDTH + 18, CELL_HEIGHT + 15), 0x294340);
	}

	static function checkPixel(label:String, actual:Int, expected:Int):Void
	{
		for (shift in [0, 8, 16])
			if (Math.abs(((actual >>> shift) & 255) - ((expected >>> shift) & 255)) > 1)
				throw '$label produced ${StringTools.hex(actual, 6)}. Expected ${StringTools.hex(expected, 6)}.';
	}
}

private class CaptureShader extends BitmapFilterShader
{
	@:glFragmentSource("
		varying vec2 openfl_TextureCoordv;
		uniform sampler2D openfl_Texture;
		uniform float gain;
		void main() {
			vec4 color = texture2D(openfl_Texture, openfl_TextureCoordv);
			gl_FragColor = vec4(color.bgr * gain, color.a);
		}")
	public function new()
	{
		super();
	}
}
