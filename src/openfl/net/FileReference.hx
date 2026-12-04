package openfl.net;

#if !flash
#if (js && flight_esm)
import flight.esm.Dialog as FlightDialog;
import flight.esm.Filesystem as FlightFileSystem;
import flight.esm.HostWeb as FlightHostWeb;
import flight.esm.types.dialog_contract.Types.FileDialogFilter as FlightFileDialogFilter;
import flight.esm.types.dialog_contract.Types.FileDialogHandle as FlightFileDialogHandle;
import flight.esm.types.filesystem_contract.Types.FileStat as FlightFileStat;
import js.lib.Uint8Array as FlightUInt8Array;
import js.lib.Promise as FlightPromise;
#elseif (flight >= "0.6.0" && (hl || cpp))
#if openfl_flight_desktop_dialog
import openfl.display._internal.FlightDesktopFileDialog;
#end
#else
import flight.Dialog as FlightDialog;
import flight.FileSystem as FlightFileSystem;
import flight._internal._Promise as FlightPromise;
import flight._internal._UInt8Array as FlightUInt8Array;
import flight.types.FileDialogFilter as FlightFileDialogFilter;
import flight.types.FileDialogHandle as FlightFileDialogHandle;
import flight.types.FileStat as FlightFileStat;
import flight.types.HasDialogFileOpen as FlightDialogOpenHost;
import flight.types.HasDialogFileSave as FlightDialogSaveHost;
import flight.types.HasStorageFileSystem as FlightFileSystemHost;
import flight.types.Host as FlightHost;
#end
import openfl.events.DataEvent;
import openfl.events.Event;
import openfl.events.EventDispatcher;
import openfl.events.HTTPStatusEvent;
import openfl.events.IOErrorEvent;
import openfl.events.ProgressEvent;
import openfl.events.SecurityErrorEvent;
import openfl.utils.ByteArray;
import openfl.utils.ByteArray.ByteArrayData;
#if (js && html5)
import js.Browser;
import js.html.Blob;
import js.html.URL;
#if !flight_esm
import flight.HostWeb as FlightHostWeb;
#end
#elseif (clay && sys)
import flight.hostClay.HostClay as FlightHostClay;
#elseif ((!lime_flight && lime) && sys && !(flight >= "0.6.0" && (hl || cpp)))
import flight.hostLime.HostLime as FlightHostLime;
import lime.app.Application as LimeApplication;
#end

#if (flight >= "0.6.0" && (hl || cpp))
private typedef FlightFileDialogHandle = {path:String, name:String};
#end

/**
	Represents a local file selected by the user for upload, download, loading,
	or saving. Native file dialogs and transfers require a Flight integration.
**/
#if !openfl_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
class FileReference extends EventDispatcher
{
	public var creationDate(get, null):Date;
	public var creator(default, null):String;
	public var data(default, null):ByteArray;
	public var modificationDate(get, null):Date;
	public var name(get, null):String;
	public var size(get, null):Float;
	public var type(get, null):String;
	public var extension(get, null):String;

	#if (!(js && flight_esm) && !(flight >= "0.6.0" && (hl || cpp)))
	@:noCompletion private static var __host:FlightHost;
	@:noCompletion private static var __hostResolved:Bool;
	#end

	@:noCompletion private var __creationDate:Date;
	@:noCompletion private var __data:ByteArray;
	@:noCompletion private var __flightHandle:FlightFileDialogHandle;
	@:noCompletion private var __modificationDate:Date;
	@:noCompletion private var __name:String;
	@:noCompletion private var __operationGeneration:Int = 0;
	@:noCompletion private var __path:String;
	@:noCompletion private var __size:Float;
	@:noCompletion private var __type:String;
	private var __transfer:URLLoader;

	public function new()
	{
		super();
	}

	public function browse(typeFilter:Array<FileFilter> = null):Bool
	{
		__data = null;
		data = null;
		__flightHandle = null;
		__path = null;

		var generation = __beginOperation();
		#if (flight >= "0.6.0" && (hl || cpp))
		#if openfl_flight_desktop_dialog
		return FlightDesktopFileDialog.show(OPEN, false, null, typeFilter, (paths, error) -> {
			if (generation != __operationGeneration) return;
			if (error != null) __dispatchIOError(error);
			else if (paths.length == 0) dispatchEvent(new Event(Event.CANCEL));
			else __selectPath(paths[0]);
		});
		#else
		return false;
		#end
		#else
		if (!__hasDialogBackend()) return #if (js && flight_esm) false #else true #end;
		var dialogHost = #if (js && flight_esm) FlightHostWeb.webHostFileOpenDialog #else (__getHost() : FlightDialogOpenHost) #end;
		FlightDialog.showOpenFileDialog(dialogHost, {multiple: false, filters: __toFlightFilters(typeFilter)}).then(function(result:Dynamic):Dynamic
		{
			if (generation != __operationGeneration) return result;
			var outcome = result == null ? null : Reflect.field(result, "outcome");
			var handles = __openDialogHandles(result);
			if (outcome == "cancelled" || (outcome == null && handles.length == 0))
			{
				dispatchEvent(new Event(Event.CANCEL));
			}
			else if ((outcome == "selected" || outcome == null) && handles.length > 0)
			{
				__selectHandle(handles[0], generation);
			}
			else
			{
				__dispatchIOError(outcome == null ? "Unable to open a file dialog" : outcome);
			}
			return result;
		}, function(error:Dynamic):Dynamic
		{
			if (generation == __operationGeneration) __dispatchIOError(error);
			return cast {outcome: "file-open-failed"};
		});
		return true;
		#end
	}

	public function cancel():Void
	{
		__beginOperation();
	}

	public function download(request:URLRequest, defaultFileName:String = null):Void
	{
		if (request == null) throw new openfl.errors.ArgumentError("A download request is required.");
		final generation = __beginOperation();
		final loader = __newTransfer(generation);
		loader.dataFormat = BINARY;
		__data = null;
		data = null;
		__path = null;
		__flightHandle = null;

		#if (js && html5)
		loader.addEventListener(Event.COMPLETE, _ -> {
			if (generation != __operationGeneration) return;
			__transfer = null;
			final bytes:ByteArray = cast loader.data;
			final name = defaultFileName ?? __downloadName(request.url);
			final url = URL.createObjectURL(new Blob([new js.lib.Uint8Array((bytes : haxe.io.Bytes).getData(), 0, bytes.length)],
				{type: "application/octet-stream"}));
			final link = Browser.document.createAnchorElement();
			link.href = url;
			link.download = name;
			Browser.document.body.appendChild(link);
			link.click();
			link.remove();
			Browser.window.setTimeout(() -> URL.revokeObjectURL(url), 0);
			dispatchEvent(new Event(Event.COMPLETE));
		});
		#else
		var destination:FlightFileDialogHandle = null;
		var bytes:ByteArray = null;
		function writeIfReady():Void
		{
			if (generation != __operationGeneration || destination == null || bytes == null) return;
			__transfer = null;
			__writeToDestination(destination, bytes, generation);
		}
		loader.addEventListener(Event.COMPLETE, _ -> {
			if (generation != __operationGeneration) return;
			bytes = cast loader.data;
			writeIfReady();
		});
		#end

		loader.load(request);
		#if !(js && html5)
		if (generation == __operationGeneration)
		{
			__chooseDestination(defaultFileName ?? __downloadName(request.url), generation, handle -> {
				destination = handle;
				writeIfReady();
			});
		}
		#end
	}

	public function load():Void
	{
		#if (flight >= "0.6.0" && (hl || cpp))
		if (__path == null) return;
		__beginOperation();
		try
		{
			data = __data = ByteArray.fromBytes(sys.io.File.getBytes(__path));
		}
		catch (error:Dynamic)
		{
			__dispatchIOError(error);
			return;
		}
		dispatchEvent(new Event(Event.COMPLETE));
		#else
		if (__flightHandle == null) return;
		var generation = __beginOperation();
		var fileSystemHost = #if (js && flight_esm) FlightHostWeb.webHostFileSystem #else (__getHost() : FlightFileSystemHost) #end;
		if (fileSystemHost == null) return;
		FlightFileSystem.readDialogHandleBinaryFile(fileSystemHost, __flightHandle).then(function(bytes:FlightUInt8Array):FlightUInt8Array
		{
			if (generation != __operationGeneration) return bytes;
			if (bytes == null)
			{
				__dispatchIOError("Unable to read the selected file");
				return bytes;
			}
			var result = new ByteArray();
			for (index in 0...bytes.length) result.writeByte(bytes[index]);
			result.position = 0;
			__data = result;
			data = result;
			dispatchEvent(new Event(Event.COMPLETE));
			return bytes;
		}, function(error:Dynamic):FlightUInt8Array
		{
			if (generation == __operationGeneration) __dispatchIOError(error);
			return null;
		});
		#end
	}

	public function save(data:Dynamic, defaultFileName:String = null):Void
	{
		__data = null;
		__path = null;
		if (data == null || !__hasDialogBackend()) return;

		var generation = __beginOperation();
		__chooseDestination(defaultFileName, generation, handle -> __writeToDestination(handle, data, generation));
	}

	private function __writeToDestination(handle:FlightFileDialogHandle, value:Dynamic, generation:Int):Void
	{
		final bytes:ByteArray = Std.isOfType(value, ByteArrayData) ? cast value : null;
		if (bytes != null) __data = bytes;
		#if (flight >= "0.6.0" && (hl || cpp))
		try
		{
			if (bytes == null) sys.io.File.saveContent(handle.path, Std.string(value));
			else
			{
				final storage:haxe.io.Bytes = bytes;
				sys.io.File.saveBytes(handle.path, storage.length == bytes.length ? storage : storage.sub(0, bytes.length));
			}
			__size = sys.FileSystem.stat(handle.path).size;
		}
		catch (error:Dynamic)
		{
			__dispatchIOError(error);
			return;
		}
		if (generation == __operationGeneration) dispatchEvent(new Event(Event.COMPLETE));
		#else
		final host = #if (js && flight_esm) FlightHostWeb.webHostFileSystem #else (__getHost() : FlightFileSystemHost) #end;
		if (bytes == null) __finishWrite(FlightFileSystem.writeDialogHandleTextFile(host, handle, Std.string(value)), generation);
		else __finishWrite(FlightFileSystem.writeDialogHandleBinaryFile(host, handle, __fileBytes(bytes)), generation);
		#end
	}

	private function __chooseDestination(name:String, generation:Int, selected:FlightFileDialogHandle->Void):Void
	{
		#if (flight >= "0.6.0" && (hl || cpp))
		#if openfl_flight_desktop_dialog
		if (FlightDesktopFileDialog.show(SAVE, false, name, null, (paths, error) -> {
			if (generation != __operationGeneration) return;
			if (error != null)
			{
				cancel();
				__dispatchIOError(error);
			}
			else if (paths.length == 0)
			{
				cancel();
				dispatchEvent(new Event(Event.CANCEL));
			}
			else
			{
				final path = paths[0];
				__selectPath(path);
				if (generation == __operationGeneration) selected({path: path, name: __name});
			}
		})) return;
		#end
		cancel();
		__dispatchIOError("Unable to open a save dialog");
		#else
		if (!__hasDialogBackend())
		{
			cancel();
			__dispatchIOError("Unable to open a save dialog");
			return;
		}
		var dialogHost = #if (js && flight_esm) FlightHostWeb.webHostFileSaveDialog #else (__getHost() : FlightDialogSaveHost) #end;
		var options:Dynamic = {defaultName: name};
		// The maintained Lime host consumes this compatibility field; the
		// generated Dialog contract consumes defaultName above.
		Reflect.setField(options, "defaultPath", name);
		FlightDialog.showSaveFileDialog(dialogHost, cast options).then(function(result:Dynamic):Dynamic
		{
			if (generation != __operationGeneration) return result;
			var outcome = result == null ? null : Reflect.field(result, "outcome");
			var handle = __saveDialogHandle(result);
			if (outcome == "cancelled" || (outcome == null && handle == null))
			{
				cancel();
				dispatchEvent(new Event(Event.CANCEL));
				return result;
			}
			if ((outcome != "selected" && outcome != null) || handle == null)
			{
				cancel();
				__dispatchIOError(outcome == null ? "Unable to open a save dialog" : outcome);
				return result;
			}

			__flightHandle = handle;
			__name = handle.name;
			__path = handle.path;
			__type = __typeForName(handle.name);
			dispatchEvent(new Event(Event.SELECT));
			if (generation == __operationGeneration) selected(handle);
			return result;
		}, function(error:Dynamic):Dynamic
		{
			if (generation == __operationGeneration)
			{
				cancel();
				__dispatchIOError(error);
			}
			return cast {outcome: "file-save-failed"};
		});
		#end
	}

	public function upload(request:URLRequest, uploadDataFieldName:String = "Filedata", testUpload:Bool = false):Void
	{
		if (request == null) throw new openfl.errors.ArgumentError("An upload request is required.");
		final generation = __beginOperation();
		#if sys
		var bytes:ByteArray;
		try
		{
			if (__path == null) throw "No file has been selected";
			bytes = ByteArray.fromBytes(sys.io.File.getBytes(__path));
		}
		catch (_:Dynamic)
		{
			dispatchEvent(new IOErrorEvent(IOErrorEvent.IO_ERROR));
			return;
		}
		__uploadBytes(request, uploadDataFieldName, generation, bytes);
		#else
		if (__flightHandle == null)
		{
			dispatchEvent(new IOErrorEvent(IOErrorEvent.IO_ERROR));
			return;
		}
		final host = #if (js && flight_esm) FlightHostWeb.webHostFileSystem #else (__getHost() : FlightFileSystemHost) #end;
		FlightFileSystem.readDialogHandleBinaryFile(host, __flightHandle).then(bytes -> {
			if (generation == __operationGeneration)
			{
				if (bytes == null) dispatchEvent(new IOErrorEvent(IOErrorEvent.IO_ERROR));
				else
				{
					final file = new ByteArray();
					for (i in 0...bytes.length) file.writeByte(bytes[i]);
					__uploadBytes(request, uploadDataFieldName, generation, file);
				}
			}
			return bytes;
		}, error -> {
			if (generation == __operationGeneration) __dispatchIOError(error);
			return null;
		});
		#end
	}

	private function __uploadBytes(request:URLRequest, fieldName:String, generation:Int, bytes:ByteArray):Void
	{
		final boundary = "----------KM7GI3GI3ae0GI3ae0cH2KM7Ef1cH2";
		final body = new ByteArray();
		final fileName = name ?? __downloadName(__path);
		function part(field:String, value:String):Void
		{
			body.writeUTFBytes('--$boundary\r\nContent-Disposition: form-data; name="${__multipartName(field)}"\r\n\r\n$value\r\n');
		}

		final variables = request.data;
		if (Type.typeof(variables) == TObject)
		{
			if (request.method == URLRequestMethod.GET)
			{
				final query = [for (field in Reflect.fields(variables))
					StringTools.urlEncode(field) + "=" + StringTools.urlEncode(Std.string(Reflect.field(variables, field)))].join("&");
				if (query != "")
				{
					final hash = request.url.indexOf("#");
					final url = hash < 0 ? request.url : request.url.substr(0, hash);
					request.url = url + (url.indexOf("?") < 0 ? "?" : "&") + query + (hash < 0 ? "" : request.url.substr(hash));
				}
			}
			else if (request.method == URLRequestMethod.POST)
			{
				for (field in Reflect.fields(variables)) part(field, Std.string(Reflect.field(variables, field)));
			}
		}
		part("Filename", fileName);
		body.writeUTFBytes('--$boundary\r\nContent-Disposition: form-data; name="${__multipartName(fieldName)}"; filename="${__multipartName(fileName)}"\r\n');
		body.writeUTFBytes("Content-Type: application/octet-stream\r\n\r\n");
		body.writeBytes(bytes);
		body.writeUTFBytes("\r\n");
		part("Upload", "Submit Query");
		body.writeUTFBytes('--$boundary--\r\n');
		request.data = body;
		request.method = URLRequestMethod.POST;
		request.contentType = "multipart/form-data; boundary=" + boundary;
		request.requestHeaders = [new URLRequestHeader("Accept", "text/*"), new URLRequestHeader("Cache-Control", "no-cache")];

		final loader = __newTransfer(generation);
		loader.dataFormat = TEXT;
		var reportedComplete = false;
		loader.addEventListener(HTTPStatusEvent.HTTP_RESPONSE_STATUS, event -> {
			if (generation == __operationGeneration) dispatchEvent(event);
		});
		loader.addEventListener(HTTPStatusEvent.HTTP_STATUS, event -> {
			if (generation != __operationGeneration) return;
			if (event.status == 200)
			{
				reportedComplete = true;
				dispatchEvent(new Event(Event.COMPLETE));
			}
			else if (event.status != 0) dispatchEvent(event);
		});
		loader.addEventListener(Event.COMPLETE, _ -> {
			if (generation != __operationGeneration) return;
			__transfer = null;
			if (!reportedComplete) dispatchEvent(new Event(Event.COMPLETE));
			if (generation == __operationGeneration) dispatchEvent(new DataEvent(DataEvent.UPLOAD_COMPLETE_DATA, false, false, loader.data));
		});
		loader.load(request);
	}

	private function __beginOperation():Int
	{
		if (__transfer != null)
		{
			__transfer.close();
			__transfer = null;
		}
		return ++__operationGeneration;
	}

	private function __newTransfer(generation:Int):URLLoader
	{
		final loader = __transfer = new URLLoader();
		loader.addEventListener(Event.OPEN, event -> {
			if (generation == __operationGeneration) dispatchEvent(event);
		});
		loader.addEventListener(ProgressEvent.PROGRESS, event -> {
			if (generation == __operationGeneration) dispatchEvent(event);
		});
		loader.addEventListener(IOErrorEvent.IO_ERROR, event -> {
			if (generation != __operationGeneration) return;
			__beginOperation();
			dispatchEvent(event);
		});
		loader.addEventListener(SecurityErrorEvent.SECURITY_ERROR, event -> {
			if (generation != __operationGeneration) return;
			__beginOperation();
			dispatchEvent(event);
		});
		return loader;
	}

	private static function __downloadName(url:String):String
	{
		if (url == null) return "download";
		final path = url.split("#")[0].split("?")[0];
		final name = haxe.io.Path.withoutDirectory(path);
		return name == "" ? "download" : StringTools.urlDecode(name);
	}

	private static function __multipartName(name:String):String
	{
		return name.split("\r").join("%0D").split("\n").join("%0A").split('"').join("%22");
	}

	#if !(flight >= "0.6.0" && (hl || cpp))
	private static function __fileBytes(value:ByteArray):FlightUInt8Array
	{
		final bytes = new FlightUInt8Array(value.length);
		for (index in 0...value.length) bytes[index] = value[index];
		return bytes;
	}
	#end

	@:noCompletion private function __dispatchIOError(error:Any):Void
	{
		dispatchEvent(new IOErrorEvent(IOErrorEvent.IO_ERROR, false, false, Std.string(error)));
	}

	#if !(flight >= "0.6.0" && (hl || cpp))
	@:noCompletion private function __finishWrite(promise:FlightPromise<Bool>, generation:Int):Void
	{
		promise.then(function(success:Bool):Bool
		{
			if (generation != __operationGeneration) return success;
			if (success)
			{
				dispatchEvent(new Event(Event.COMPLETE));
			}
			else
			{
				__dispatchIOError("Unable to save the selected file");
			}
			return success;
		}, function(error:Dynamic):Bool
		{
			if (generation == __operationGeneration) __dispatchIOError(error);
			return false;
		});
	}
	#end

	@:noCompletion private static function __hasDialogBackend():Bool
	{
		#if (js && flight_esm)
		return Browser.supported;
		#elseif (flight >= "0.6.0" && (hl || cpp))
		return #if openfl_flight_desktop_dialog openfl.display._internal.FlightDesktopHost.current != null #else false #end;
		#else
		return __getHost() != null;
		#end
	}

	#if (!(js && flight_esm) && !(flight >= "0.6.0" && (hl || cpp)))
	@:noCompletion private static function __getHost():FlightHost
	{
		if (__host != null || __hostResolved) return __host;

		#if (js && html5)
		__host = cast FlightHostWeb.webHost;
		__hostResolved = true;
		#elseif (clay && sys)
		__host = cast FlightHostClay.createClayHost();
		__hostResolved = true;
		#elseif ((!lime_flight && lime) && sys)
		if (LimeApplication.current != null)
		{
			__host = cast FlightHostLime.createLimeHost(LimeApplication.current);
			__hostResolved = true;
		}
		#else
		__hostResolved = true;
		#end

		return __host;
	}
	#end

	#if (flight >= "0.6.0" && (hl || cpp))
	private function __selectPath(path:String):Void
	{
		try
		{
			__setNativeSelection(path, sys.FileSystem.exists(path) ? sys.FileSystem.stat(path) : null);
		}
		catch (error:Dynamic)
		{
			__dispatchIOError(error);
			return;
		}
		dispatchEvent(new Event(Event.SELECT));
	}

	private function __setNativeSelection(path:String, stat:Null<sys.FileStat>):Void
	{
		__path = path;
		__name = haxe.io.Path.withoutDirectory(path);
		__type = __typeForName(__name);
		if (stat != null)
		{
			__size = stat.size;
			__creationDate = stat.ctime;
			__modificationDate = stat.mtime;
		}
	}
	#else
	@:noCompletion private function __selectHandle(handle:FlightFileDialogHandle, generation:Int):Void
	{
		__flightHandle = handle;
		__name = handle.name;
		__path = handle.path;
		__type = __typeForName(handle.name);

		if (handle.path == null)
		{
			dispatchEvent(new Event(Event.SELECT));
			return;
		}

		var fileSystemHost = #if (js && flight_esm) FlightHostWeb.webHostFileSystem #else (__getHost() : FlightFileSystemHost) #end;
		if (fileSystemHost == null)
		{
			dispatchEvent(new Event(Event.SELECT));
			return;
		}

		FlightFileSystem.statFile(fileSystemHost, handle.path).then(function(stat:FlightFileStat):FlightFileStat
		{
			if (generation != __operationGeneration) return stat;
			if (stat != null)
			{
				__creationDate = Date.fromTime(stat.createdTime);
				__modificationDate = Date.fromTime(stat.modifiedTime);
				__size = stat.size;
			}
			dispatchEvent(new Event(Event.SELECT));
			return stat;
		}, function(error:Dynamic):FlightFileStat
		{
			if (generation == __operationGeneration) __dispatchIOError(error);
			return null;
		});
	}

	@:noCompletion private static function __toFlightFilters(filters:Array<FileFilter>):Array<FlightFileDialogFilter>
	{
		if (filters == null) return null;
		var result:Array<FlightFileDialogFilter> = [];
		for (filter in filters)
		{
			if (filter == null) continue;
			var extensions:Array<String> = [];
			if (filter.extension != null)
			{
				for (extension in filter.extension.split(";"))
				{
					extension = StringTools.trim(extension);
					if (extension == "*" || extension == "*.*")
					{
						extensions.push("*");
					}
					else
					{
						if (StringTools.startsWith(extension, "*.")) extension = extension.substr(2);
						else if (StringTools.startsWith(extension, ".")) extension = extension.substr(1);
						if (extension.length > 0) extensions.push(extension);
					}
				}
			}
			var accept:Dynamic = {};
			Reflect.setField(accept, "", extensions);
			var item:Dynamic = {name: filter.description == null ? "" : filter.description, accept: accept};
			// The maintained native Flight host consumes this compatibility field;
			// the generated Dialog contract consumes accept above.
			Reflect.setField(item, "extensions", extensions);
			result.push(cast item);
		}
		return result;
	}

	@:noCompletion private static function __openDialogHandles(result:Dynamic):Array<FlightFileDialogHandle>
	{
		if (result == null) return [];
		if (Std.isOfType(result, Array)) return cast result;
		if (Reflect.hasField(result, "kind")) return [cast result];
		var handles:Array<FlightFileDialogHandle> = cast Reflect.field(result, "handles");
		return handles == null ? [] : handles;
	}

	@:noCompletion private static function __saveDialogHandle(result:Dynamic):FlightFileDialogHandle
	{
		if (result == null) return null;
		if (Reflect.hasField(result, "kind")) return cast result;
		return cast Reflect.field(result, "handle");
	}
	#end

	@:noCompletion private static function __typeForName(name:String):String
	{
		if (name == null) return null;
		var index = name.lastIndexOf(".");
		return "." + (index > -1 ? name.substr(index + 1) : "");
	}

	@:noCompletion private function get_creationDate():Date
	{
		return __creationDate;
	}

	@:noCompletion private function get_modificationDate():Date
	{
		return __modificationDate;
	}

	@:noCompletion private function get_name():String
	{
		return __name;
	}

	@:noCompletion private function get_size():Float
	{
		return __size;
	}

	@:noCompletion private function get_type():String
	{
		return __type;
	}

	@:noCompletion private function get_extension():String
	{
		if (__name == null) return null;
		var index = __name.lastIndexOf(".");
		return index > -1 ? __name.substr(index + 1) : null;
	}
}
#else
typedef FileReference = flash.net.FileReference;
#end
