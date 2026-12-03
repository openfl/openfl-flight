package openfl.display._internal;

#if openfl_flight_native_host
/** Owns one native node carrier while OpenFL exposes the typed handle to Flight. **/
@:noCompletion
class FlightDesktopNodeOwner
{
	public var node(default, null):DisplayNode;
	#if hl
	private var owner:hl.Bytes;
	#end

	public function new(node:DisplayNode)
	{
		this.node = node;
		#if hl
		owner = NodeOwnerAbi.adopt(node);
		#else
		cpp.vm.Gc.setFinalizer(this, cpp.Function.fromStaticFunction(release));
		#end
	}

	public function close():Void
	{
		if (node == null) return;
		#if hl
		NodeOwnerAbi.release(owner);
		owner = null;
		#else
		node.free();
		#end
		node = null;
	}

	#if cpp
	private static function release(owner:FlightDesktopNodeOwner):Void owner.close();
	#end
}

#if hl
private extern class NodeOwnerAbi
{
	@:hlNative("flight", "openfl_desktop_node_adopt")
	static function adopt(node:DisplayNode):hl.Bytes;

	@:hlNative("flight", "openfl_desktop_node_release")
	static function release(owner:hl.Bytes):Void;
}
#end
#end
