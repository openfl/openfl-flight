package lime.ui;

enum MouseCursor
{
	ARROW;
	CROSSHAIR;
	DEFAULT;
	MOVE;
	#if (lime >= "8.4.0-rc.1")
	/**
		A circle with a line through it: what is under the pointer can't be
		done or dropped here.
	**/
	NOT_ALLOWED;
	#end
	POINTER;
	RESIZE_NESW;
	RESIZE_NS;
	RESIZE_NWSE;
	RESIZE_WE;
	TEXT;
	WAIT;
	WAIT_ARROW;
	CUSTOM;
}
