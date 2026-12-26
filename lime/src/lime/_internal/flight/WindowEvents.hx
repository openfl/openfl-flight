package lime._internal.flight;

/** Focus and close transitions shared by the facades of one window. **/
@:noCompletion
class WindowEvents
{
	public var focused(default, null) = false;
	public var closed(default, null) = false;

	private final focus = new HostSignal<Bool>();
	private final closing = new HostSignal<Bool>();

	public function new() {}

	public function subscribeFocus(listener:Bool->Void):Void->Void
	{
		checkOpen();
		return focus.subscribe(listener);
	}

	public function subscribeClose(listener:Void->Void):Void->Void
	{
		checkOpen();
		return closing.subscribe(_ -> listener());
	}

	public function updateFocus(value:Bool):Void
	{
		if (closed || focused == value) return;
		focused = value;
		focus.dispatch(value);
	}

	public function close():Void
	{
		if (closed) return;
		closed = true;
		var failure:haxe.Exception = null;
		if (focused)
		{
			focused = false;
			try focus.dispatch(false) catch (error:haxe.Exception) failure = error;
		}
		focus.clear();
		try closing.dispatch(true) catch (error:haxe.Exception)
		{
			if (failure == null) failure = error;
		}
		closing.clear();
		if (failure != null) throw failure;
	}

	public function checkOpen():Void
	{
		if (closed) throw new haxe.Exception("The Flight window is closed.");
	}
}
