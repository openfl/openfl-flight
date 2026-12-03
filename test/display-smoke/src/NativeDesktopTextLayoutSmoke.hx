import openfl.text.Font;
import openfl.text._internal.FlightDesktopText;

class NativeDesktopTextLayoutSmoke
{
	static function main():Void
	{
		final font = Font.fromFile(Sys.args()[0]);
		if (font == null) throw "Could not load the supplied text smoke fixture font.";
		final node = FlightDesktopText.create();
		try
		{
			flight.Text.setRichTextWidth(node, 140);
			flight.Text.setRichTextHeight(node, 60);
			flight.Text.setRichTextMultiline(node, true);
			FlightDesktopText.write(node, "Hello\nworld");
			FlightDesktopText.setFormats(node, {font: font.fontName, size: 17}, [[6, 11, {font: font.fontName, size: 23}]]);
			FlightDesktopText.setOptions(node, false, "*", "a-z");
			FlightDesktopText.withLayout(node, wrapped -> {
				final layout:flight.TextLayoutResult = wrapped;
				if (layout.numLines != 2 || layout.textWidth <= 10 || layout.textHeight <= 30) throw "Unexpected native text layout metrics.";
				if (flight.Textlayout.getRichTextLineOffset(layout, 1) != 6) throw "Unexpected second line offset.";
				if (FlightDesktopText.lineHeight(layout, 1) <= FlightDesktopText.lineHeight(layout, 0)) throw "The second line did not use its run size.";
				return true;
			});
			flight.Textinput.setTextInputSelection(node, 6, 11);
			final insertion = FlightDesktopText.filter(node, "l@ocal", 5);
			if (insertion != "local") throw 'Unexpected restriction result $insertion';
			FlightDesktopText.insert(node, insertion);
			if (FlightDesktopText.read(node) != "Hello\nlocal") throw "Could not replace the native text selection.";
			if (!FlightDesktopText.key(node, {
				key: "Backspace", code: "Backspace", keyCode: 8, location: 0,
				control: false, alt: false, shift: false, command: false, repeat: false, timeStamp: 0
			})) throw "Native text editing did not handle Backspace.";
			if (FlightDesktopText.read(node) != "Hello\nloca") throw "Native Backspace did not edit the text.";
		}
		catch (error:Dynamic)
		{
			node.free();
			throw error;
		}
		node.free();
		Sys.println("PASS native text layout, format ranges, restriction, selection and keyboard editing");
	}
}
