package openfl.display._internal;

#if openfl_flight_native_host
import flight.FlightNode;
import haxe.ds.IntMap;
import openfl.display.Bitmap;
import openfl.display.BlendMode;
import openfl.display.DisplayObject;
import openfl.geom.Matrix;
import openfl.geom.Rectangle;

/** Borrows display nodes and releases the owned results of Flight's tree operations. **/
@:noCompletion
@:unreflective
@:access(openfl.display.DisplayObject)
@:access(openfl.display.Bitmap)
class FlightDesktopDisplayNodes
{
	public static inline function addNodeChildAt(parent:DisplayNode, child:DisplayNode, index:Int):Void
		FlightNode.freeNullable(flight.Node.addNodeChildAt(parent, child, index));

	public static inline function removeNodeChild(parent:DisplayNode, child:DisplayNode):Void
		FlightNode.freeNullable(flight.Node.removeNodeChild(parent, child));

	public static inline function setNodeChildIndex(parent:DisplayNode, child:DisplayNode, index:Int):Void
		flight.Node.setNodeChildIndex(parent, child, index);

	public static inline function swapNodeChildren(parent:DisplayNode, first:DisplayNode, second:DisplayNode):Void
		flight.Node.swapNodeChildren(parent, first, second);

	public static inline function swapNodeChildrenAt(parent:DisplayNode, first:Int, second:Int):Void
		flight.Node.swapNodeChildrenAt(parent, first, second);

	public static function getWorldTransform(node:DisplayNode):Matrix
	{
		final native = flight.Node.getNodeWorldMatrix(node);
		final result = new Matrix(native.a, native.b, native.c, native.d, native.tx, native.ty);
		flight.Geometry.freeMatrix(native);
		return result;
	}

	public static function setLocalTransform(node:DisplayNode, matrix:Matrix):Void
	{
		final native = flight.Geometry.createMatrix(matrix.a, matrix.b, matrix.c, matrix.d, matrix.tx, matrix.ty);
		flight.Node.setNodeLocalMatrix(node, native);
		flight.Geometry.freeMatrix(native);
	}

	public static function setClip(node:DisplayNode, rectangle:Rectangle):Void
	{
		final clip = rectangularClip(rectangle);
		flight.Scene2D.setNode2dClip(node, clip);
		if (clip != null) flight.Clip.freeClipRegionRef(clip);
	}

	public static function prepareFrame(source:DisplayObject, ?renderEvents:IntMap<DisplayObject>
		, ?graphicsFrame:FlightDesktopGraphicsFrame):Void
	{
		if (source.__isMask) return;
		if (source.visible && source.__graphics != null) graphicsFrame?.track(source.__graphics);
		if (renderEvents != null && source.__customRenderEvent != null) FlightDesktopRenderEvents.prepare(source, renderEvents);
		final bitmap = Std.downcast(source, Bitmap);
		if (bitmap != null) bitmap.__syncDesktopShader();
		final mask = source.__mask;
		if (mask != null && alphaMaskOf(source) != null)
		{
			// The cache composite applies the mask by alpha, so only the scroll rectangle clips.
			setClip(source.__flightNode, source.__scrollRect);
		}
		else if (mask != null)
		{
			final clip = rectangularClip(source.__scrollRect);
			final applied = FlightDesktopGraphics.applyMask(source.__flightNode, mask.__flightNode, clip, mask.parent == null);
			if (clip != null) flight.Clip.freeClipRegionRef(clip);
			if (!applied) throw new haxe.Exception("Flight could not apply the display object's mask.");
		}
		if (source.__children != null)
			for (child in source.__children)
				prepareFrame(child, renderEvents , graphicsFrame);
	}

	/** Returns the mask that applies by alpha: Flash masks a cached object by a cached mask's alpha channel. **/
	public static function alphaMaskOf(source:DisplayObject):DisplayObject
	{
		final mask = source.__mask;
		return mask != null && source.cacheAsBitmap && mask.cacheAsBitmap ? mask : null;
	}

	private static function rectangularClip(rectangle:Rectangle):flight.ClipRegion
	{
		if (rectangle == null) return null;
		final bounds = flight.Geometry.createRectangle(rectangle.x, rectangle.y, rectangle.width, rectangle.height);
		final clip = flight.Clip.createClipRegionFromRectangle(bounds);
		flight.Geometry.freeRectangle(bounds);
		return clip;
	}

	public static function overlaps(first:DisplayNode, second:DisplayNode):Bool
	{
		final rectangle = flight.Geometry.createRectangle(0, 0, 0, 0);
		flight.Interaction.getNode2dOverlapRectangle(rectangle, first, second);
		final overlaps = rectangle.width > 0 && rectangle.height > 0;
		flight.Geometry.freeRectangle(rectangle);
		return overlaps;
	}

	public static function setBlendMode(node:DisplayNode, blendMode:BlendMode):Void
	{
		if (blendMode == SUBTRACT)
		{
			FlightDesktopTiles.subtract(node);
			return;
		}
		// Flight's wire values match its closed blend-mode table, not OpenFL's enum.
		final mode = switch (blendMode)
		{
			case ADD: 0;
			case DARKEN: 1;
			case LIGHTEN: 2;
			case MULTIPLY: 3;
			case SCREEN: 5;
			default: 4;
		};
		node.setNode2dBlendMode(mode, blendMode != null && blendMode != NORMAL);
	}
}
#end
