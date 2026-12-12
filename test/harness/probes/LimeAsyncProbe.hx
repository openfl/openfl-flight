import lime.app.Event;
import lime.app.Future;
import lime.app.Promise;

class LimeAsyncProbe
{
	static function main():Void
	{
		final event = new Event<Int->Void>();
		final dispatched = [];
		final low = (value:Int) -> {
			dispatched.push(value);
		};
		final high = (value:Int) -> {
			dispatched.push(value * 10);
			event.cancel();
		};
		event.add(low);
		event.add(high, true, 1);
		event.dispatch(1);
		require(event.canceled && !event.has(high) && dispatched.join(",") == "10", "priority, once and cancellation");
		event.dispatch(2);
		require(!event.canceled && dispatched.join(",") == "10,2", "cancellation resets on dispatch");
		event.remove(low);
		event.add(low);
		event.removeAll();
		require(!event.has(low), "listener removal");

		final source = new Promise<Int>();
		final target = new Promise<Int>();
		final result = target.completeWith(source.future).future;
		final transformed = result.then(value -> Future.withValue(value * 2));
		var progress = "";
		result.onProgress((loaded, total) -> progress = '$loaded/$total');
		require(result.ready(0) == result && result.result(0) == null, "pending future");
		source.progress(2, 5);
		require(progress == "2/5", "promise forwarding");
		source.complete(21);
		require(target.isComplete && !target.isError && result.value == 21 && transformed.result() == 42, "completion and chaining");

		#if lime_flight
		final complete = new Event<String->Void>();
		final error = new Event<Dynamic->Void>();
		final ongoing = new Event<Int->Int->Void>();
		final listening = Future.ofEvents(complete, error, ongoing);
		var failure:Dynamic = null;
		listening.onError(value -> failure = value);
		error.dispatch("failed");
		require(listening.isError && !listening.isComplete && listening.error == "failed" && failure == "failed", "event failure");
		final completed = Future.ofEvents(complete);
		complete.dispatch("done");
		require(completed.isComplete && completed.result() == "done", "concrete completion event");
		#end
		require(Future.withError("expected").result() == null, "failed future has no result");
		require(new Future<Int>(() -> 12).result() == 12, "synchronous work");
		#if js
		js.Browser.document.body.dataset.flightApp = "pass";
		#else
		trace("PASS Lime typed events, futures and promises");
		#end
	}

	private static function require(value:Bool, label:String):Void
	{
		if (!value) throw 'Lime async probe failed at $label';
	}
}
