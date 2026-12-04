package flighthost;

typedef WindowMetrics =
{
	final width:Int;
	final height:Int;
	final scale:Float;
}

typedef WindowKey =
{
	final down:Bool;
	final code:KeyCode;
	final modifier:KeyModifier;
}

typedef WindowOperations =
{
	final measure:Void->WindowMetrics;
	final context:Void->RenderContext;
	final resize:(Int, Int)->Void;
	final close:Void->Void;
	final textInputEnabled:Void->Bool;
	final setTextInputEnabled:Bool->Bool;
	@:optional final setTextInputRect:TextInputRectangle->Void;
	final exitCode:Void->Int;
}

/** Operations and events for one already-created Flight window. **/
@:noCompletion
class WindowHost
{
	public final operations:WindowOperations;
	public final events:WindowEvents;
	public final resized = new HostSignal<WindowMetrics>();
	public final update = new HostSignal<Int>();
	public final keyboard = new HostSignal<WindowKey>();
	public final textInput = new HostSignal<String>();

	public function new(events:WindowEvents, operations:WindowOperations)
	{
		this.events = events;
		this.operations = operations;
		events.subscribeClose(() -> {
			resized.clear();
			update.clear();
			keyboard.clear();
			textInput.clear();
		});
	}
}
