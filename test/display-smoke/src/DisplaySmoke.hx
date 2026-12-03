import openfl.display.Bitmap;
import openfl.display.BitmapData;
import openfl.display.Sprite;
import openfl.events.MouseEvent;

class DisplaySmoke extends Sprite
{
	public function new()
	{
		super();

		var panel = new Sprite();
		panel.x = 12;
		panel.y = 14;
		panel.graphics.beginFill(0xE44332);
		panel.graphics.drawRect(0, 0, 40, 30);
		panel.graphics.endFill();
		panel.doubleClickEnabled = true;
		addChild(panel);

		var bitmap = new Bitmap(new BitmapData(30, 24, false, 0x29A86F));
		bitmap.x = 76;
		bitmap.y = 20;
		addChild(bitmap);

		panel.addEventListener(MouseEvent.MOUSE_DOWN, function(event:MouseEvent):Void {
			if (event.target == panel && event.localX >= 0 && event.localX < 40 && event.localY >= 0 && event.localY < 30)
			{
				#if js
				js.Browser.document.body.setAttribute("data-openfl-mouse-down", "graphics");
				#end
				trace("OPENFL_DISPLAY_MOUSE_OK");
			}
		});
		#if js
		final clicks = new Array<String>();
		for (type in [MouseEvent.MOUSE_UP, MouseEvent.CLICK, MouseEvent.DOUBLE_CLICK])
		{
			panel.addEventListener(type, function(event:MouseEvent):Void {
				if (event.target != panel || event.currentTarget != panel) throw "Unexpected click target";
				clicks.push(event.type);
				js.Browser.document.body.setAttribute("data-openfl-clicks", clicks.join(","));
			});
		}
		#end
	}
}
