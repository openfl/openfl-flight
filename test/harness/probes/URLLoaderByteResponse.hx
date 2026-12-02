import haxe.io.Bytes;
import openfl.net.URLLoader;
import openfl.net.URLLoaderDataFormat;
import openfl.net.URLVariables;

class URLLoaderByteResponse
{
	static function main():Void
	{
		final loader = new URLLoader();
		final text = "flight-http ✓";
		final decodedText = @:privateAccess loader.__decodeResponse(Bytes.ofString(text));
		if (decodedText != text) throw new haxe.Exception("Incorrect text response: " + decodedText);

		loader.dataFormat = URLLoaderDataFormat.VARIABLES;
		final body = Bytes.ofString("message=flight%20http&mark=%E2%9C%93");
		final variables:URLVariables = @:privateAccess loader.__decodeResponse(body);
		if (variables.message != "flight http" || variables.mark != "✓")
		{
			throw new haxe.Exception("Incorrect variables response: " + variables.toString());
		}
		Sys.println("OPENFL_URLLOADER_BYTE_RESPONSE_OK");
	}
}
