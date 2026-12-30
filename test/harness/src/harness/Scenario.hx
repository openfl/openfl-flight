package harness;

typedef Scenario = {
	var name:String;
	var run:Void->Dynamic;
	// A scenario that waits on real time (timers) in a browser, where nothing can be pumped synchronously: called with a
	// callback for its result, or an exception, in place of run when present
	@:optional var runAsync:(Dynamic->Void)->(Dynamic->Void)->Void;
	@:optional var blockedReason:String;
}
