package lime._internal.backend.flight;

import lime._internal.flight.WindowHost.WindowHostAttributes;
import lime.ui.WindowAttributes;

/**
	The window host's attributes, taken field by field from Lime's. Lime's `WindowAttributes` has
	other fields in its 8.3.2 and 8.4 shapes, and on HashLink passing it as the host's type loses
	fields the two do not share in the same layout (8.3.2's had `resizable` read as null).
**/
@:noCompletion class LimeWindowAttributes
{
	public static function host(attributes:WindowAttributes):WindowHostAttributes
	{
		return {
			parameters: attributes.parameters,
			element: attributes.element,
			borderless: attributes.borderless,
			resizable: attributes.resizable,
			alwaysOnTop: attributes.alwaysOnTop,
			#if (lime >= "8.4.0-rc.1")
			appearance: attributes.appearance
			#end
		};
	}
}
