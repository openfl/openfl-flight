package openfl.text._internal;

#if !flash
import openfl.text.TextField;
import openfl.text.TextFieldType;

/**
	The part of OpenFL 9.5.2's internal text engine that code outside a
	TextField uses: the `restrict` filter applied to input. Flight lays out
	and edits the text, so this engine owns an input TextField and filters
	with the same Flight path that TextField applies to typed and pasted text.
**/
@:noCompletion
@:access(openfl.text.TextField)
class TextEngine
{
	public var restrict(get, set):String;

	@:noCompletion private var __field:TextField;

	public function new(textField:TextField)
	{
		__field = new TextField();
		__field.type = TextFieldType.INPUT;
		if (textField != null) __field.restrict = textField.restrict;
	}

	public function restrictText(value:String):String
	{
		return __field.__restrictText(value);
	}

	@:noCompletion private function get_restrict():String
	{
		return __field.restrict;
	}

	@:noCompletion private function set_restrict(value:String):String
	{
		return __field.restrict = value;
	}
}
#end
