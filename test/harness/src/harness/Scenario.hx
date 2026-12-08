package harness;

typedef Scenario = {
	var name:String;
	var run:Void->Dynamic;
	@:optional var blockedReason:String;
}
