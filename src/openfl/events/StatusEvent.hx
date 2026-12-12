package openfl.events;

#if !flash
/** Reports the outcome of an asynchronous operation. **/
class StatusEvent extends Event
{
	public static inline var STATUS:EventType<StatusEvent> = "status";
	public var code:String;
	public var level:String;

	public function new(type:String, bubbles:Bool = false, cancelable:Bool = false, code:String = "", level:String = "")
	{
		super(type, bubbles, cancelable);
		this.code = code;
		this.level = level;
	}

	override public function clone():StatusEvent return new StatusEvent(type, bubbles, cancelable, code, level);

	override public function toString():String return formatToString("StatusEvent", "type", "bubbles", "cancelable", "eventPhase", "code", "level");
}
#else
typedef StatusEvent = flash.events.StatusEvent;
#end
