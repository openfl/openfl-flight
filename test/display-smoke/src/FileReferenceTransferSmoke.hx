import openfl.events.DataEvent;
import openfl.events.Event;
import openfl.events.HTTPStatusEvent;
import openfl.events.IOErrorEvent;
import openfl.events.ProgressEvent;
import openfl.net.FileReference;
import openfl.net.URLRequest;
import openfl.net.URLRequestMethod;
import openfl.net.URLVariables;
#if (js && flight_esm)
import flight.esm.Dialog;
import flight.esm.HostWeb;
import js.Browser;
import js.lib.Promise;
#else
import openfl.display._internal.FlightDesktopHost;
import openfl.display._internal.FlightDesktopHost.FlightDesktopBackend;
#end

class FileReferenceTransferSmoke
{
	static final SOURCE = "fixture bytes \u00e9";
	static final DOWNLOAD = "round-trip \u2713";
	static var done = false;

	static function main():Void
	{
		#if (js && flight_esm)
		final base = Browser.location.origin;
		final handle = Dialog.createFileDialogHandle("file", "source.bin", null, {
			readBinary: (?_) -> Promise.resolve(new js.lib.Uint8Array(haxe.io.Bytes.ofString(SOURCE).getData()))
		});
		HostWeb.webHostFileOpenDialog.open = _ -> Promise.resolve({outcome: "selected", handles: [handle]});
		Browser.document.addEventListener("click", event -> {
			final link:js.html.AnchorElement = cast event.target;
			if (link.download == "response.txt")
			{
				event.preventDefault();
				Browser.window.fetch(link.href).then(response -> response.text()).then(text -> {
					if (text != DOWNLOAD) throw 'Download returned $text';
					complete();
					return null;
				});
			}
		});
		#else
		final args = Sys.args();
		final base = args[0];
		final storage = args[1];
		final backend = Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND") == "sdl" ? FlightDesktopBackend.SDL : FlightDesktopBackend.WINIT;
		final host = new FlightDesktopHost("OpenFL FileReference smoke", 160, 100, true, storage, "filereference-smoke", backend);
		#end

		final file = new FileReference();
		var uploadCompleted = false;
		var status = 0;
		var progress = false;
		file.addEventListener(IOErrorEvent.IO_ERROR, event -> {throw event.text;});
		file.addEventListener(Event.CANCEL, _ -> {throw "The fixture cancelled the picker.";});
		file.addEventListener(HTTPStatusEvent.HTTP_RESPONSE_STATUS, event -> status = event.status);
		file.addEventListener(ProgressEvent.PROGRESS, event -> progress = event.bytesLoaded > 0);
		file.addEventListener(Event.COMPLETE, _ -> uploadCompleted = true);
		file.addEventListener(Event.SELECT, _ -> {
			if (file.name != "source.bin") throw 'Unexpected file selection ${file.name}';
			final request = new URLRequest(base + "/upload");
			request.method = URLRequestMethod.POST;
			request.data = new URLVariables("tag=with%20space");
			file.upload(request, "payload");
		});
		file.addEventListener(DataEvent.UPLOAD_COMPLETE_DATA, event -> {
			if (!uploadCompleted || status != 200 || !progress || event.data != "upload accepted")
				throw 'Unexpected upload events $uploadCompleted $status $progress ${event.data}';
			final downloaded = new FileReference();
			var opened = false;
			var progressed = false;
			downloaded.addEventListener(Event.OPEN, _ -> opened = true);
			downloaded.addEventListener(ProgressEvent.PROGRESS, event -> progressed = event.bytesLoaded > 0);
			downloaded.addEventListener(IOErrorEvent.IO_ERROR, event -> {throw event.text;});
			downloaded.addEventListener(Event.CANCEL, _ -> {throw "The fixture cancelled the save picker.";});
			downloaded.addEventListener(Event.COMPLETE, _ -> {
				if (!opened || !progressed) throw "Download missed its open or progress event.";
				#if !(js && flight_esm)
				final destination = haxe.io.Path.join([storage, "response.txt"]);
				if (downloaded.name != "response.txt" || sys.io.File.getContent(destination) != DOWNLOAD)
					throw "Download did not write the selected path.";
				complete();
				#end
			});
			downloaded.download(new URLRequest(base + "/download"), "response.txt");
		});
		if (!file.browse()) throw "The file picker was unavailable.";
		#if !(js && flight_esm)
		final deadline = Sys.time() + 8;
		try
		{
			while (!done && Sys.time() < deadline && host.pump()) Sys.sleep(0.01);
		}
		catch (error:Dynamic)
		{
			host.close();
			throw error;
		}
		host.close();
		if (!done) throw "The native file transfer timed out.";
		#end
	}

	static function complete():Void
	{
		done = true;
		#if (js && flight_esm)
		Browser.document.body.setAttribute("data-file-transfer", "pass");
		#else
		Sys.println("PASS FileReference browse, multipart upload, and download");
		#end
	}
}
