package hxtelemetry;

/** Records the calls to the optional profiler for the Stage smoke. **/
class HxTelemetry
{
	public static final calls:Array<String> = [];

	public function new(config:Config)
	{
		final activities = [for (activity in config.activity_descriptors) '${activity.name}/${activity.description}/${activity.color}'];
		calls.push('config ${config.app_name}, ${config.allocations}, ${config.host}, ${activities.join(", ")}');
	}

	public function advance_frame():Void calls.push("advance");
	public function start_timing(name:String):Void calls.push('start $name');
	public function end_timing(name:String):Void calls.push('end $name');
	public function rewind_stack(stack:String):Void calls.push('rewind $stack');

	public function unwind_stack():String
	{
		calls.push("unwind");
		return "stack marker";
	}
}

class Config
{
	public var allocations:Bool;
	public var host:String;
	public var app_name:String;
	public var activity_descriptors:Array<{name:String, description:String, color:Int}>;

	public function new() {}
}
