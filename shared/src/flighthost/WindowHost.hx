package flighthost;

typedef WindowMetrics =
{
	final width:Int;
	final height:Int;
	final scale:Float;
}

typedef WindowOperations =
{
	final measure:Void->WindowMetrics;
	final context:Void->RenderContext;
	final resize:(Int, Int)->Void;
	final close:Void->Void;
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

	public function new(events:WindowEvents, operations:WindowOperations)
	{
		this.events = events;
		this.operations = operations;
		events.subscribeClose(() -> {
			resized.clear();
			update.clear();
		});
	}
}
