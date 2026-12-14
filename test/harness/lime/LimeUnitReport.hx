import haxe.Json;
import utest.Assertation;
import utest.Runner;
import utest.TestResult;

class LimeUnitReport
{
	static inline final prefix = "LIME_UNIT ";

	public static function attach(runner:Runner):Void
	{
		if (TestChild.isChild()) return;
		runner.onProgress.add(progress -> report(progress.result));
		runner.onComplete.add(_ -> write({complete: true}));
	}

	static function report(result:TestResult):Void
	{
		final name = result.pack == "" ? result.cls : result.pack + "." + result.cls;
		final failures = [];
		final skips = [];
		var assertions = 0;
		for (assertion in result.assertations)
		{
			switch (assertion)
			{
				case Success(_): assertions++;
				case Ignore(reason) | Warning(reason): skips.push(reason);
				case Failure(message, pos): failures.push('${pos.fileName}:${pos.lineNumber}: $message');
				case Error(error, _) | SetupError(error, _) | TeardownError(error, _) | AsyncError(error, _):
					failures.push(Std.string(error));
				case TimeoutError(missed, _): failures.push('Timed out waiting for $missed async calls');
			}
		}
		if (assertions == 0 && failures.length == 0 && skips.length == 0) skips.push("No assertions were reported");
		final state = failures.length > 0 ? "fail" : skips.length > 0 ? "skip" : "pass";
		write({id: name + "." + result.method, state: state, detail: failures.concat(skips)});
	}

	static function write(value:Dynamic):Void
	{
		final text = prefix + Json.stringify(value);
		#if sys
		Sys.println(text);
		Sys.stdout().flush();
		#elseif (js && html5)
		js.Browser.console.log(text);
		#end
	}
}
