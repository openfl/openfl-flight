package lime.text.harfbuzz;

#if (!lime_doc_gen || lime_harfbuzz)
class HB
{
	/**
		Shapes the buffer's text with the font, applying `features` over it,
		where a feature with no tag is left out.
	**/
	public static function shape(font:HBFont, buffer:HBBuffer, features:Array<HBFeature> = null):Void
	{
		#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro)
		// HBFTFont is null for a Font without data
		if (font == null || buffer == null) return;
		final native = font.nativeFont();
		if (native != null && native.isAvailable()) buffer.shape(native, #if (lime >= "8.4.0") __featureValues(features) #else null #end);
		#end
	}

	#if (lime >= "8.4.0" && lime_cffi && lime_harfbuzz && (hl || cpp) && !macro)
	/**
		The features as HarfBuzz's feature records, the tag, value, start and end
		of each as 32-bit integers, as Lime 8.4 gives them, or null for none.
	**/
	@:noCompletion private static function __featureValues(features:Array<HBFeature>):haxe.io.Bytes
	{
		if (features == null) return null;
		final records = new haxe.io.BytesBuffer();
		var count = 0;
		for (feature in features)
		{
			if (feature == null || feature.tag == null || feature.tag == "") continue;
			// As hb_tag_from_string: four characters, padded with spaces
			var tag = 0;
			for (i in 0...4)
			{
				final code = i < feature.tag.length ? StringTools.fastCodeAt(feature.tag, i) & 0xFF : " ".code;
				tag = (tag << 8) | code;
			}
			records.addInt32(tag);
			records.addInt32(feature.value);
			records.addInt32(feature.start);
			records.addInt32(feature.end);
			count++;
		}
		return count == 0 ? null : records.getBytes();
	}
	#end
}
#end
