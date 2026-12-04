package openfl.utils._internal;

#if (js && flight_esm && !(!lime_flight && lime))
import haxe.Unserializer;
import openfl.display.Bitmap;
import openfl.display.BitmapData;
import openfl.display.DisplayObject;
import openfl.display.MovieClip;
import openfl.display.Scene;
import openfl.display.Shape;
import openfl.display.Timeline;
import openfl.geom.ColorTransform;
import openfl.geom.Matrix;

/** Reads the data-only browser bundles produced by the OpenFL SWFLite exporter. **/
@:noCompletion
class FlightSWFLiteLibrary
{
	public static inline final TYPE = "swf.exporters.swflite.SWFLiteLibrary";

	private final symbols:Map<Int, SWFRecord>;
	private final creating:Map<SWFRecord, Bool> = [];
	private final byName:Map<String, SWFRecord> = [];
	private final root:SWFRecord;
	private final frameRate:Float;
	private final loadedBitmap:String->BitmapData;

	public function new(data:String, loadedBitmap:String->BitmapData)
	{
		final decoder = new Unserializer(data);
		decoder.setResolver({
			resolveClass: name -> switch (name)
			{
				case "swf.exporters.swflite.SWFLite", "swf.exporters.swflite.ShapeSymbol", "swf.exporters.swflite.BitmapSymbol",
					"swf.exporters.swflite.SpriteSymbol", "swf.exporters.swflite.timeline.Frame", "swf.exporters.swflite.timeline.FrameObject":
					SWFRecord;
				case "openfl.geom.Matrix": Matrix;
				case "openfl.geom.ColorTransform": ColorTransform;
				default: null;
			},
			resolveEnum: name -> switch (name)
			{
				case "swf.exporters.core.ShapeCommand": ShapeCommand;
				case "swf.exporters.swflite.timeline.FrameObjectType": FrameObjectType;
				default: null;
			}
		});
		final library:SWFRecord = decoder.unserialize();
		symbols = library.symbols;
		root = library.root;
		frameRate = library.frameRate;
		this.loadedBitmap = loadedBitmap;
		for (symbol in symbols)
			if (symbol.className != null) byName.set(symbol.className, symbol);
	}

	public function exists(id:String):Bool
	{
		final symbol = id == "" ? root : byName.get(id);
		return symbol != null && symbol.frames != null;
	}

	public function listMovieClips():Array<String>
	{
		return [for (name in byName.keys()) if (exists(name)) name];
	}

	public function getMovieClip(id:String):MovieClip
	{
		final symbol = id == "" ? root : byName.get(id);
		return symbol == null || symbol.frames == null ? null : createMovieClip(symbol);
	}

	private function createMovieClip(symbol:SWFRecord):MovieClip
	{
		if (creating.exists(symbol)) throw new haxe.Exception("Circular SWFLite symbol");
		creating.set(symbol, true);
		var result;
		try result = MovieClip.fromTimeline(new SWFTimeline(symbol.frames, frameRate, createDisplayObject)) catch (error:Dynamic)
		{
			creating.remove(symbol);
			throw error;
		}
		creating.remove(symbol);
		return result;
	}

	private function createDisplayObject(id:Int):DisplayObject
	{
		final symbol = symbols.get(id);
		if (symbol == null) return null;
		if (symbol.frames != null) return createMovieClip(symbol);
		if (symbol.path != null) return new Bitmap(loadedBitmap(symbol.path));
		if (symbol.commands == null) return null;

		final shape = new Shape();
		final graphics = shape.graphics;
		for (command in symbol.commands)
		{
			switch (command)
			{
				case BeginBitmapFill(bitmap, matrix, repeat, smooth):
					final source = symbols.get(bitmap);
					final data = source == null ? null : loadedBitmap(source.path);
					if (data != null) graphics.beginBitmapFill(data, matrix, repeat, smooth);
				case BeginFill(color, alpha): graphics.beginFill(color, alpha);
				case BeginGradientFill(type, colors, alphas, ratios, matrix, spread, interpolation, focalPoint):
					graphics.beginGradientFill(cast type, colors, alphas, ratios, matrix, cast spread, cast interpolation, focalPoint);
				case CurveTo(cx, cy, x, y): graphics.curveTo(cx, cy, x, y);
				case EndFill: graphics.endFill();
				case LineStyle(thickness, color, alpha, pixelHinting, scaleMode, caps, joints, miterLimit):
					graphics.lineStyle(thickness, color == null ? 0 : color, alpha == null ? 1 : alpha, pixelHinting == true,
						cast scaleMode, cast caps, cast joints, miterLimit == null ? 3 : miterLimit);
				case LineTo(x, y): graphics.lineTo(x, y);
				case MoveTo(x, y): graphics.moveTo(x, y);
			}
		}
		return shape;
	}
}

private class SWFRecord
{
	public var symbols:Map<Int, SWFRecord>;
	public var root:SWFRecord;
	public var frameRate:Float;
	public var name:String;
	public var className:String;
	public var path:String;
	public var frames:Array<SWFRecord>;
	public var commands:Array<ShapeCommand>;
	public var objects:Array<SWFRecord>;
	public var symbol:Int;
	public var id:Int;
	public var type:FrameObjectType;
	public var matrix:Matrix;
	public var colorTransform:ColorTransform;
	public var depth:Int;
	public var clipDepth:Int;
}

private enum ShapeCommand
{
	BeginBitmapFill(bitmap:Int, matrix:Matrix, repeat:Bool, smooth:Bool);
	BeginFill(color:Int, alpha:Float);
	BeginGradientFill(type:String, colors:Array<Int>, alphas:Array<Float>, ratios:Array<Int>, matrix:Matrix, spread:String, interpolation:String,
		focalPoint:Float);
	CurveTo(cx:Float, cy:Float, x:Float, y:Float);
	EndFill;
	LineStyle(thickness:Null<Float>, color:Null<Int>, alpha:Null<Float>, pixelHinting:Null<Bool>, scaleMode:String, caps:String, joints:String,
		miterLimit:Null<Float>);
	LineTo(x:Float, y:Float);
	MoveTo(x:Float, y:Float);
}

private enum FrameObjectType
{
	CREATE;
	UPDATE;
	DESTROY;
}

private class SWFTimeline extends Timeline
{
	private final frames:Array<SWFRecord>;
	private final createDisplayObject:Int->DisplayObject;
	private final instances:Map<Int, {object:DisplayObject, depth:Int, clipDepth:Int, linked:Bool}> = [];
	private var clip:MovieClip;
	private var renderedFrame = 0;

	public function new(frames:Array<SWFRecord>, rate:Float, create:Int->DisplayObject)
	{
		super();
		this.frames = frames;
		this.frameRate = rate;
		createDisplayObject = create;
		scenes = [new Scene("", [], frames.length)];
	}

	override public function attachMovieClip(movieClip:MovieClip):Void
	{
		clip = movieClip;
		enterFrame(1);
	}

	override public function enterFrame(frame:Int):Void
	{
		if (frame < renderedFrame)
		{
			for (id in [for (id in instances.keys()) id]) remove(id);
			renderedFrame = 0;
		}
		while (renderedFrame < frame && renderedFrame < frames.length)
		{
			final objects = frames[renderedFrame++].objects;
			if (objects != null)
				for (placement in objects) apply(placement);
		}
		final ordered = [for (entry in instances) entry];
		ordered.sort((left, right) -> left.depth - right.depth);
		var mask:DisplayObject = null;
		var maskDepth = 0;
		for (entry in ordered)
		{
			entry.object.mask = mask != null && entry.depth <= maskDepth ? mask : null;
			if (entry.clipDepth > entry.depth)
			{
				mask = entry.object;
				maskDepth = entry.clipDepth;
			}
			if (entry.object.parent == clip) clip.setChildIndex(entry.object, clip.numChildren - 1);
		}
	}

	private function apply(placement:SWFRecord):Void
	{
		if (placement.type == DESTROY)
		{
			remove(placement.id);
			return;
		}
		if (placement.type == CREATE)
		{
			remove(placement.id);
			final object = createDisplayObject(placement.symbol);
			if (object == null) return;
			final name = placement.name;
			final linked = name != null && name != "" && !js.Syntax.code("({0} in {1})", name, clip);
			if (name != null && name != "") object.name = name;
			if (linked) Reflect.setField(clip, name, object);
			instances.set(placement.id, {object: object, depth: placement.depth, clipDepth: placement.clipDepth, linked: linked});
			clip.addChild(object);
		}
		final entry = instances.get(placement.id);
		if (entry == null) return;
		if (placement.matrix != null) entry.object.transform.matrix = placement.matrix;
		if (placement.colorTransform != null) entry.object.transform.colorTransform = placement.colorTransform;
	}

	private function remove(id:Int):Void
	{
		final entry = instances.get(id);
		if (entry == null) return;
		instances.remove(id);
		if (entry.linked && Reflect.field(clip, entry.object.name) == entry.object) Reflect.deleteField(clip, entry.object.name);
		if (entry.object.parent == clip) clip.removeChild(entry.object);
	}
}
#end
