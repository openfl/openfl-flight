package lime._internal.flight;

#if (js && html5)
import haxe.io.Bytes;
import js.Browser;
import js.html.Blob;
import js.html.URL;
import js.lib.Uint8Array;

@:noCompletion
class WebFileDownload
{
	public static function save(bytes:Bytes, length:Int, name:String, type:String):Void
	{
		final url = URL.createObjectURL(new Blob([new Uint8Array(bytes.getData(), 0, length)], {type: type}));
		final link = Browser.document.createAnchorElement();
		link.href = url;
		link.download = name;
		Browser.document.body.appendChild(link);
		link.click();
		link.remove();
		Browser.window.setTimeout(() -> URL.revokeObjectURL(url), 0);
	}
}
#end
