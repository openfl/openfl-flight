package openfl.display._internal;

#if !flash
import openfl.geom.ColorTransform;
import openfl.geom.Rectangle;
import openfl.display.BlendMode;
#if (js && flight_esm && flight >= "0.6.0")
import flight.esm.Adjustments as AdjustmentsApi;
import flight.esm.Clip as ClipApi;
import flight.esm.Node as NodeApi;
import flight.esm.Scene2D as SceneApi;
#elseif !(flight >= "0.6.0" && (hl || cpp))
import flight.Adjustments as AdjustmentsApi;
import flight.Clip as ClipApi;
import flight.Node as NodeApi;
import flight.Scene2D as SceneApi;
#end

typedef TileRenderOptions =
{
	var alphaEnabled:Bool;
	var blendModeEnabled:Bool;
	var colorTransformEnabled:Bool;
}

/** Keeps scene child aliases owned by Flight's tile display tree. **/
@:noCompletion
@:access(openfl.geom.ColorTransform)
class TileNodes
{
	public static function combineColor(parent:ColorTransform, local:ColorTransform):ColorTransform
	{
		if (parent == null) return local;
		if (local == null) return parent;
		final combined = parent.__clone();
		combined.concat(local);
		return combined;
	}

	public static function setColor(node:DisplayNode, color:ColorTransform):Void
	{
		#if openfl_flight_desktop_tiles
		if (color == null || color.__isDefault(false)) FlightDesktopTiles.color(node, false, 1, 1, 1, 1, 0, 0, 0, 0);
		else FlightDesktopTiles.color(node, true, color.redMultiplier, color.greenMultiplier, color.blueMultiplier, color.alphaMultiplier,
			color.redOffset / 255, color.greenOffset / 255, color.blueOffset / 255, color.alphaOffset / 255);
		#elseif !(flight >= "0.6.0" && (hl || cpp))
		final adjustment = color == null || color.__isDefault(false) ? null : AdjustmentsApi.createColorScaleBiasAdjustment({
			redScale: color.redMultiplier,
			greenScale: color.greenMultiplier,
			blueScale: color.blueMultiplier,
			alphaScale: color.alphaMultiplier,
			redBias: color.redOffset / 255,
			greenBias: color.greenOffset / 255,
			blueBias: color.blueOffset / 255,
			alphaBias: color.alphaOffset / 255
		});
		NodeApi.setNodeColorAdjustments(node, adjustment == null ? null : [cast adjustment]);
		#end
	}

	public static function setAppearance(node:DisplayNode, alpha:Float, blendMode:BlendMode, visible:Bool, options:TileRenderOptions):Void
	{
		final renderAlpha = options == null || options.alphaEnabled ? alpha : 1.0;
		final renderBlend = options != null && !options.blendModeEnabled ? null : blendMode;
		// The reference culls zero-alpha tiles before checking tileAlphaEnabled.
		final renderVisible = visible && alpha > 0;
		#if (flight >= "0.6.0" && (hl || cpp))
		node.node2dAlpha = cast renderAlpha;
		node.node2dVisible = renderVisible;
		#if openfl_flight_desktop_tiles
		if (renderBlend == SUBTRACT)
		{
			FlightDesktopTiles.subtract(node);
			return;
		}
		#end
		final mode = switch (renderBlend)
		{
			case null: -1;
			case ADD: 0;
			case DARKEN: 1;
			case LIGHTEN: 2;
			case MULTIPLY: 3;
			case SCREEN: 5;
			default: 4;
		};
		node.setNode2dBlendMode(mode, mode >= 0);
		#else
		node.alpha = renderAlpha;
		node.blendMode = #if openfl_flight_web renderBlend == SUBTRACT ? cast "Subtract" : renderBlend #else renderBlend #end;
		node.visible = renderVisible;
		#end
	}

	public static function setClip(node:DisplayNode, width:Int, height:Int):Void
	{
		#if (flight >= "0.6.0" && (hl || cpp))
		final rect = flight.Geometry.createRectangle(0, 0, width, height);
		final clip = flight.Clip.createClipRegionFromRectangle(rect);
		flight.Geometry.freeRectangle(rect);
		flight.Scene2D.setNode2dClip(node, clip);
		flight.Clip.freeClipRegionRef(clip);
		flight.Node.invalidateNodeAppearance(node);
		#else
		final previousClip = node.clip;
		node.clip = ClipApi.createClipRegionFromRectangle(cast new Rectangle(0, 0, width, height));
		if (previousClip != null) ClipApi.releaseClipRegion(previousClip);
		NodeApi.invalidateNodeAppearance(node);
		#end
	}

	public static inline function createContainer():DisplayNode
	{
		#if (flight >= "0.6.0" && (hl || cpp))
		return flight.Scene2D.createDisplayObject();
		#else
		return SceneApi.createDisplayObject();
		#end
	}

	public static inline function add(parent:DisplayNode, child:DisplayNode):Void
	{
		#if (flight >= "0.6.0" && (hl || cpp))
		flight.FlightNode.freeNullable(flight.Node.addNodeChild(parent, child));
		#else
		NodeApi.addNodeChild(parent, child);
		#end
	}

	public static inline function addAt(parent:DisplayNode, child:DisplayNode, index:Int):Void
	{
		#if (flight >= "0.6.0" && (hl || cpp))
		flight.FlightNode.freeNullable(flight.Node.addNodeChildAt(parent, child, index));
		#else
		NodeApi.addNodeChildAt(parent, child, index);
		#end
	}

	public static inline function remove(parent:DisplayNode, child:DisplayNode):Void
	{
		#if (flight >= "0.6.0" && (hl || cpp))
		flight.FlightNode.freeNullable(flight.Node.removeNodeChild(parent, child));
		#else
		NodeApi.removeNodeChild(parent, child);
		#end
	}

	public static inline function setChildIndex(parent:DisplayNode, child:DisplayNode, index:Int):Void
	{
		#if (flight >= "0.6.0" && (hl || cpp))
		flight.Node.setNodeChildIndex(parent, child, index);
		#else
		NodeApi.setNodeChildIndex(parent, child, index);
		#end
	}

	public static inline function swapChildren(parent:DisplayNode, first:DisplayNode, second:DisplayNode):Void
	{
		#if (flight >= "0.6.0" && (hl || cpp))
		flight.Node.swapNodeChildren(parent, first, second);
		#else
		NodeApi.swapNodeChildren(parent, first, second);
		#end
	}

	public static inline function swapChildrenAt(parent:DisplayNode, first:Int, second:Int):Void
	{
		#if (flight >= "0.6.0" && (hl || cpp))
		flight.Node.swapNodeChildrenAt(parent, first, second);
		#else
		NodeApi.swapNodeChildrenAt(parent, first, second);
		#end
	}
}
#end
