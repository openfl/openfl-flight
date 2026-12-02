import openfl.geom.Point;
import openfl.utils.ByteArray;

class BrowserFlightSmoke
{
	static function main():Void
	{
		ByteArray.loadFromFile("./assets/message.txt")
			.onComplete(bytes -> {
				final result = bytes.readUTFBytes(bytes.length);
				if (result != "OpenFL on Flight\n" || new Point(3, 4).length != 5) throw "Unexpected app result";
				js.Browser.document.body.textContent = result;
				js.Browser.document.body.setAttribute("data-flight-app", "pass");
			})
			.onError(error -> {
				js.Browser.document.body.textContent = Std.string(error);
			});
	}
}
