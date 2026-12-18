package openfl.display._internal;

#if (openfl_flight_web || openfl_flight_native_host)
import openfl.display.BlendMode;
import openfl.display.Bitmap;
import openfl.display.DisplayObject;

@:noCompletion
@:access(openfl.display.DisplayObject)
class FlightBlendGroups
{
	public static function required(source:DisplayObject):Bool
	{
		if (backdropMode(source.blendMode) != null) return true;
		return switch (source.blendMode)
		{
			case ALPHA, ERASE: true;
			case LAYER: source.alpha < 1 || hasLayerMask(source);
			// A Bitmap draws through one node. Display containers and Graphics blend their rendered group.
			case ADD, MULTIPLY, SCREEN, SUBTRACT: !(source is Bitmap);
			default: false;
		};
	}

	public static function layerMask(mode:BlendMode):Bool return compositeOperator(mode) != null;

	public static function compositeOperator(mode:BlendMode):String
	{
		return switch (mode)
		{
			case ALPHA: "DestinationIn";
			case ERASE: "DestinationOut";
			default: null;
		};
	}

	private static function hasLayerMask(source:DisplayObject):Bool
	{
		if (source.__children == null) return false;
		for (child in source.__children)
			if (child.visible && !child.__isMask && (layerMask(child.blendMode) || (child.blendMode != BlendMode.LAYER && hasLayerMask(child)))) return true;
		return false;
	}

	public static function backdropMode(mode:BlendMode):String
	{
		return switch (mode)
		{
			case DARKEN: "Darken";
			case DIFFERENCE: "Difference";
			case HARDLIGHT: "HardLight";
			case INVERT: "openfl.Invert";
			case LIGHTEN: "Lighten";
			case OVERLAY: "Overlay";
			default: null;
		};
	}
}
#end
