package lime._internal.flight;

/** A main-thread signal with an independent release function for each subscription. **/
@:noCompletion
class HostSignal<T>
{
	private final subscriptions:Array<{listener:T->Void, active:Bool}> = [];

	public function new() {}

	public function subscribe(listener:T->Void):Void->Void
	{
		final subscription = {listener: listener, active: true};
		subscriptions.push(subscription);
		return () -> {
			if (!subscription.active) return;
			subscription.active = false;
			subscriptions.remove(subscription);
		};
	}

	public function isEmpty():Bool return subscriptions.length == 0;

	public function dispatch(value:T):Void
	{
		// Subscribers added during delivery start on the next record.
		var failure:haxe.Exception = null;
		for (subscription in subscriptions.copy())
		{
			if (!subscription.active) continue;
			try subscription.listener(value) catch (error:haxe.Exception)
			{
				if (failure == null) failure = error;
			}
		}
		if (failure != null) throw failure;
	}

	public function clear():Void
	{
		for (subscription in subscriptions) subscription.active = false;
		subscriptions.resize(0);
	}
}
