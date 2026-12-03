import openfl.events.Event;
import openfl.events.HTTPStatusEvent;
import openfl.events.IOErrorEvent;
import openfl.events.ProgressEvent;
import openfl.events.SecurityErrorEvent;
import openfl.net.URLLoader;
import openfl.net.URLRequest;
import openfl.net.URLStream;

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
			checkStream(base, complete);
		});
		loader.close();
		loader.close();
		if (opened != 0 || statuses != 0 || loader.data != null) throw "Closing an idle loader changed its state.";
		loader.load(new URLRequest(base + "/cancel"));
	}

	private static function checkStream(base:String, complete:Void->Void):Void
	{
		final stream = new URLStream();
		var replacement = false;
		var bodyRead = false;
		stream.addEventListener(IOErrorEvent.IO_ERROR, event -> throw event.text);
		stream.addEventListener(SecurityErrorEvent.SECURITY_ERROR, event -> throw event.text);
		stream.addEventListener(ProgressEvent.PROGRESS, event -> {
			if (!replacement)
			{
				if (event.bytesLoaded <= 0 || event.bytesLoaded >= event.bytesTotal || event.bytesTotal != 131072
					|| stream.bytesAvailable != 0)
					throw "URLStream exposed partial data before the body completed.";
				stream.close();
				stream.close();
				replacement = true;
				stream.load(new URLRequest(base + "/after-cancel"));
			}
			else if (event.bytesLoaded != 0 || event.bytesTotal != 0)
			{
				if (event.bytesTotal != 6 || stream.bytesAvailable != 0)
					throw "The cancelled stream leaked progress or readable data.";
			}
			else
			{
				if (bodyRead || stream.bytesAvailable != 6 || stream.readUTFBytes(6) != "reused")
					throw "The replacement stream body was unavailable at final progress.";
				bodyRead = true;
				stream.close();
			}
		});
		stream.addEventListener(Event.COMPLETE, _ -> {
			if (!bodyRead || stream.bytesAvailable != 0)
				throw "The stream did not complete with its final progress callback having closed it.";
			complete();
		});
		stream.load(new URLRequest(base + "/stream-cancel"));
	}
}
