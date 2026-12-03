import openfl.events.Event;
import openfl.events.HTTPStatusEvent;
import openfl.events.IOErrorEvent;
import openfl.events.ProgressEvent;
import openfl.events.SecurityErrorEvent;
import openfl.net.URLLoader;
import openfl.net.URLRequest;

class URLLoaderCancellationProbe
{
	#if js
	static function main():Void
	{
		check(js.Browser.window.location.origin, () -> js.Browser.document.body.setAttribute("data-url-loader-cancel", "pass"));
	}
	#end

	public static function check(base:String, complete:Void->Void):Void
	{
		final loader = new URLLoader();
		var replacement = false;
		var opened = 0;
		var statuses = 0;
		var finished = false;
		loader.addEventListener(Event.OPEN, _ -> opened++);
		loader.addEventListener(IOErrorEvent.IO_ERROR, event -> throw event.text);
		loader.addEventListener(SecurityErrorEvent.SECURITY_ERROR, event -> throw event.text);
		loader.addEventListener(HTTPStatusEvent.HTTP_RESPONSE_STATUS, event -> {
			if (!replacement || event.responseURL != base + "/after-cancel") throw "The cancelled response emitted status.";
			statuses++;
		});
		loader.addEventListener(ProgressEvent.PROGRESS, event -> {
			if (replacement)
			{
				if (event.bytesTotal != 6) throw "A cancelled download emitted another progress event.";
				return;
			}
			if (event.bytesLoaded <= 0 || event.bytesLoaded >= event.bytesTotal || event.bytesTotal != 131072)
				throw "The first response did not pause with a partially downloaded body.";
			loader.close();
			loader.close();
			replacement = true;
			loader.load(new URLRequest(base + "/after-cancel"));
		});
		loader.addEventListener(Event.COMPLETE, _ -> {
			if (finished || !replacement || opened != 2 || statuses != 1 || loader.data != "reused")
				throw "A cancelled or duplicate response completed after the loader was reused.";
			finished = true;
			loader.close();
			if (loader.data != "reused") throw "Closing a completed load cleared its response.";
			complete();
		});
		loader.close();
		loader.close();
		if (opened != 0 || statuses != 0 || loader.data != null) throw "Closing an idle loader changed its state.";
		loader.load(new URLRequest(base + "/cancel"));
	}
}
