package openfl.net._internal;

#if openfl_flight_desktop_video
import haxe.io.Bytes;
import haxe.io.BytesInput;
import haxe.zip.InflateImpl;
import openfl.display.BitmapData;
import openfl.utils.ByteArray;

/** Decodes FLV ScreenVideo blocks into a Flight bitmap. **/
@:access(openfl.display.BitmapData)
@:noCompletion
class RtmpScreenVideo
{
	public var frame(default, null):BitmapData;
	public var revision(default, null) = 0;

	private var pixels:Bytes;

	public function new() {}

	public function append(packet:ByteArray):Void
	{
		if (packet.length < 5 || (packet[0] & 15) != 3) return;
		final keyframe = packet[0] >> 4 == 1;
		packet.position = 1;
		final horizontal = packet.readUnsignedShort();
		final vertical = packet.readUnsignedShort();
		final width = horizontal & 0xfff;
		final height = vertical & 0xfff;
		final blockWidth = ((horizontal >> 12) + 1) * 16;
		final blockHeight = ((vertical >> 12) + 1) * 16;
		if (width == 0 || height == 0 || width * height > 4096 * 2160) throw "Invalid RTMP ScreenVideo dimensions.";
		if (frame == null || width != frame.width || height != frame.height)
		{
			if (!keyframe) return;
			frame?.dispose();
			frame = new BitmapData(width, height, false, 0xff000000);
			pixels = Bytes.alloc(width * height * 4);
		}

		final inflated = Bytes.alloc(blockWidth * blockHeight * 3 + 1);
		var bottom = 0;
		while (bottom < height)
		{
			final blockRows = Std.int(Math.min(blockHeight, height - bottom));
			var left = 0;
			while (left < width)
			{
				final columns = Std.int(Math.min(blockWidth, width - left));
				final length = packet.readUnsignedShort();
				if (length != 0)
				{
					final compressed = new ByteArray();
					packet.readBytes(compressed, 0, length);
					inflate(compressed, inflated, columns * blockRows * 3);
					var input = 0;
					for (row in 0...blockRows)
					{
						var output = ((height - 1 - bottom - row) * width + left) * 4;
						for (_ in 0...columns)
						{
							pixels.set(output++, inflated.get(input + 2));
							pixels.set(output++, inflated.get(input + 1));
							pixels.set(output++, inflated.get(input));
							pixels.set(output++, 255);
							input += 3;
						}
					}
				}
				else if (keyframe) throw "Incomplete RTMP ScreenVideo keyframe.";
				left += columns;
			}
			bottom += blockRows;
		}
		if (packet.bytesAvailable != 0) throw "Unexpected data after an RTMP ScreenVideo frame.";
		final region = flight.Bitmap.createBitmapRegion(frame.__bitmap, 0, 0, width, height);
		final data = pixels.getData();
		#if hl
		flight.Bitmap.writeBitmapPixels(region, data.bytes, pixels.length);
		#else
		final pointer:cpp.Star<cpp.UInt8> = cast cpp.Pointer.arrayElem(data, 0).ptr;
		flight._cpp._fn.Bitmap.writeBitmapPixels(region, pointer, pixels.length);
		#end
		flight.Bitmap.freeBitmapRegion(region);
		revision++;
	}

	public function close():Void
	{
		frame?.dispose();
		frame = null;
		pixels = null;
	}

	private static function inflate(compressed:Bytes, output:Bytes, size:Int):Void
	{
		final input = new BytesInput(compressed);
		final decoder = new InflateImpl(input);
		final written = decoder.readBytes(output, 0, size + 1);
		if (written != size || input.position != compressed.length)
			throw "Invalid RTMP ScreenVideo compressed block.";
	}
}
#end
