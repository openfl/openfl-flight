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
import openfl.events.FileListEvent;
import openfl.filesystem.File;
import openfl.net.FileFilter;
import openfl.net.FileReferenceList;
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
		final list = new FileReferenceList();
		if (list.browse() || list.fileList.length != 0 || new FileReference().browse())
			throw "A file browse succeeded without a desktop host.";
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
		#if (js && flight_esm)
		if (!file.browse()) throw "The file picker was unavailable.";
		#else
		var selectionError = "";
		final onSelectionError = function(event:IOErrorEvent):Void selectionError = event.text;
		list.addEventListener(IOErrorEvent.IO_ERROR, onSelectionError);
		@:privateAccess list.__selectNativePaths([haxe.io.Path.join([storage, "source.bin"]), haxe.io.Path.join([storage, "missing.bin"])]);
		list.removeEventListener(IOErrorEvent.IO_ERROR, onSelectionError);
		if (selectionError == "" || list.fileList.length != 0) throw "The failed list selection exposed partial files.";
		list.addEventListener(IOErrorEvent.IO_ERROR, event -> {throw event.text;});
		list.addEventListener(Event.CANCEL, _ -> {throw "The fixture cancelled the multi-file picker.";});
		list.addEventListener(Event.SELECT, _ -> {
			final selected = list.fileList;
			if (selected.length != 2 || selected[0].name != "source.bin" || selected[1].name != "second.txt"
				|| selected[0].size != haxe.io.Bytes.ofString(SOURCE).length || selected[1].size != 6
				|| selected[1].type != ".txt" || selected[0].creationDate == null || selected[1].modificationDate == null)
			{
				final details = [for (item in selected) {name: item.name, size: item.size, type: item.type, created: item.creationDate, modified: item.modificationDate}];
				throw 'Unexpected file list: $details';
			}
			selected[1].load();
			if (selected[1].data == null || selected[1].data.readUTFBytes(6) != "second")
				throw "The second FileReference could not load its own file.";
			if (!file.browse()) throw "The file picker was unavailable.";
		});
		verifyFileDialogs(storage, () -> {
			if (!list.browse()) throw "The multi-file picker was unavailable.";
		});
		final deadline = Sys.time() + 8;
		try
		{
			while (!done && Sys.time() < deadline && host.pump(true)) Sys.sleep(0.01);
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

	#if !(js && flight_esm)
	private static function verifyFileDialogs(storage:String, complete:Void->Void):Void
	{
		final initialFile = haxe.io.Path.join([storage, "source.bin"]);
		final directory = new File(initialFile);
		final save = new File(haxe.io.Path.join([storage, "suggested.txt"]));
		final open = new File(storage);
		for (dialog in [directory, save, open])
		{
			dialog.addEventListener(IOErrorEvent.IO_ERROR, event -> throw event.text);
			dialog.addEventListener(Event.CANCEL, _ -> throw "The configured file picker canceled.");
		}
		directory.addEventListener(Event.SELECT, _ -> {
			if (directory.nativePath != storage || !directory.isDirectory) throw "The wrong folder was selected.";
			save.browseForSave("Save document");
		});
		save.addEventListener(Event.SELECT, _ -> {
			if (save.name != "response.txt") throw "The wrong save path was selected.";
			open.browseForOpenMultiple("Choose documents", [new FileFilter("Document files", "*.txt;*.bin")]);
		});
		open.addEventListener(FileListEvent.SELECT_MULTIPLE, event -> {
			if (open.nativePath != storage || event.files.length != 2
				|| event.files[0].nativePath != initialFile || event.files[1].name != "second.txt")
				throw "The configured multi-file picker selected unexpected paths.";
			complete();
		});
		directory.browseForDirectory("Choose a folder");
	}
	#end

	static function complete():Void
	{
		done = true;
		#if (js && flight_esm)
		Browser.document.body.setAttribute("data-file-transfer", "pass");
		#else
		Sys.println("PASS FileReference and FileReferenceList browse, multipart upload, and download");
		#end
	}
}
