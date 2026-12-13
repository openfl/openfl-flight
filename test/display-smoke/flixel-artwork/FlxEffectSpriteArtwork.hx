import flixel.FlxG;
import flixel.FlxState;
import openfl.display.Bitmap;
import openfl.display.BitmapData;
import openfl.events.Event;
import openfl.geom.Rectangle;
import sys.FileSystem;
import sys.io.File;

/** Native artwork launcher for the pinned FlxEffectSprite project's Main. **/
@:access(flixel.FlxGame)
class FlxEffectSpriteArtwork extends Main
{
	private final commandFile = Sys.getEnv("OPENFL_FLIXEL_ARTWORK_STEP");
	private final marker = new BitmapData(72, 8, false);
	private final cell = new Rectangle(0, 0, 4, 8);
	private var target = 1;
	private var updates = 0;
	private var draws = 0;

	public function new()
	{
		super();
		if (commandFile == null) throw "Missing FlxEffectSprite artwork step file.";
		FlxG.signals.preStateCreate.add(prepare);
	}

	private function prepare(state:FlxState):Void
	{
		if (!Std.isOfType(state, PlayState)) return;
		FlxG.signals.preStateCreate.remove(prepare);
		FlxG.random.initialSeed = 98317;
		final game = FlxG.game;
		// Leave the splash on its usual clock. Once the demo starts, run one
		// authored 60 Hz step per game draw, even if presentation runs slower.
		game.getTimer = () -> game._startTime + game._total + 17;
		game._maxAccumulation = game._stepMS;
		FlxG.signals.postUpdate.add(() -> updates++);
		FlxG.signals.postDraw.add(present);
		final witness = new Bitmap(marker);
		witness.x = 548;
		witness.y = 4;
		game.stage.addChild(witness);
		game.stage.addEventListener(Event.ENTER_FRAME, advance, false, 1000);
	}

	private function advance(event:Event):Void
	{
		if (!FlxG.vcr.paused || !FileSystem.exists(commandFile)) return;
		final next = Std.parseInt(StringTools.trim(File.getContent(commandFile)));
		FileSystem.deleteFile(commandFile);
		if (next == null || next <= updates || next > 255) throw "Invalid FlxEffectSprite artwork step.";
		target = next;
		FlxG.vcr.paused = false;
	}

	private function present():Void
	{
		draws++;
		if (updates != target) return;
		FlxG.vcr.paused = true;
		// The marker lives above the artwork and encodes both counters in the
		// presented frame. An update log can lead the displayed frame.
		marker.lock();
		fillCell(0, 0xFFFF00FF);
		fillCell(68, 0xFF00FF00);
		final bits = (updates << 8) | draws;
		for (i in 0...16)
			fillCell(4 + i * 4, (bits & (1 << i)) == 0 ? 0xFF000000 : 0xFFFFFFFF);
		marker.unlock();
	}

	private function fillCell(x:Int, color:Int):Void
	{
		cell.x = x;
		marker.fillRect(cell, color);
	}
}
