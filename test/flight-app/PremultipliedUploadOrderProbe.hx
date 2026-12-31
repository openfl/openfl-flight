import openfl.Vector;
import openfl.display.Application;
import openfl.display.Bitmap;
import openfl.display.BitmapData;
import openfl.display.GraphicsShader;
import openfl.display.Shape;
import openfl.display.Stage;
import openfl.events.Event;
import openfl.text.TextField;
import openfl.text.TextFormat;

#if js
import js.Browser;
#end

/**
	Half-alpha bitmaps uploaded after a TextField: the browser uploads the text as a straight canvas with
	UNPACK_PREMULTIPLY_ALPHA_WEBGL on, and a bitmap uploaded after it must not be premultiplied a second time. Red at
	half alpha over black must show 0x80 red through a shader quad (as HaxeFlixel draws), a Bitmap, and a stroke drawn
	into a BitmapData (FlxAtlas's border). `populate` is shared with the stock OpenFL build that checks the samples.
**/
class PremultipliedUploadOrderProbe
{
	static function main():Void
	{
		final app = new Application();
		final window = app.createWindow(cast {
			title: "Premultiplied upload order",
			width: 96,
			height: 140,
			#if js element: Browser.document.body, #end
			context: {background: 0x000000, hardware: true #if js , type: cast "webgl" #end}
		});
		#if js
		if ((window.context.type : String) != "webgl") throw "Unexpected browser render context.";
		#end
		populate(window.stage);
	}

	public static function populate(stage:Stage):Void
	{
		stage.color = 0;
		final text = new TextField();
		text.defaultTextFormat = new TextFormat("_sans", 12, 0xFFFFFF);
		text.text = "Ag";
		text.width = 40;
		text.height = 20;
		text.y = 110;
		stage.addChild(text);

		var frames = 0;
		stage.addEventListener(Event.ENTER_FRAME, _ -> {
			frames++;
			// The text has been drawn and uploaded by now; every bitmap below is uploaded for the first time after it
			if (frames == 3)
			{
				stage.addChild(quad(new BitmapData(16, 16, true, 0x80FF0000), 8, 8));
				final bitmap = new Bitmap(new BitmapData(16, 16, true, 0x80FF0000));
				bitmap.x = 48;
				bitmap.y = 8;
				bitmap.scaleX = bitmap.scaleY = 2;
				stage.addChild(bitmap);
				final stroke = new Shape();
				stroke.graphics.lineStyle(1, 0xFF0000, 1);
				stroke.graphics.drawRect(0, 0, 15, 7);
				final box = new BitmapData(16, 8, true, 0);
				box.draw(stroke);
				stage.addChild(quad(box, 8, 48));
			}
			#if js
			if (frames == 6) Browser.document.body.dataset.premultipliedUpload = "ready";
			#end
		});
	}

	static function quad(bitmapData:BitmapData, x:Float, y:Float):Shape
	{
		final shader = new GraphicsShader();
		shader.bitmap.input = bitmapData;
		shader.bitmap.filter = NEAREST;
		final shape = new Shape();
		shape.graphics.beginShaderFill(shader);
		shape.graphics.drawQuads(Vector.ofArray([0.0, 0, bitmapData.width, bitmapData.height]), null, Vector.ofArray([1.0, 0, 0, 1, 0, 0]));
		shape.graphics.endFill();
		shape.x = x;
		shape.y = y;
		shape.scaleX = shape.scaleY = 2;
		return shape;
	}
}
