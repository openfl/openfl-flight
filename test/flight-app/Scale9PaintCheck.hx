import openfl.display.DisplayObject;
import openfl.display.DisplayObjectContainer;
import openfl.display.Shape;
import openfl.display.Sprite;

/** Asserts, for every scale9 shape on the native host, that Flight's nine-slice explanation reports every paint
	mapped and that the mapping keeps every geometry command, triangle command and shader quad. **/
class Scale9PaintCheck
{
	public static function requireComplete(root:DisplayObject):Void
	{
		#if (openfl_flight_native_host && openfl_flight_desktop_scale9_explain)
		if (!complete(root)) throw "The scale9 mapping left paint unmapped or lost geometry";
		#end
	}

	#if (openfl_flight_native_host && openfl_flight_desktop_scale9_explain)
	@:access(openfl.display.Graphics)
	private static function complete(object:DisplayObject):Bool
	{
		final graphics = object is Shape ? (cast object : Shape).graphics : object is Sprite ? (cast object : Sprite).graphics : null;
		if (graphics != null && !graphics.__explainScale9()) return false;
		if (object is DisplayObjectContainer)
		{
			final container:DisplayObjectContainer = cast object;
			for (index in 0...container.numChildren)
				if (!complete(container.getChildAt(index))) return false;
		}
		return true;
	}
	#end
}
