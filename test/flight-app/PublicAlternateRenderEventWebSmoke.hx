import flight.esm.Signals;
import js.Browser;
import openfl.display.Application;
import openfl.display.BitmapData;
import openfl.display.CanvasRenderer;
import openfl.display.DOMRenderer;
import openfl.display.Shape;
import openfl.display.Sprite;
import openfl.display.Tile;
import openfl.display.Tilemap;
import openfl.display.Tileset;
import openfl.events.RenderEvent;
import openfl.geom.Rectangle;

@:access(openfl.display.Graphics)
class PublicAlternateRenderEventWebSmoke
{
	static function main():Void run(false);

	public static function run(dom:Bool):Void
	{
		final host = Browser.document.createDivElement();
		Browser.document.body.appendChild(host);
		final window = new Application().createWindow({width: 64, height: dom ? 32 : 49, element: host, renderer: dom ? "dom" : "canvas"});
		final object = new Sprite();
		object.x = 8;
		object.y = 4;
		window.stage.addChild(object);
		final shape = new Shape();
		shape.x = 16;
		shape.y = 20;
		shape.graphics.beginFill(0x224488);
		shape.graphics.drawRect(1, 2, 8, 7);
		shape.graphics.endFill();
		window.stage.addChild(shape);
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
			StageScale9GradientFixture.addSpread(window.stage, 28, 21, true);
			StageScale9TriangleFixture.add(window.stage, 30, 32);
		}
		final element = Browser.document.createDivElement();
		element.textContent = "Custom DOM";
		var cleared = false;
		var moved = false;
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
			if (shape.graphics.__dirty || shape.graphics.__softwareDirty || !shape.graphics.__hardwareDirty)
				throw "The alternate renderer did not acknowledge the Graphics software draw.";
			if (!dom)
			{
				final canvas:js.html.CanvasElement = cast host.querySelector("canvas");
				final pixel = canvas.getContext2d().getImageData(9, 5, 1, 1).data;
				if (pixel[0] != 250 || pixel[1] != 5) throw "Custom Canvas drawing was missing.";
				final shapePixel = canvas.getContext2d().getImageData(18, 23, 1, 1).data;
				if (shapePixel[0] != 34 || shapePixel[1] != 68 || shapePixel[2] != 136)
					throw "Canvas Graphics pixels were missing.";
				final tiles = canvas.getContext2d().getImageData(32, 12, 6, 1).data;
				if (tiles[0] != 0x22 || tiles[1] != 0xAA || tiles[2] != 0x55 || tiles[16] != 0xFF || tiles[17] != 0xFF || tiles[18] != 0xFF)
					throw "Canvas Tilemap did not disable tile alpha and clip the overflowing tile.";
				for (sample in [{x: 35, y: 22, red: 226, blue: 29}, {x: 42, y: 22, red: 87, blue: 167},
					{x: 38, y: 26, red: 28, blue: 228}, {x: 44, y: 26, red: 148, blue: 107}])
				{
					final data = canvas.getContext2d().getImageData(sample.x, sample.y, 1, 1).data;
					if (Math.abs(data[0] - sample.red) > 1 || data[1] != 0 || Math.abs(data[2] - sample.blue) > 1)
						throw 'Unexpected Canvas scale9 gradient pixel at (${sample.x}, ${sample.y}).';
				}
				for (sample in [{x: 36, y: 35, color: 0xE33152}, {x: 37, y: 45, color: 0xF97318}, {x: 50, y: 45, color: 0x4477EE}])
				{
					final data = canvas.getContext2d().getImageData(sample.x, sample.y, 1, 1).data;
					final color = (data[0] << 16) | (data[1] << 8) | data[2];
					if (color != sample.color) throw 'Unexpected Canvas scale9 triangle pixel at (${sample.x}, ${sample.y}).';
				}
			}
			else if (!cleared)
			{
				if (!host.contains(element) || element.style.transform != "matrix(1, 0, 0, 1, 8, 4)")
					throw "Custom DOM drawing or its transform was missing.";
				if (shape.graphics.__transformDirty) throw "The Graphics DOM transform was left pending.";
				final transform = 'matrix(1, 0, 0, 1, ${moved ? 22 : 17}, 22)';
				var rendered:js.html.CanvasElement = null;
				for (node in host.querySelectorAll("canvas"))
				{
					final canvas:js.html.CanvasElement = cast node;
					if (canvas.style.transform == transform) rendered = canvas;
				}
				if (rendered == null) throw 'Missing DOM Graphics transform $transform.';
				final shapePixel = rendered.getContext2d().getImageData(1, 1, 1, 1).data;
				if (shapePixel[0] != 34 || shapePixel[1] != 68 || shapePixel[2] != 136)
					throw "DOM Graphics pixels were missing.";
				if (!moved)
				{
					moved = true;
					shape.x = 21;
					if (!shape.graphics.__transformDirty) throw "Changing the Graphics position left the DOM transform clean.";
					return;
				}
				window.stage.removeChild(object);
				if (!cleared || host.contains(element)) throw "Removing a DOM object must dispatch CLEAR_DOM.";
			}
			Browser.document.body.dataset.renderEvent = "pass";
		});
	}
}
