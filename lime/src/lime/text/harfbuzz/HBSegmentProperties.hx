package lime.text.harfbuzz;

#if (!lime_doc_gen || lime_harfbuzz)
/**
	A buffer's direction, script and language together, as
	`HBBuffer.segmentProperties` reads and sets them. A new one has HarfBuzz's
	defaults: no direction, script or language.
**/
class HBSegmentProperties
{
	@:noCompletion private var __direction:HBDirection = INVALID;
	@:noCompletion private var __script:HBScript = INVALID;
	@:noCompletion private var __language:HBLanguage = null;

	public function new() {}
}
#end
