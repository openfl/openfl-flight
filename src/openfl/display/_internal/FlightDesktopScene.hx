package openfl.display._internal;

#if openfl_flight_desktop_scene
import flight.FlightNode;

#if hl
private typedef SceneHandle = hl.Bytes;
#else
private typedef SceneHandle = cpp.Star<cpp.Void>;
#end

/** Owns a native Flight Scene2D and the handle to its display root. */
@:noCompletion
@:unreflective
class FlightDesktopScene
{
	public var root(default, null):FlightNode;
	private var scene:SceneHandle;

	public function new(width:Float, height:Float)
	{
		scene = DesktopSceneAbi.create();
		root = DesktopSceneAbi.getRoot(scene);
		if (root == null)
		{
			close();
			throw new haxe.Exception("Flight could not create the desktop scene root.");
		}
		resize(width, height);
	}

	public function resize(width:Float, height:Float):Void
	{
		if (scene == null) throw new haxe.Exception("The Flight desktop scene is closed.");
		DesktopSceneAbi.resize(scene, width, height);
	}

	/** Transfers the root handle while the native scene retains its own node reference. **/
	public function takeRoot():FlightNode
	{
		final node = root;
		root = null;
		return node;
	}

	public function close():Void
	{
		if (scene == null) return;
		if (root != null) root.free();
		root = null;
		DesktopSceneAbi.free(scene);
		scene = null;
	}

	public static inline function createClear(color:Null<Int>):SceneHandle
		return color == null ? null : DesktopSceneAbi.createClear(color);

	public static inline function freeClear(clear:SceneHandle):Void
		if (clear != null) DesktopSceneAbi.freeClear(clear);
}

#if cpp
@:include("openfl_desktop_scene.h")
#end
private extern class DesktopSceneAbi
{
	#if hl @:hlNative("flight", "flight_create_scene2d") #else @:native("flight_create_scene2d") #end
	static function create():SceneHandle;

	#if hl @:hlNative("flight", "openfl_desktop_scene_root") #else @:native("openfl_desktop_scene_root") #end
	static function getRoot(scene:SceneHandle):FlightNode;

	#if hl @:hlNative("flight", "flight_set_scene2d_size") #else @:native("flight_set_scene2d_size") #end
	static function resize(scene:SceneHandle, width:Float, height:Float):Void;

	#if hl @:hlNative("flight", "openfl_desktop_scene_free") #else @:native("flight_free_scene2_d_ref") #end
	static function free(scene:SceneHandle):Void;

	#if hl @:hlNative("flight", "openfl_desktop_scene_clear") #else @:native("openfl_desktop_scene_clear") #end
	static function createClear(color:Int):SceneHandle;

	#if hl @:hlNative("flight", "openfl_desktop_scene_clear_free") #else @:native("openfl_desktop_scene_clear_free") #end
	static function freeClear(clear:SceneHandle):Void;
}
#end
