import openfl.Lib;

class LibTimerProbe
{
	static function main():Void
	{
		final start = Lib.getTimer();
		haxe.Timer.delay(() -> {
			final elapsed = Lib.getTimer() - start;
			if (elapsed < 10) throw 'OpenFL timer advanced by only $elapsed ms.';
			trace("PASS OpenFL runtime timer");
		}, 30);
	}
}
