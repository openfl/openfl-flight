import openfl.display.Bitmap;
import openfl.display.BitmapData;
import openfl.display.BlendMode;
import openfl.display.DisplayObject;
import openfl.display.Shape;
import openfl.display.Sprite;
import openfl.filters.BlurFilter;
import openfl.filters.ColorMatrixFilter;
import openfl.filters.DropShadowFilter;
import openfl.filters.GlowFilter;
import openfl.geom.ColorTransform;
import openfl.geom.Matrix;
import openfl.geom.Rectangle;

/**
	BitmapData.draw of bitmap-only display trees. Prints every captured
	pixel so the browser WebGL capture, the Node CPU flattener and the native
	Cairo path can be compared case by case.
**/
class PortableDrawProbe
{
	static final WIDTH = 24;
	static final HEIGHT = 20;
	static final BACKGROUND = 0xFF203040;

	static function main():Void
	{
		for (entry in cases())
			capture(entry.name, entry.source(), entry.matrix);
		// Every path follows Flash here: the portable path, the browser and native Cairo.
		{
			// Flash composites a blended container as a group: (F0C060 at half over 60F060) multiplied with 8080F0.
			expect("container blend", 9, 7, 0xFF546C5A);
			// Flash masks by alpha when the mask and the maskee both cache as bitmaps.
			expect("alpha mask", 5, 4, BACKGROUND);
			expect("alpha mask", 9, 6, 0xFF2C3672);
			// Flash places a mask's child Bitmap by its own transform and bitmap size.
			expect("placed mask", 13, 5, 0xFFC04040);
			expect("placed mask", 3, 5, BACKGROUND);
			// Flash multiplies alpha by alphaMultiplier before adding alphaOffset: 255 * 0.6 + 20 = 173.
			expectAlphaOffset();
		}
		if (portable())
		{
			for (name in ["vector", "vector scroll rect"])
				for (y in 0...HEIGHT)
					for (x in 0...WIDTH)
						expect(name, x, y, BACKGROUND);
		}
		final path = portable() ? "portable" : browser() ? "browser" : "scene renderer";
		log(failures.length == 0 ? 'DONE PortableDrawProbe $path' : 'FAIL PortableDrawProbe $path ' + failures.join("; "));
	}

	static function cases():Array<{name:String, source:Void->DisplayObject, matrix:Matrix}>
	{
		final result = [];
		function entry(name:String, source:Void->DisplayObject, matrix:Matrix):Void
			result.push({name: name, source: source, matrix: matrix});
		entry("plain", plain, new Matrix(1, 0, 0, 1, 1, 2));
		entry("scroll rect", scrolled, new Matrix(1, 0, 0, 1, 2, 1));
		entry("color transform", tinted, new Matrix(1, 0, 0, 1, 1, 1));
		entry("opaque background", backed, new Matrix(1, 0, 0, 1, 2, 2));
		entry("translucent background", translucentBacked, new Matrix(1, 0, 0, 1, 1, 1));
		entry("clipped background", clippedBacked, new Matrix(1, 0, 0, 1, 1, 1));
		entry("bounds mask", boundsMasked, new Matrix(1, 0, 0, 1, 1, 1));
		entry("alpha mask", alphaMasked, new Matrix(1, 0, 0, 1, 1, 1));
		entry("placed mask", placedMask, new Matrix(1, 0, 0, 1, 1, 1));
		// Unsmoothed scaling samples source pixels at destination pixel centers, as in Flash.
		entry("scaled nearest", () -> bitmap(7, 5, 0xFF3080C0), new Matrix(2, 0, 0, 3, 1, 1));
		entry("blur filter", () -> filtered([new BlurFilter(4, 2, 1)]), new Matrix(1, 0, 0, 1, 4, 4));
		entry("glow filter", () -> filtered([new GlowFilter(0x40E020, 0.75, 4, 4, 2, 1)]), new Matrix(1, 0, 0, 1, 4, 4));
		entry("shadow filter", () -> filtered([new DropShadowFilter(3, 45, 0x101010, 0.6, 2, 2, 1, 1)]), new Matrix(1, 0, 0, 1, 4, 4));
		entry("blur quality 3", () -> filtered([new BlurFilter(7, 5, 3)]), new Matrix(1, 0, 0, 1, 4, 4));
		entry("wide glow", () -> filtered([new GlowFilter(0xE04060, 0.5, 9, 3, 1, 3)]), new Matrix(1, 0, 0, 1, 4, 4));
		entry("negative shadow", () -> filtered([new DropShadowFilter(4, 225, 0x2040A0, 0.8, 3, 5, 1, 2)]), new Matrix(1, 0, 0, 1, 6, 6));
		entry("color matrix filter", () -> filtered([new ColorMatrixFilter([0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 1, 0])]),
			new Matrix(1, 0, 0, 1, 4, 4));
		entry("container blend", blended, new Matrix(1, 0, 0, 1, 1, 1));
		entry("nested color filter", nestedColorFilter, new Matrix(1, 0, 0, 1, 3, 3));
		entry("leaf blends", leafBlends, new Matrix(1, 0, 0, 1, 0, 0));
		entry("vector", vector, new Matrix(1, 0, 0, 1, 1, 1));
		entry("vector scroll rect", vectorScrolled, new Matrix(1, 0, 0, 1, 2, 1));
		return result;
	}

	static final captures = new Map<String, Array<Int>>();
	static final failures:Array<String> = [];

	static function portable():Bool
	{
		#if openfl_portable_draw
		return true;
		#elseif js
		return js.Syntax.code("typeof document === 'undefined'");
		#else
		return false;
		#end
	}

	// The browser draws bitmap trees on the portable path and captures the rest with the scene renderer.
	static function browser():Bool
	{
		#if js
		return js.Syntax.code("typeof document !== 'undefined'");
		#else
		return false;
		#end
	}

	static function expectAlphaOffset():Void
	{
		final root = new Sprite();
		final target = new Bitmap(new BitmapData(2, 2, true, 0xFFA06080));
		target.transform.colorTransform = new ColorTransform(1, 1, 1, 0.6, 0, 0, 0, 20);
		root.addChild(target);
		final image = new BitmapData(2, 2, true, 0);
		image.draw(root);
		final alpha = image.getPixel32(0, 0) >>> 24;
		if (alpha != 173) failures.push('alpha offset alpha $alpha, expected 173');
	}

	static function expect(name:String, x:Int, y:Int, expected:Int):Void
	{
		final actual = captures.get(name)[y * WIDTH + x];
		if (actual != expected) failures.push('$name ($x, $y) ${StringTools.hex(actual, 8)}, expected ${StringTools.hex(expected, 8)}');
	}

	static function leafBlends():DisplayObject
	{
		final root = new Sprite();
		root.addChild(bitmap(24, 20, 0xFF6080C0));
		final modes = [BlendMode.ADD, BlendMode.MULTIPLY, BlendMode.SCREEN, BlendMode.OVERLAY, BlendMode.DARKEN, BlendMode.LIGHTEN,
			BlendMode.HARDLIGHT, BlendMode.DIFFERENCE];
		for (index in 0...modes.length)
		{
			final tile = bitmap(5, 6, index % 2 == 0 ? 0xFFE0A040 : 0x9040E0A0, (index % 4) * 6, Std.int(index / 4) * 8 + 2);
			tile.blendMode = modes[index];
			root.addChild(tile);
		}
		return root;
	}

	static function bitmap(width:Int, height:Int, color:Int, x:Float = 0, y:Float = 0):Bitmap
	{
		final data = new BitmapData(width, height, true, color);
		for (row in 0...height)
			for (column in 0...width)
				if ((row + column) % 3 == 0) data.setPixel32(column, row, (color & 0xFFFFFF) | 0x80000000);
		final result = new Bitmap(data);
		result.x = x;
		result.y = y;
		return result;
	}

	static function plain():DisplayObject
	{
		final root = new Sprite();
		root.addChild(bitmap(8, 6, 0xFFE06030, 2, 1));
		final child = new Sprite();
		child.x = 6;
		child.y = 5;
		child.alpha = 0.5;
		child.addChild(bitmap(7, 7, 0xFF30A0E0));
		root.addChild(child);
		return root;
	}

	static function scrolled():DisplayObject
	{
		final root = new Sprite();
		final clip = new Sprite();
		clip.x = 3;
		clip.y = 2;
		clip.scrollRect = new Rectangle(2, 1, 9, 8);
		clip.addChild(bitmap(14, 12, 0xFF50C070));
		clip.addChild(bitmap(4, 4, 0xFFF0F040, 8, 7));
		root.addChild(clip);
		return root;
	}

	static function tinted():DisplayObject
	{
		final root = new Sprite();
		final group = new Sprite();
		group.transform.colorTransform = new ColorTransform(0.5, 1, 0.75, 1, 40, -20, 10, 0);
		final first = bitmap(9, 7, 0xFFA06080, 1, 1);
		first.transform.colorTransform = new ColorTransform(1, 0.5, 1, 0.6, 0, 30, 0, 20);
		group.addChild(first);
		group.addChild(bitmap(6, 6, 0x80808080, 8, 8));
		root.addChild(group);
		return root;
	}

	static function backed():DisplayObject
	{
		final root = new Sprite();
		final holder = new Sprite();
		holder.opaqueBackground = 0x9050C0;
		holder.addChild(bitmap(6, 5, 0x80F0A000, 3, 2));
		holder.addChild(bitmap(4, 4, 0xFF00A0F0, 8, 7));
		root.addChild(holder);
		final plain = bitmap(5, 5, 0x40FFFFFF, 14, 1);
		plain.opaqueBackground = 0x204080;
		root.addChild(plain);
		return root;
	}

	// The uncached background stays opaque and untinted under the object's alpha and color transform.
	static function translucentBacked():DisplayObject
	{
		final root = new Sprite();
		final holder = new Sprite();
		holder.opaqueBackground = 0x30A060;
		holder.alpha = 0.5;
		holder.addChild(bitmap(5, 4, 0xFFE04020, 2, 3));
		root.addChild(holder);
		final tinted = bitmap(6, 6, 0x80FFFFFF, 12, 2);
		tinted.opaqueBackground = 0x6040A0;
		tinted.transform.colorTransform = new ColorTransform(0.5, 1, 1, 1, 40, 0, 0, 0);
		root.addChild(tinted);
		return root;
	}

	// The object's scroll rectangle and mask clip its uncached background.
	static function clippedBacked():DisplayObject
	{
		final root = new Sprite();
		final scrolled = new Sprite();
		scrolled.opaqueBackground = 0xC08030;
		scrolled.addChild(bitmap(10, 8, 0xFF2060E0, 0, 0));
		scrolled.scrollRect = new Rectangle(2, 3, 5, 4);
		scrolled.x = 1;
		scrolled.y = 2;
		root.addChild(scrolled);
		final masked = bitmap(6, 7, 0x80F0F0F0, 11, 3);
		masked.opaqueBackground = 0x406020;
		final mask = bitmap(4, 3, 0xFF000000, 13, 5);
		root.addChild(masked);
		root.addChild(mask);
		masked.mask = mask;
		return root;
	}

	static function boundsMasked():DisplayObject
	{
		final root = new Sprite();
		final content = bitmap(16, 14, 0xFFC04040, 1, 1);
		root.addChild(content);
		final mask = bitmap(7, 6, 0x10000000, 5, 4);
		root.addChild(mask);
		content.mask = mask;
		return root;
	}

	static function alphaMasked():DisplayObject
	{
		final root = new Sprite();
		final content = bitmap(16, 14, 0xFF4040C0, 1, 1);
		content.cacheAsBitmap = true;
		root.addChild(content);
		final data = new BitmapData(10, 8, true, 0);
		for (row in 0...8)
			for (column in 0...10)
				data.setPixel32(column, row, ((column * 25) << 24) | 0xFFFFFF);
		final mask = new Bitmap(data);
		mask.x = 4;
		mask.y = 3;
		mask.cacheAsBitmap = true;
		root.addChild(mask);
		content.mask = mask;
		return root;
	}

	static function placedMask():DisplayObject
	{
		final root = new Sprite();
		final content = bitmap(16, 14, 0xFFC04040, 1, 1);
		root.addChild(content);
		final mask = new Sprite();
		mask.x = 3;
		mask.y = 2;
		final wide = bitmap(4, 3, 0xFF000000, 2, 1);
		wide.scaleX = 2;
		mask.addChild(wide);
		mask.addChild(bitmap(3, 3, 0xFF000000, 10, 6));
		root.addChild(mask);
		content.mask = mask;
		return root;
	}

	static function filtered(filters:Array<openfl.filters.BitmapFilter>):DisplayObject
	{
		final root = new Sprite();
		final target = bitmap(9, 7, 0xFFE0B040, 2, 2);
		target.filters = filters;
		root.addChild(target);
		return root;
	}

	static function blended():DisplayObject
	{
		final root = new Sprite();
		root.addChild(bitmap(18, 14, 0xFF8080F0, 0, 0));
		final group = new Sprite();
		group.blendMode = BlendMode.MULTIPLY;
		group.addChild(bitmap(9, 9, 0xFFF0C060, 2, 2));
		group.addChild(bitmap(9, 9, 0x8060F060, 7, 5));
		root.addChild(group);
		return root;
	}

	static function nestedColorFilter():DisplayObject
	{
		final root = new Sprite();
		final group = new Sprite();
		group.alpha = 0.75;
		group.transform.colorTransform = new ColorTransform(1, 0.5, 0.5, 0.75, 0, 0, 40, 0);
		final target = bitmap(8, 6, 0xFF60A0E0, 2, 2);
		target.filters = [new GlowFilter(0xFF2020, 1, 3, 3, 1, 1)];
		group.addChild(target);
		root.addChild(group);
		return root;
	}

	static function vector():DisplayObject
	{
		final shape = new Shape();
		shape.graphics.beginFill(0xFF8000);
		shape.graphics.drawRect(2, 2, 8, 6);
		shape.graphics.endFill();
		return shape;
	}

	// The scroll rectangle case with vector content, which the browser captures with WebGL.
	static function vectorScrolled():DisplayObject
	{
		final root = new Sprite();
		final clip = new Sprite();
		clip.x = 3;
		clip.y = 2;
		clip.scrollRect = new Rectangle(2, 1, 9, 8);
		final shape = new Shape();
		shape.graphics.beginFill(0x50C070);
		shape.graphics.drawRect(0, 0, 14, 12);
		shape.graphics.endFill();
		clip.addChild(shape);
		clip.addChild(bitmap(4, 4, 0xFFF0F040, 8, 7));
		root.addChild(clip);
		return root;
	}

	static function capture(name:String, source:DisplayObject, matrix:Matrix):Void
	{
		final image = new BitmapData(WIDTH, HEIGHT, true, BACKGROUND);
		image.draw(source, matrix);
		final pixels = new StringBuf();
		final values = [];
		for (y in 0...HEIGHT)
			for (x in 0...WIDTH)
			{
				values.push(image.getPixel32(x, y));
				pixels.add(StringTools.hex(image.getPixel32(x, y), 8));
			}
		captures.set(name, values);
		log('DRAW $name ${pixels.toString()}');
	}

	static function log(line:String):Void
	{
		#if js
		js.Syntax.code("console.log({0})", line);
		js.Syntax.code("if (typeof document !== 'undefined') { const p = document.createElement('pre'); p.textContent = {0}; document.body.appendChild(p); }",
			line);
		#else
		Sys.println(line);
		#end
	}
}
