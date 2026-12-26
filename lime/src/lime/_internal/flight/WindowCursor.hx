package lime._internal.flight;

/** System cursor choices shared by standalone and borrowed windows. **/
@:noCompletion
enum abstract WindowCursor(String) to String
{
	var Auto = "auto";
	var Arrow = "default";
	var Hidden = "none";
	var Text = "text";
	var Wait = "wait";
	var Crosshair = "crosshair";
	var Progress = "progress";
	var WaitArrow = "wait-arrow";
	var ResizeNorthWestSouthEast = "nwse-resize";
	var ResizeNorthEastSouthWest = "nesw-resize";
	var ResizeHorizontal = "ew-resize";
	var ResizeVertical = "ns-resize";
	var Move = "move";
	var Pointer = "pointer";
	var NotAllowed = "not-allowed";
	var Custom = "custom";

	public inline function webStyle():String
	{
		return switch (cast this : WindowCursor)
		{
			case WaitArrow: Wait;
			case Custom: Auto;
			default: this;
		};
	}

	/** SDL system cursor IDs, also accepted by the native Winit binding. **/
	public inline function desktopStyle():Int
	{
		return switch (cast this : WindowCursor)
		{
			case Hidden: -1;
			case Text: 1;
			case Wait: 2;
			case Crosshair: 3;
			case Progress, WaitArrow: 4;
			case ResizeNorthWestSouthEast: 5;
			case ResizeNorthEastSouthWest: 6;
			case ResizeHorizontal: 7;
			case ResizeVertical: 8;
			case Move: 9;
			case NotAllowed: 10;
			case Pointer: 11;
			// The last cursor made from an image, where the window has one
			case Custom: 12;
			case Auto, Arrow: 0;
		};
	}
}
