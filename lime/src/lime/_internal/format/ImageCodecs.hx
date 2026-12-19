package lime._internal.format;

import haxe.io.Bytes;
import lime.graphics.Image;
import lime.graphics.ImageBuffer;
import lime.utils.UInt8Array;

/**
	What Lime's native PNG and JPEG decoders tell from an image's bytes besides its pixels, for lime-flight's
	decoders, which take the pixels from Flight: the format, whether the image is transparent and its size.
**/
@:noCompletion
class ImageCodecs
{
	public static function isPNG(bytes:Bytes):Bool
	{
		return bytes != null && bytes.length >= 8 && bytes.get(0) == 0x89 && bytes.get(1) == 0x50 && bytes.get(2) == 0x4E && bytes.get(3) == 0x47
			&& bytes.get(4) == 0x0D && bytes.get(5) == 0x0A && bytes.get(6) == 0x1A && bytes.get(7) == 0x0A;
	}

	public static function isJPEG(bytes:Bytes):Bool
	{
		return bytes != null && bytes.length >= 3 && bytes.get(0) == 0xFF && bytes.get(1) == 0xD8 && bytes.get(2) == 0xFF;
	}

	/**
		As Lime's native decoders: a PNG is transparent when its colour type has an alpha channel or it has a
		tRNS chunk (PNG §6.1, §11.3.2.1); a JPEG has no alpha. Other formats are transparent.
	**/
	public static function isTransparent(bytes:Bytes):Bool
	{
		if (isJPEG(bytes)) return false;
		if (!isPNG(bytes)) return true;
		if (bytes.length >= 26)
		{
			final colourType = bytes.get(25);
			if (colourType == 4 || colourType == 6) return true;
		}
		// tRNS comes before the first IDAT chunk
		var position = 8;
		while (position + 8 <= bytes.length)
		{
			final length = (bytes.get(position) << 24) | (bytes.get(position + 1) << 16) | (bytes.get(position + 2) << 8) | bytes.get(position + 3);
			final type = bytes.getString(position + 4, 4);
			if (type == "tRNS") return true;
			if (type == "IDAT" || type == "IEND" || length < 0) return false;
			position += 12 + length;
		}
		return false;
	}

	/**
		A JPEG with a marker segment that claims more bytes than are left, ended at that marker with an end of
		image, or null when there is no such segment. Lime's decoder (libjpeg-turbo) reads the end of the bytes as
		the end of the image, so the image before the marker decodes; Flight's decoder rejects the whole file.
	**/
	public static function endTruncatedJPEG(bytes:Bytes):Bytes
	{
		if (!isJPEG(bytes)) return null;
		var position = 2;
		while (position + 4 <= bytes.length)
		{
			if (bytes.get(position) != 0xFF) return null;
			final marker = bytes.get(position + 1);
			if (marker == 0xFF)
			{
				position++;
				continue;
			}
			if (marker == 0xD9) return null;
			if (marker == 0x01 || (marker >= 0xD0 && marker <= 0xD7))
			{
				position += 2;
				continue;
			}
			final length = (bytes.get(position + 2) << 8) | bytes.get(position + 3);
			if (position + 2 + length > bytes.length)
			{
				final ended = Bytes.alloc(position + 2);
				ended.blit(0, bytes, 0, position);
				ended.set(position, 0xFF);
				ended.set(position + 1, 0xD9);
				return ended;
			}
			position += 2 + length;
			if (marker == 0xDA)
			{
				// The entropy-coded scan runs to the next marker that is not a stuffed byte or a restart
				while (position + 1 < bytes.length
					&& !(bytes.get(position) == 0xFF && bytes.get(position + 1) != 0x00 && (bytes.get(position + 1) < 0xD0 || bytes.get(position + 1) > 0xD7)))
					position++;
			}
		}
		return null;
	}

	/** An image holding only the size of the decoded one, as Lime's decoders give when the data is not decoded. **/
	public static function header(width:Int, height:Int, transparent:Bool):Image
	{
		final buffer = new ImageBuffer(new UInt8Array(0), width, height);
		buffer.transparent = transparent;
		return new Image(buffer, 0, 0, width, height);
	}
}
