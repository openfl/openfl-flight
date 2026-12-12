import lime.system.JNI;
#if target.threaded
import lime.system.JNI.JNISafety;
import lime.system.JNI.JNISafetyTools;
import sys.thread.Thread;
#end

class LimeJNIPortableProbe
{
	static function main():Void
	{
		#if harness_capture
		trace(harness.CaptureProvenance.requireReference());
		#end
		final receiver = {value: 11};
		final value:Int = JNI.callMember((object:Dynamic, add:Int) -> object.value + add, receiver, [7]);
		if (value != 18 || JNI.callStatic((a:Int, b:Int) -> a * b, [3, 7]) != 21)
			throw "The portable JNI invocation helpers changed their arguments.";
		if (JNI.getEnv() != null || JNI.createMemberMethod("java.lang.Object", "toString", "()Ljava/lang/String;") != null
			|| JNI.createStaticMethod("java.lang.Integer", "bitCount", "(I)I", true, true) != null)
			throw "The disabled JNI backend exposed a Java environment or method.";
		final member = JNI.createMemberField("java.lang.Object", "field", "I");
		final field = JNI.createStaticField("java.lang.Object", "field", "I");
		if (member.get(receiver) != null || member.set(receiver, 19) != 19 || field.get() != null || field.set(23) != 23)
			throw "The disabled JNI field adapters changed their values.";
		var ran = false;
		JNI.postUICallback(() -> ran = true);
		if (!ran) throw "The portable JNI UI callback did not run immediately.";
		#if target.threaded
		final mainThread = Thread.current();
		if (!JNISafetyTools.onMainThread()) throw "The main thread was not recognized.";
		haxe.MainLoop.runInMainThread(() -> {});
		final callback = new ThreadCallback(mainThread);
		Thread.create(() -> callback.run(42));
		final deadline = Sys.time() + 3;
		while (callback.value == 0 && Sys.time() < deadline)
		{
			mainThread.events.progress();
			mainThread.events.wait(0.02);
		}
		if (callback.value != 42) throw "The JNI callback did not reach the main thread.";
		#end
		#if (js && html5)
		js.Browser.document.body.dataset.flightApp = "pass";
		#else
		trace("PASS portable Lime JNI calls, disabled fields and main-thread callbacks");
		#end
	}
}

#if target.threaded
private class ThreadCallback implements JNISafety
{
	public var value(default, null) = 0;
	private final mainThread:Thread;

	public function new(mainThread:Thread) this.mainThread = mainThread;

	@:runOnMainThread
	public function run(value:Int):Void
	{
		if (!JNISafetyTools.onMainThread() || !(Thread.current() == mainThread))
			throw "The JNI callback ran on the wrong thread.";
		this.value = value;
	}
}
#end
