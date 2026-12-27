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
		if (native != null && native.isAvailable()) buffer.shape(native, __featureRecords(features));
		#end
	}

	#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro)
	/**
		The features' tag, value, start and end, four integers each, as Lime 8.4 gives them to HarfBuzz: a tag
		is four characters padded with spaces (hb_tag_from_string), and a feature without a tag names none and
		is left out.
	**/
	@:noCompletion private static function __featureValues(features:Array<HBFeature>):Array<Int>
	{
		final values = [];
		if (features == null) return values;
		for (feature in features)
		{
			if (feature == null || feature.tag == null || feature.tag == "") continue;
			var tag = 0;
			for (i in 0...4)
			{
				final code = i < feature.tag.length ? StringTools.fastCodeAt(feature.tag, i) & 0xFF : " ".code;
				tag = (tag << 8) | code;
			}
			values.push(tag);
			values.push(feature.value);
			values.push(feature.start);
			values.push(feature.end);
		}
		return values;
	}

	/** The same values as the 32-bit records lime-flight's HarfBuzz binding reads, or null for none **/
	@:noCompletion private static function __featureRecords(features:Array<HBFeature>):haxe.io.Bytes
	{
		final values = __featureValues(features);
		if (values.length == 0) return null;
		final records = new haxe.io.BytesBuffer();
		for (value in values) records.addInt32(value);
		return records.getBytes();
	}
	#end
}
#end
