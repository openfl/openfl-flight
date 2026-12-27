package;

import format.png.Reader;
import format.png.Tools;
import format.png.Writer;
import haxe.io.Bytes;
import haxe.io.BytesInput;
import haxe.io.BytesOutput;
import lime.graphics.ImageFileFormat;
import lime.graphics.PixelFormat;
import lime.math.Rectangle;
import lime.math.Vector2;
import sys.io.File;
import sys.FileSystem;

/**
	The part of lime.graphics.Image that Lime's icon code (IconHelper, ImageHelper and BMP) uses, in pure Haxe, for
	lime-flight's tools, which run in Neko without a native library: PNG read and written with the format library, and
	pixels resized as ImageDataUtil.resize does without CFFI, which its comment says matches the native resize Lime's
	tools use. Straight (not premultiplied) RGBA, as Image.fromFile gives.
**/
class ToolImage
{
	public var width:Int;
	public var height:Int;
	public var premultiplied:Bool = false;
	public var format:PixelFormat = RGBA32;
	// RGBA, one byte each, rows top to bottom
	public var data:Bytes;
	public var buffer(get, never):ToolImage;
	public var rect(get, never):Rectangle;

	public function new(buffer:Dynamic = null, offsetX:Int = 0, offsetY:Int = 0, width:Int = -1, height:Int = -1, color:Null<Int> = null)
	{
		this.width = width < 0 ? 0 : width;
		this.height = height < 0 ? 0 : height;
		data = Bytes.alloc(this.width * this.height * 4);
		data.fill(0, data.length, 0);
		// Image's color is RGBA
		if (color != null && color != 0)
		{
			for (i in 0...this.width * this.height)
			{
				data.set(i * 4, (color >>> 24) & 0xFF);
				data.set(i * 4 + 1, (color >>> 16) & 0xFF);
				data.set(i * 4 + 2, (color >>> 8) & 0xFF);
				data.set(i * 4 + 3, color & 0xFF);
			}
		}
	}

	public static function fromRGBA(pixels:Bytes, width:Int, height:Int):ToolImage
	{
		final image = new ToolImage(null, 0, 0, 0, 0);
		image.width = width;
		image.height = height;
		image.data = pixels;
		return image;
	}

	public static function fromFile(path:String):ToolImage
	{
		return path == null || !FileSystem.exists(path) ? null : fromBytes(File.getBytes(path));
	}

	/** PNG only: a JPEG icon needs the native decoder, which the tools do not have **/
	public static function fromBytes(bytes:Bytes):ToolImage
	{
		if (bytes == null || bytes.length < 8 || bytes.get(0) != 0x89 || bytes.get(1) != 0x50 || bytes.get(2) != 0x4E || bytes.get(3) != 0x47)
			return null;
		try
		{
			final png = new Reader(new BytesInput(bytes)).read();
			final header = Tools.getHeader(png);
			// BGRA, straight alpha
			final bgra = Tools.extract32(png);
			final rgba = Bytes.alloc(bgra.length);
			var i = 0;
			while (i < bgra.length)
			{
				rgba.set(i, bgra.get(i + 2));
				rgba.set(i + 1, bgra.get(i + 1));
				rgba.set(i + 2, bgra.get(i));
				rgba.set(i + 3, bgra.get(i + 3));
				i += 4;
			}
			return fromRGBA(rgba, header.width, header.height);
		}
		catch (_:Dynamic)
		{
			return null;
		}
	}

	public function clone():ToolImage
	{
		final image = fromRGBA(data.sub(0, data.length), width, height);
		image.premultiplied = premultiplied;
		image.format = format;
		return image;
	}

	/** The pixels of `rect` in RGBA32, ARGB32 or BGRA32 order **/
	public function getPixels(rect:Rectangle, format:PixelFormat = null):Bytes
	{
		final left = Std.int(rect.x), top = Std.int(rect.y);
		final w = Std.int(rect.width), h = Std.int(rect.height);
		final output = Bytes.alloc(w * h * 4);
		output.fill(0, output.length, 0);
		var position = 0;
		for (y in top...top + h)
		{
			for (x in left...left + w)
			{
				if (x < 0 || y < 0 || x >= width || y >= height)
				{
					position += 4;
					continue;
				}
				final index = (y * width + x) * 4;
				final r = data.get(index), g = data.get(index + 1), b = data.get(index + 2), a = data.get(index + 3);
				switch (format)
				{
					case ARGB32:
						output.set(position, a);
						output.set(position + 1, r);
						output.set(position + 2, g);
						output.set(position + 3, b);
					case BGRA32:
						output.set(position, b);
						output.set(position + 1, g);
						output.set(position + 2, r);
						output.set(position + 3, a);
					default:
						output.set(position, r);
						output.set(position + 1, g);
						output.set(position + 2, b);
						output.set(position + 3, a);
				}
				position += 4;
			}
		}
		return output;
	}

	/** Copies without blending, as Image.copyPixels does with no alpha image **/
	public function copyPixels(sourceImage:ToolImage, sourceRect:Rectangle, destPoint:Vector2):Void
	{
		final left = Std.int(sourceRect.x), top = Std.int(sourceRect.y);
		final dx = Std.int(destPoint.x), dy = Std.int(destPoint.y);
		for (y in 0...Std.int(sourceRect.height))
		{
			for (x in 0...Std.int(sourceRect.width))
			{
				final sx = left + x, sy = top + y, tx = dx + x, ty = dy + y;
				if (sx < 0 || sy < 0 || sx >= sourceImage.width || sy >= sourceImage.height || tx < 0 || ty < 0 || tx >= width || ty >= height)
					continue;
				data.blit((ty * width + tx) * 4, sourceImage.data, (sy * sourceImage.width + sx) * 4, 4);
			}
		}
	}

	/** PNG (8-bit RGBA, as Lime writes icons); other formats need the native encoder **/
	public function encode(format:ImageFileFormat = null, quality:Int = 90):Bytes
	{
		if (format != null && format != PNG) return null;
		final bgra = Bytes.alloc(data.length);
		var i = 0;
		while (i < data.length)
		{
			bgra.set(i, data.get(i + 2));
			bgra.set(i + 1, data.get(i + 1));
			bgra.set(i + 2, data.get(i));
			bgra.set(i + 3, data.get(i + 3));
			i += 4;
		}
		final output = new BytesOutput();
		new Writer(output).write(Tools.build32BGRA(width, height, bgra));
		return output.getBytes();
	}

	/** ImageDataUtil.resize without CFFI (Lime 8.4.0), which samples as Lime's native resize does **/
	public function resize(newWidth:Int, newHeight:Int):Void
	{
		if (width == newWidth && height == newHeight) return;
		final newData = Bytes.alloc(newWidth * newHeight * 4);
		newData.fill(0, newData.length, 0);
		if (newWidth > 0 && newHeight > 0 && width > 0 && height > 0)
		{
			final imageWidth = width, imageHeight = height;
			final uSpan = 2.0 * newWidth, vSpan = 2.0 * newHeight;
			for (y in 0...newHeight)
			{
				for (x in 0...newWidth)
				{
					var u = (2.0 * x + 1) * imageWidth - newWidth;
					var v = (2.0 * y + 1) * imageHeight - newHeight;
					if (u < 0) u = 0;
					if (v < 0) v = 0;
					final sourceX = Std.int(u / uSpan);
					final sourceY = Std.int(v / vSpan);
					final sourceIndex = (sourceY * imageWidth + sourceX) * 4;
					final sourceIndexX = (sourceX < imageWidth - 1) ? sourceIndex + 4 : sourceIndex;
					final sourceIndexY = (sourceY < imageHeight - 1) ? sourceIndex + (imageWidth * 4) : sourceIndex;
					final sourceIndexXY = (sourceIndexX != sourceIndex) ? sourceIndexY + 4 : sourceIndexY;
					final index = (y * newWidth + x) * 4;
					final uRatio = (u - sourceX * uSpan) / uSpan;
					final vRatio = (v - sourceY * vSpan) / vSpan;
					final uOpposite = 1 - uRatio, vOpposite = 1 - vRatio;
					for (c in 0...3)
						newData.set(index + c, Std.int(0.5 + (data.get(sourceIndex + c) * uOpposite + data.get(sourceIndexX + c) * uRatio) * vOpposite
							+ (data.get(sourceIndexY + c) * uOpposite + data.get(sourceIndexXY + c) * uRatio) * vRatio));
					newData.set(index + 3, (data.get(sourceIndexX + 3) == 0 || data.get(sourceIndexY + 3) == 0 || data.get(sourceIndexXY + 3) == 0)
						? 0 : data.get(sourceIndex + 3));
				}
			}
		}
		data = newData;
		width = newWidth;
		height = newHeight;
	}

	inline function get_buffer():ToolImage
		return this;

	inline function get_rect():Rectangle
		return new Rectangle(0, 0, width, height);
}
