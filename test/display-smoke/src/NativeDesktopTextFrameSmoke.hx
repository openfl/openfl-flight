import lime._internal.flight.ClipboardText;
import openfl.display._internal.FlightDesktopHost;
import openfl.display._internal.FlightDesktopHost.FlightDesktopBackend;
import openfl.text.Font;
import openfl.text._internal.FlightDesktopText;

class NativeDesktopTextFrameSmoke
{
	static function main():Void
	{
		final args = Sys.args();
		final font = Font.fromFile(args[0]);
		if (font == null) throw "Could not load the supplied text smoke fixture font.";
		final backend = Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND") == "sdl" ? FlightDesktopBackend.SDL : FlightDesktopBackend.WINIT;
		final host = new FlightDesktopHost("OpenFL Flight text smoke", 160, 100, true, args[1], "text-frame-smoke", backend);
		final root = flight.Scene2D.createSprite();
		final text = FlightDesktopText.create();
		var failure:Dynamic = null;
		try
		{
			final clipboard = "OpenFL résumé";
			if (!ClipboardText.write(clipboard) || ClipboardText.read() != clipboard)
				throw "The desktop clipboard did not round-trip UTF-8 text.";
			text.node2dX = 20;
			text.node2dY = 15;
			flight.Text.setRichTextWidth(text, 120);
			flight.Text.setRichTextHeight(text, 65);
			flight.Text.setRichTextBackground(text, true);
			flight.Text.setRichTextBackgroundColor(text, -1);
			FlightDesktopText.write(text, "OpenFL!");
			FlightDesktopText.setFormats(text, {font: font.fontName, size: 24, color: 4278190335.0}, []);
			flight.Node.addNodeChild(root, text);
			if (!host.pump(true) || !host.renderScene(root)) throw "Flight could not present the RichText frame.";
			Sys.println("OPENFL_NATIVE_TEXT_READY");
			final deadline = Sys.time() + 10;
			final checked = args[1] + "/checked";
			while (!sys.FileSystem.exists(checked) && Sys.time() < deadline && host.pump(true))
			{
				if (!host.renderScene(root)) throw "Flight could not redraw the RichText frame.";
				Sys.sleep(0.03);
			}
			if (!sys.FileSystem.exists(checked)) throw "The native RichText window was not sampled.";
		}
		catch (error:Dynamic)
		{
			failure = error;
		}
		host.close();
		text.free();
		root.free();
		if (failure != null) throw failure;
		Sys.println('PASS native $backend RichText glyphs and background');
	}
}
