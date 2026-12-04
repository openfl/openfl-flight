package lime.utils;

import haxe.io.Bytes as HaxeBytes;
import haxe.io.BytesData;
import lime.app.Future;
import lime.app.Promise;

@:access(haxe.io.Bytes)
@:forward()
@:transitive
abstract Bytes(HaxeBytes) from HaxeBytes to HaxeBytes
{
	public function new(length:Int, bytesData:BytesData)
	{
		#if js
		this = new HaxeBytes(bytesData);
		this.length = length;
		#elseif hl
		this = new HaxeBytes(bytesData, length);
		#else
		this = new HaxeBytes(length, bytesData);
		#end
	}

	public static function alloc(length:Int):Bytes
	{
		#if hl
		if (length == 0) return new Bytes(0, null);
		#end
		return HaxeBytes.alloc(length);
	}

	public static inline function fastGet(b:BytesData, pos:Int):Int return HaxeBytes.fastGet(b, pos);

	public static function fromBytes(bytes:HaxeBytes):Bytes
		return bytes == null ? null : new Bytes(bytes.length, bytes.getData());

	public static function fromFile(path:String):Bytes
	{
		#if sys
		try
		{
			final bytes = sys.io.File.getBytes(path);
			return bytes.length == 0 ? null : fromBytes(bytes);
		}
		catch (_:haxe.Exception) {}
		#end
		return null;
	}

	public static function loadFromBytes(bytes:HaxeBytes):Future<Bytes> return Future.withValue(fromBytes(bytes));

	public static function loadFromFile(path:String):Future<Bytes>
	{
		#if (js && html5)
		final promise = new Promise<Bytes>();
		js.Browser.window.fetch(path).then(response -> {
			if (!response.ok) throw new haxe.Exception('HTTP ${response.status}');
			return response.arrayBuffer();
		}).then(buffer -> {
			promise.complete(ofData(buffer));
			return null;
		}).catchError(error -> {
			promise.error(error);
			return null;
		});
		return promise.future;
		#elseif sys
		return new Future(() -> fromBytes(sys.io.File.getBytes(path)), true);
		#else
		return Future.withError("This target has no file transport.");
		#end
	}

	public static function ofData(b:BytesData):Bytes return fromBytes(HaxeBytes.ofData(b));
	public static function ofString(s:String):Bytes return fromBytes(HaxeBytes.ofString(s));
}
