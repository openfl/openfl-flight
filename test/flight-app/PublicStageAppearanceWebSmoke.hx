import flight.esm.Signals;
import js.Browser;
import js.html.webgl.RenderingContext;
import js.lib.Uint8Array;
import openfl.Lib;
import openfl.display.Application;
import openfl.display.Bitmap;
import openfl.display.BitmapData;
import openfl.display.Shape;
import openfl.display.Sprite;
import openfl.geom.ColorTransform;
import openfl.geom.Matrix;

@:access(openfl.display.Graphics)
class PublicStageAppearanceWebSmoke
{
	static function main():Void
	{
		final app = new Application();
		final window = app.createWindow({width: 154, height: 276, context: {background: 0x666666}});
		final ancestor = new Sprite();
		ancestor.blendMode = MULTIPLY;
		final parent = new Sprite();
		ancestor.addChild(parent);
		Lib.current.addChild(ancestor);

		final shape = new Shape();
		shape.graphics.beginFill(0xAA6655);
		shape.graphics.drawRect(10, 10, 12, 12);
		shape.graphics.endFill();
		parent.addChild(shape);
		final bitmap = new Bitmap(new BitmapData(12, 12, false, 0xFFAA6655));
		bitmap.x = 30;
		bitmap.y = 10;
		bitmap.blendMode = null;
		parent.addChild(bitmap);
		final explicitBlend = new Bitmap(new BitmapData(12, 12, false, 0xFF441111));
		explicitBlend.x = 50;
		explicitBlend.y = 10;
		explicitBlend.blendMode = ADD;
		parent.addChild(explicitBlend);

		final colorParent = new Sprite();
		colorParent.x = 70;
		colorParent.transform.colorTransform = new ColorTransform(0.5, 1, 1, 1, 8);
		final colored = new Bitmap(new BitmapData(12, 12, false, 0xFFA05028));
		colored.y = 10;
		colored.transform.colorTransform = new ColorTransform(1, 0.5, 0.5, 1, 32);
		colorParent.addChild(colored);
		final solid = new Shape();
		solid.graphics.beginFill(0xA05028);
		solid.graphics.drawRect(16, 10, 12, 12);
		solid.graphics.endFill();
		solid.transform.colorTransform = new ColorTransform(1, 0.5, 0.5, 1, 32);
		colorParent.addChild(solid);
		final mixed = new Shape();
		mixed.graphics.beginFill(0xA05028);
		mixed.graphics.drawRect(30, 10, 5, 12);
		mixed.graphics.endFill();
		final paint = new Matrix();
		paint.createGradientBox(4, 12, 0, 36, 10);
		mixed.graphics.beginGradientFill(LINEAR, [0xFFFFFF, 0xAAAAAA], [1, 1], [0, 255], paint);
		mixed.graphics.drawRect(36, 10, 4, 12);
		mixed.graphics.endFill();
		mixed.transform.colorTransform = solid.transform.colorTransform;
		colorParent.addChild(mixed);
		Lib.current.addChild(colorParent);
		final concatenated = colored.transform.concatenatedColorTransform;
		if (concatenated.redMultiplier != 1 || concatenated.redOffset != 0)
			throw "The public concatenated color transform did not start at identity.";
		concatenated.redOffset = 250;
		BitmapMaskFixture.add(Lib.current, 4, 30, false);
		BitmapMaskFixture.add(Lib.current, 4, 43, true);
		final shader = new StageBitmapShaderFixture(Lib.current, 52, 31);
		StageScale9BitmapFixture.add(Lib.current, 54, 43);
		StageScale9GradientFixture.add(Lib.current, 76, 24);
		StageScale9GradientFixture.addSpread(Lib.current, 76, 68);
		StageScale9GradientFixture.addRadial(Lib.current, 4, 64);
		StageScale9TriangleFixture.add(Lib.current, 40, 67);
		StageBlendFixture.add(Lib.current, 0, 88, MULTIPLY);
		StageBlendFixture.add(Lib.current, 52, 88, ADD);
		StageBlendFixture.add(Lib.current, 0, 126, MULTIPLY, 0.5);
		StageBlendFixture.add(Lib.current, 52, 126, ADD, 0.5);
		StageBlendFixture.add(Lib.current, 104, 88, OVERLAY);
		StageBlendFixture.add(Lib.current, 104, 126, HARDLIGHT);
		StageBlendFixture.add(Lib.current, 104, 50, DIFFERENCE);
		StageBlendFixture.add(Lib.current, 0, 164, NORMAL, 1, 1, ERASE);
		StageBlendFixture.add(Lib.current, 52, 164, NORMAL, 1, 1, ALPHA);
		StageBlendFixture.add(Lib.current, 104, 164, LAYER, 1, 1, ERASE);
		StageBlendFixture.add(Lib.current, 0, 202, NORMAL, 0.5);
		StageBlendFixture.add(Lib.current, 52, 202, LAYER, 0.5);
		StageBlendFixture.add(Lib.current, 104, 202, NORMAL, 0.5, 1, null, true);
		StageBlendFixture.add(Lib.current, 0, 240, LAYER, 1, 1, ALPHA);
		final commandBlend = StageBlendFixture.addCommands(Lib.current, 55, 240);
		final subtract = new Shape();
		subtract.graphics.beginFill(0x806040);
		subtract.graphics.drawRect(104, 240, 16, 12);
		subtract.graphics.endFill();
		subtract.graphics.overrideBlendMode(SUBTRACT);
		subtract.graphics.beginFill(0x204010);
		subtract.graphics.drawRect(104, 240, 8, 12);
		subtract.graphics.endFill();
		Lib.current.addChild(subtract);

		final gl = (@:privateAccess window.__webWindow).frame.context;
		final pixel = new Uint8Array(4);
		function check(x:Int, red:Int, green:Int, blue:Int, y:Int = 15):Void
		{
			gl.readPixels(x, gl.drawingBufferHeight - y - 1, 1, 1, RenderingContext.RGBA, RenderingContext.UNSIGNED_BYTE, pixel);
			if (Math.abs(pixel[0] - red) > 1 || Math.abs(pixel[1] - green) > 1 || Math.abs(pixel[2] - blue) > 1)
				throw 'Unexpected Stage pixel at ($x, $y). Expected ($red, $green, $blue) and read (${pixel[0]}, ${pixel[1]}, ${pixel[2]}).';
		}
		var inherited = true;
		var cached = false;
		var shaderPhase = 0;
		Signals.connectSignalTracked(cast window.onRender, _ -> {
			if (shape.graphics.__dirty || shape.graphics.__hardwareDirty || !shape.graphics.__softwareDirty)
				throw "The browser Stage did not acknowledge the solid Graphics mesh independently of the software raster.";
			check(18, 20, 48, 84, 96);
			check(70, 144, 224, 255, 96);
			check(43, 170, 51, 102, 96);
			check(95, 170, 51, 102, 96);
			check(18, 40, 54, 73, 134);
			check(70, 144, 176, 216, 134);
			check(122, 40, 96, 169, 96);
			check(122, 40, 97, 184, 134);
			check(122, 16, 32, 80, 58);
			check(18, 128, 64, 32, 172);
			check(70, 128, 64, 32, 172);
			check(122, 104, 80, 72, 172);
			check(129, 128, 64, 32, 172);
			check(18, 84, 104, 132, 210);
			check(70, 84, 104, 132, 210);
			check(122, 72, 112, 152, 210);
			check(8, 128, 64, 32, 248);
			check(18, 104, 80, 72, 248);
			check(32, 80, 96, 112, 248);
			check(108, 96, 32, 48, 244);
			check(116, 128, 96, 64, 244);
			if (shaderPhase < 3)
			{
				check(56, 51, 221, 153, 243);
				check(58, 172, 17, 34, 243);
				check(60, 119, 170, 34, 243);
				check(68, 85, 204, 68, 243);
				check(71, 172, 17, 34, 243);
			}
			else check(60, 51, 17, 119, 243);
			check(78, 204, 204, 0, 25);
			check(103, 0, 204, 204, 25);
			check(83, 223, 0, 32, 25);
			check(93, 96, 0, 159, 25);
			check(83, 32, 0, 223, 29);
			check(93, 159, 0, 96, 29);
			check(78, 204, 204, 0, 69);
			check(81, 102, 102, 102, 69);
			check(82, 98, 0, 157, 69);
			check(84, 229, 0, 26, 69);
			check(82, 96, 0, 159, 73);
			check(87, 223, 0, 32, 73);
			check(103, 0, 204, 204, 73);
			check(6, 204, 204, 0, 70);
			check(11, 225, 53, 31, 70);
			check(17, 157, 58, 99, 70);
			check(25, 66, 64, 190, 70);
			check(31, 0, 204, 204, 70);
			check(14, 158, 57, 96, 76);
			check(20, 95, 61, 160, 78);
			check(42, 204, 204, 0, 69);
			check(46, 227, 49, 82, 70);
			check(67, 0, 204, 204, 69);
			check(47, 249, 115, 24, 80);
			check(60, 68, 119, 238, 80);
			check(56, 153, 170, 17, 47);
			check(62, 102, 102, 102, 47);
			check(73, 255, 68, 51, 47);
			check(78, 68, 204, 85, 47);
			check(81, 17, 170, 153, 47);
			check(61, 68, 204, 85, 56);
			check(80, 0, 204, 68, 35);
			check(92, 0, 204, 68, 35);
			switch (shaderPhase++)
			{
				case 0:
					check(56, 255, 0, 0, 35);
					check(68, 0, 0, 255, 35);
					check(66, 240, 128, 0, 35);
					shader.parent.shader = null;
				case 1:
					check(56, 0, 204, 68, 35);
					check(68, 0, 0, 255, 35);
					check(66, 240, 128, 0, 35);
					shader.setParentTint([1, 1, 0]);
				case 2:
					check(56, 255, 255, 0, 35);
					check(68, 0, 0, 255, 35);
					shader.setParentTint([1, 0, 1]);
					shader.explicit.shader = null;
					commandBlend.graphics.clear();
					commandBlend.graphics.beginFill(0x331177);
					commandBlend.graphics.drawRect(0, 0, 10, 6);
					commandBlend.graphics.endFill();
				case 3:
					check(56, 255, 0, 255, 35);
					check(68, 255, 0, 255, 35);
				default:
			}
			if (colored.transform.concatenatedColorTransform != concatenated || concatenated.redOffset != 250)
				throw "Rendering replaced the public concatenated color transform.";
			if (inherited)
			{
				check(55, 27, 7, 7);
				check(15, 68, 41, 34);
				check(35, 68, 41, 34);
				check(75, 104, 40, 20);
				check(90, 104, 40, 20);
				check(102, 104, 40, 20);
				// An uncached Bitmap mask clips to its rectangle. When the target and the mask both cache as
				// bitmaps, Flash masks by the mask's alpha: opaque, half and transparent columns. OpenFL 9.5.2's
				// Context3D renderer clips the cached row to the rectangle too (agents/flight-gaps.md).
				for (x in [8, 18, 28]) check(x, 85, 204, 51, 34);
				check(8, 85, 204, 51, 47);
				check(18, 94, 153, 77, 47);
				check(28, 102, 102, 102, 47);
				for (y in [34, 47]) check(38, 102, 102, 102, y);
				if (!cached)
				{
					cached = true;
					solid.cacheAsBitmap = true;
					mixed.cacheAsBitmap = true;
					commandBlend.cacheAsBitmap = true;
					subtract.cacheAsBitmap = true;
					return;
				}
				inherited = false;
				ancestor.blendMode = NORMAL;
				colorParent.transform.colorTransform = new ColorTransform(0.5, 1, 1, 1);
				return;
			}
			check(15, 170, 102, 85);
			check(35, 170, 102, 85);
			check(55, 170, 119, 119);
			check(75, 96, 40, 20);
			check(90, 96, 40, 20);
			check(102, 96, 40, 20);
			if (shaderPhase < 4) return;
			window.close();
			Browser.document.body.dataset.renderEvent = "pass";
		});
	}

}
