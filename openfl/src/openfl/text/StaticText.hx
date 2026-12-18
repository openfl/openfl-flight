package openfl.text;

#if !flash
#if !openfl_flight_native_host
#if (js && flight_esm)
import flight.esm.Text as FlightText;
import flight.esm.types.text.Types.TextLabel as FlightTextLabel;
#else
import flight.Text as FlightText;
import flight.types.TextLabel as FlightTextLabel;
#end
#end
import openfl.display.DisplayObject;
import openfl.display.Graphics;

/**
	This class represents StaticText objects on the display list. You cannot
	create a StaticText object using Haxe code. Only the authoring tool can
	create a StaticText object. An attempt to create a new StaticText object
	generates an `ArgumentError`.
	To create a reference to an existing static text field in Haxe code,
	you can iterate over the items in the display list. For example, the
	following snippet checks to see if the display list contains a static text
	field and assigns the field to a variable:

	```haxe
	for (i in 0...numChildren) {
		var displayitem = getChildAt(i);
		if ((displayitem is StaticText)) {
			trace("a static text field is item " + i + " on the display list");
			var myFieldLabel:StaticText = cast displayitem;
			trace("and contains the text: " + myFieldLabel.text);
		}
	}
	```

	@see [Working with static text](https://books.openfl.org/openfl-developers-guide/using-the-textfield-class/working-with-static-text.html)
	@see `openfl.text.TextField`
**/
#if !openfl_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
@:access(openfl.display.DisplayObject)
@:access(openfl.display.Graphics)
class StaticText extends DisplayObject
{
	/**
		Returns the current text of the static text field. The authoring tool
		may export multiple text field objects comprising the complete text.
		For example, for vertical text, the authoring tool will create one
		text field per character.
	**/
	public var text(default, null):String;

	#if !openfl_flight_native_host
	@:noCompletion private var __flightText:FlightTextLabel;
	#end

	@:noCompletion private function new()
	{
		super();
		#if !openfl_flight_native_host
		__flightText = FlightText.createTextLabel();
		__flightNode = __flightText;
		__syncFlightNode();
		#end
		__graphics = new Graphics(this);
	}

	@:noCompletion private function __setText(value:String):Void
	{
		text = value;
		#if !openfl_flight_native_host
		FlightText.setTextLabelString(__flightText, value == null ? "" : value);
		#end
	}
}
#else
typedef StaticText = flash.text.StaticText;
typedef StaticText2 = flash.text.StaticText.StaticText2;
#end
