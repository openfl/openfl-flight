package openfl.display._internal;

#if openfl_flight_desktop_graphics_frame
import openfl.display.Graphics;

/** Matches native render results with the Graphics revisions prepared for the frame. **/
@:noCompletion
@:access(openfl.display.Graphics)
class FlightDesktopGraphicsFrame
{
	#if openfl_flight_desktop_graphics_render_paths
	private static inline var RASTER = 2;
	#end

	private final pending:Array<{graphics:Graphics, revision:Int}> = [];
	private var active = false;

	public function new() {}

	public function track(graphics:Graphics):Void
	{
		if (graphics.__visible && graphics.__hardwareDirty) pending.push({graphics: graphics, revision: graphics.__renderRevision});
	}

	public function begin():Void
	{
		if (pending.length == 0) return;
		GraphicsFrameAbi.begin();
		active = true;
	}

	public function end(rendered:Bool):Void
	{
		if (!active) return;
		active = false;
		try
		{
			if (rendered)
			{
				for (entry in pending)
				{
					final graphics = entry.graphics;
					if (graphics.__renderRevision != entry.revision) continue;
					final node = graphics.__scale9Root ?? graphics.__segmentRoot ?? graphics.__flightShape;
					#if openfl_flight_desktop_graphics_render_paths
					final paths = GraphicsFrameAbi.renderPaths(node);
					if (paths != 0) graphics.__acknowledgeRender((paths & RASTER) != 0, true);
					#else
					if (GraphicsFrameAbi.wasDrawn(node)) graphics.__acknowledgeRender(false, true);
					#end
				}
			}
		}
		catch (error:Dynamic)
		{
			GraphicsFrameAbi.end();
			throw error;
		}
		GraphicsFrameAbi.end();
	}
}

#if cpp
@:include("openfl_desktop_tiles.h")
#end
private extern class GraphicsFrameAbi
{
	#if hl @:hlNative("flight", "openfl_desktop_graphics_begin_frame") #else @:native("openfl_desktop_graphics_begin_frame") #end
	static function begin():Void;

	#if openfl_flight_desktop_graphics_render_paths
	#if hl @:hlNative("flight", "openfl_desktop_graphics_render_paths") #else @:native("openfl_desktop_graphics_render_paths") #end
	static function renderPaths(node:DisplayNode):Int;
	#else
	#if hl @:hlNative("flight", "openfl_desktop_graphics_was_drawn") #else @:native("openfl_desktop_graphics_was_drawn") #end
	static function wasDrawn(node:DisplayNode):Bool;
	#end

	#if hl @:hlNative("flight", "openfl_desktop_graphics_end_frame") #else @:native("openfl_desktop_graphics_end_frame") #end
	static function end():Void;
}
#end
