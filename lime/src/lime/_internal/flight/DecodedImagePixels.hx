package lime._internal.flight;

/** Owned, straight RGBA pixels from an image decoder. **/
@:noCompletion
typedef DecodedImagePixels =
{
	final width:Int;
	final height:Int;
	final pixels:haxe.io.Bytes;
}
