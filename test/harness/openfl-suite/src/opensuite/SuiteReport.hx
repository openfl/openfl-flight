package opensuite;

import utest.Runner;

private typedef SuiteCase = {
	id:String,
	status:String,
	assertions:Int,
	details:Array<String>
};

class SuiteReport
{
	public static function observe(runner:Runner):Void
	{
		final results = new Array<SuiteCase>();
		runner.onProgress.add(progress -> {
			final result = progress.result;
			final id = (result.pack == "" ? "" : result.pack + ".") + result.cls + "." + result.method;
			final details = [];
			var assertions = 0;
			var failed = false;
			var ignored = false;
			for (assertion in result.assertations)
			{
				switch (assertion)
				{
					case Success(_): assertions++;
					case Ignore(reason): ignored = true; details.push(reason);
					case Warning(message): details.push(message);
					case Failure(message, _): failed = true; details.push(message);
					case Error(error, _) | SetupError(error, _) | TeardownError(error, _) | AsyncError(error, _):
						failed = true;
						details.push(Std.string(error));
					case TimeoutError(missed, _): failed = true; details.push('Timed out with $missed unfinished callbacks');
				}
			}
			final status = failed ? "fail" : ignored ? "skip" : assertions == 0 ? "no assertions" : "pass";
			results.push({id: id, status: status, assertions: assertions, details: details});
		});
		runner.onComplete.add(_ -> {
			final json = haxe.Json.stringify(results);
			#if sys
			Sys.println("OPENFL_SUITE_RESULT " + json);
			#elseif js
			js.Browser.document.body.dataset.openflSuite = json;
			#end
		});
	}
}
