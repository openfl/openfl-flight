package lime._internal.backend.native;

#if ((hl || cpp) && !macro && (lime >= "8.4.0-rc.1"))
import lime.app.Promise;
import lime.ui.DropAction;

/**
	The part of Lime 8.4's native window backend that drags out of a window keep, internal: the drags that end after
	`Window.doDragDrop` returns, by the ID their complete event carries, as `NativeApplication.handleDragEvent` reads
	them, and as Lime's own DragDropTest fills them. A window's other backend calls are `Window`'s own on Flight.
**/
@:noCompletion
class NativeWindow
{
	// Drags out that end after doDragDrop returns, as on macOS and X11, by ID
	private static var dragPromises:Map<Int, Promise<DropAction>> = new Map();
	private static var nextDragID:Int = 1;
}
#end
