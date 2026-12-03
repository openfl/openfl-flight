import flight.esm.Signals;
import js.Browser;
import openfl.display.Application;
import openfl.display.BitmapData;
import openfl.display.CanvasRenderer;
import openfl.display.DOMRenderer;
import openfl.display.Sprite;
import openfl.display.Tile;
import openfl.display.Tilemap;
import openfl.display.Tileset;
import openfl.events.RenderEvent;
import openfl.geom.Rectangle;

class PublicAlternateRenderEventWebSmoke
{
	static function main():Void run(false);

	public static function run(dom:Bool):Void
	{
		final host = Browser.document.createDivElement();
		Browser.document.body.appendChild(host);
		final window = new Application().createWindow({width: 64, height: 32, element: host, renderer: dom ? "dom" : "canvas"});
		final object = new Sprite();
		object.x = 8;
		object.y = 4;
		window.stage.addChild(object);
		if (!dom)
		{
			final tilemap = new Tilemap(5, 5, new Tileset(new BitmapData(8, 8, false, 0x22AA55), [new Rectangle(0, 0, 8, 8)]));
			tilemap.x = 30;
			tilemap.y = 10;
			tilemap.tileAlphaEnabled = false;
			final tile = new Tile();
			tile.alpha = 0.25;
			tilemap.addTile(tile);
			window.stage.addChild(tilemap);
		}
		final element = Browser.document.createDivElement();
		element.textContent = "Custom DOM";
		var cleared = false;
		object.addEventListener(RenderEvent.RENDER_CANVAS, event -> {
			final renderer = cast(event.renderer, CanvasRenderer);
			renderer.setTransform(event.objectMatrix);
			renderer.context.fillStyle = "#fa0500";
			renderer.context.fillRect(0, 0, 12, 12);
		});
		object.addEventListener(RenderEvent.RENDER_DOM, event -> {
			cast(event.renderer, DOMRenderer).applyStyle(object, element);
		});
		object.addEventListener(RenderEvent.CLEAR_DOM, event -> {
			cleared = true;
			cast(event.renderer, DOMRenderer).clearStyle(element);
		});
		Signals.connectSignal(cast window.onRender, _ -> {
			if (!dom)
			{
				final canvas:js.html.CanvasElement = cast host.querySelector("canvas");
				final pixel = canvas.getContext2d().getImageData(9, 5, 1, 1).data;
				if (pixel[0] != 250 || pixel[1] != 5) throw "Custom Canvas drawing was missing.";
				final tiles = canvas.getContext2d().getImageData(32, 12, 6, 1).data;
				if (tiles[0] != 0x22 || tiles[1] != 0xAA || tiles[2] != 0x55 || tiles[16] != 0xFF || tiles[17] != 0xFF || tiles[18] != 0xFF)
					throw "Canvas Tilemap did not disable tile alpha and clip the overflowing tile.";
			}
			else if (!cleared)
			{
				if (!host.contains(element) || element.style.transform != "matrix(1, 0, 0, 1, 8, 4)")
					throw "Custom DOM drawing or its transform was missing.";
				window.stage.removeChild(object);
				if (!cleared || host.contains(element)) throw "Removing a DOM object must dispatch CLEAR_DOM.";
			}
			Browser.document.body.dataset.renderEvent = "pass";
		});
	}
}
