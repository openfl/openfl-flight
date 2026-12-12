import lime.utils.ObjectPool;

class LimeObjectPoolProbe
{
	static function main():Void
	{
		var created = 0;
		var cleaned = 0;
		final pool = new ObjectPool<PoolValue>(() -> new PoolValue(++created), value -> {
			++cleaned;
			++value.cleans;
		}, 3);
		check(pool, 0, 3, "constructor preallocation");

		#if lime
		final openflPool = new openfl.utils.ObjectPool<PoolValue>();
		final poolClass = Type.getClassName(Type.getClass(openflPool));
		require(StringTools.startsWith(poolClass, "lime.utils.ObjectPool"), "OpenFL pool uses the Lime implementation");
		#if js
		require(poolClass == Type.getClassName(Type.getClass(pool)), "OpenFL pool shares the Lime constructor");
		#end
		#end

		final first = pool.get();
		final second = pool.get();
		final third = pool.get();
		require(first.id == 1 && second.id == 2 && third.id == 3, "initial retrieval order");
		require(pool.get() == null, "capacity");
		check(pool, 3, 0, "all active");
		pool.remove(second);
		pool.release(first);
		check(pool, 1, 1, "release and removal");
		require(pool.get() == first && first.cleans == 1, "reuse and cleaning");
		pool.size = 1;
		pool.release(first);
		check(pool, 1, 0, "release above capacity");
		pool.release(third);
		check(pool, 0, 1, "retain up to capacity");
		pool.add(third);
		require(cleaned == 2, "duplicate add does not clean again");

		pool.size = null;
		pool.add(second);
		check(pool, 0, 2, "unbounded add after removal");
		pool.size = 1;
		check(pool, 0, 1, "shrink removes inactive member");
		require(pool.get() == second && second.cleans == 1, "shrink keeps the other member");
		pool.clear();
		check(pool, 0, 0, "clear resets membership");
		require(pool.size == 1 && pool.get().id == 4, "clear retains capacity");

		#if js
		js.Browser.document.body.dataset.flightApp = "pass";
		#else
		trace("PASS Lime ObjectPool allocation, resizing and reuse");
		#end
	}

	private static function check(pool:ObjectPool<PoolValue>, active:Int, inactive:Int, label:String):Void
	{
		require(pool.activeObjects == active && pool.inactiveObjects == inactive, label);
	}

	private static function require(value:Bool, label:String):Void
	{
		if (!value) throw 'Lime ObjectPool probe failed at $label';
	}
}

private class PoolValue
{
	public final id:Int;
	public var cleans = 0;
	public function new(id:Int) this.id = id;
}
