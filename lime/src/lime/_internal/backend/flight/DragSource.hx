package lime._internal.backend.flight;

#if (lime >= "8.4.0-rc.1")
import lime.system.ClipboardFormat;

/**
	The data of a drag over a window, as the system lends it while the drag's event runs: what `DragData.hasFormat`
	and `getData` read on native targets, as Lime's native-desktop reads the drag's data object then.
**/
interface DragSource
{
	public function hasFormat(format:ClipboardFormat):Bool;
	public function getData(format:ClipboardFormat):Dynamic;
}
#end
