package lime.ui;

import lime.graphics.RenderContextAttributes;

typedef WindowAttributes =
{
	@:optional public var allowHighDPI:Bool;
	@:optional public var alwaysOnTop:Bool;
	#if (lime >= "8.4.0-rc.1")
	/** Preferred native window appearance; omitted attributes retain platform defaults. **/
	@:optional public var appearance:WindowAppearance;
	#end
	@:optional public var borderless:Bool;
	@:optional public var context:RenderContextAttributes;
	#if (lime >= "8.4.0-rc.1")
	/**
		The display to open the window on, as an index of `System.getDisplay()`. The window is centered
		on it unless `x` and `y` are given, and a fullscreen window fills it. A display that isn't
		connected opens the window on the primary display. Desktop native targets only.
	**/
	@:optional public var display:Int;
	#end
	@:optional public var element:#if (js && html5 && !doc_gen) js.html.Element #else Dynamic #end;
	@:optional public var frameRate:Float;
	@:optional public var fullscreen:Bool;
	@:optional public var height:Int;
	@:optional public var hidden:Bool;
	@:optional public var maximized:Bool;
	@:optional public var minimized:Bool;
	@:optional public var parameters:Dynamic;
	@:optional public var resizable:Bool;
	#if (lime >= "8.4.0-rc.1")
	/**
		Whether to make the window transparent, so pixels drawn with alpha below
		1 show what is behind it. `false` by default. `Window.transparent` says
		whether it was made so, and where it can't be.
	**/
	@:optional public var transparent:Bool;
	#end
	@:optional public var title:String;
	@:optional public var width:Int;
	@:optional public var x:Int;
	@:optional public var y:Int;
}
