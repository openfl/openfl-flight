package lime.text.harfbuzz;

#if (!lime_doc_gen || lime_harfbuzz)
class HB
{
	public static function shape(font:HBFont, buffer:HBBuffer, features:Array<HBFeature> = null):Void
	{
		#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro)
		final native = font.nativeFont();
		if (native != null && native.isAvailable()) buffer.shape(native);
		#end
	}
}
#end
