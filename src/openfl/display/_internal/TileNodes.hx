package openfl.display._internal;

#if !flash
#if (js && flight_esm && flight >= "0.6.0")
import flight.esm.Node as NodeApi;
import flight.esm.Scene2D as SceneApi;
#elseif !(flight >= "0.6.0" && (hl || cpp))
import flight.Node as NodeApi;
import flight.Scene2D as SceneApi;
#end

/** Keeps scene child aliases owned by Flight's tile display tree. **/
@:noCompletion
class TileNodes
{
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
