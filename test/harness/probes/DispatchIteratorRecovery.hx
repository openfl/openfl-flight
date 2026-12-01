import openfl.events.Event;
import openfl.events.EventDispatcher;
class DispatchIteratorRecovery {
	static function main():Void {
		var dispatcher = new EventDispatcher();
		dispatcher.addEventListener("throw", function(_) throw "failure");
		for (i in 0...3) {
			try dispatcher.dispatchEvent(new Event("throw")) catch (_:Dynamic) {}
		}
		var iterators = @:privateAccess dispatcher.__iterators.get("throw");
		if (iterators.length != 1 || iterators[0].active || iterators[0].index != 0)
			throw "Throwing dispatch retained iterator state";
		Sys.println("PASS DispatchIteratorRecovery");
	}
}
