package openfl.display;

#if !flash
import openfl.geom.Rectangle;
#if openfl_flight_web
import openfl.geom.Matrix;
import js.lib.WeakMap;
#end
#if (!lime_flight && lime)
import lime.graphics.DOMRenderContext;
#end
#if (js && html5)
import js.html.Element;
#end

#if !openfl_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
@:allow(openfl.display)
@:access(openfl.display.DisplayObject)
class DOMRenderer extends DisplayObjectRenderer
{
	@SuppressWarnings("checkstyle:Dynamic")
	public var element:#if (!lime_flight && lime) DOMRenderContext #else Dynamic #end;

	#if openfl_flight_web
	private final __containers = new WeakMap<Element>();
	private var __renderObject:DisplayObject;
	private var __renderMatrix:Matrix;

	private function __beginRenderEvent(object:DisplayObject, matrix:Matrix):Element
	{
		__renderObject = object;
		__renderMatrix = matrix;
		var container = __containers.get(object);
		if (container == null)
		{
			container = js.Browser.document.createDivElement();
			container.style.position = "absolute";
			__containers.set(object, container);
		}
		return container;
	}

	private function __clearContainer(object:DisplayObject):Void
	{
		final container = __containers.get(object);
		if (container != null) container.remove();
		__containers.delete(object);
	}

	private function __endRenderEvent():Void
	{
		__renderObject = null;
		__renderMatrix = null;
	}
	#end
	@:noCompletion private var __canvasRenderer:CanvasRenderer;
	@:noCompletion private var __clipRects:Array<Rectangle>;
	@:noCompletion private var __currentClipRect:Rectangle;
	@:noCompletion private var __numClipRects:Int;
	@:noCompletion private var __transformOriginProperty:String;
	@:noCompletion private var __transformProperty:String;
	@:noCompletion private var __vendorPrefix:String;
	@:noCompletion private var __z:Int;

	@SuppressWarnings("checkstyle:Dynamic")
	@:noCompletion private function new(element:#if (!lime_flight && lime) DOMRenderContext #else Dynamic #end)
	{
		super();
		this.element = element;
		__clipRects = [];
		#if (!lime_flight && lime)
		__type = DOM;
		#end
	}

	public function applyStyle(parent:DisplayObject, childElement:#if (js && html5 && !display) Element #else Dynamic #end):Void
	{
		#if openfl_flight_web
		if (__renderObject == null || childElement == null || parent == null) return;
		var container = __containers.get(__renderObject);
		if (childElement.parentElement != container) container.appendChild(childElement);
		var matrix = parent == __renderObject ? __renderMatrix : parent.__getRenderTransform();
		childElement.style.position = "absolute";
		childElement.style.transformOrigin = "0 0";
		childElement.style.transform = 'matrix(${matrix.a},${matrix.b},${matrix.c},${matrix.d},${matrix.tx},${matrix.ty})';
		childElement.style.opacity = Std.string(parent.alpha);
		childElement.style.visibility = parent.visible ? "visible" : "hidden";
		#end
	}

	public function clearStyle(childElement:#if (js && html5 && !display) Element #else Dynamic #end):Void
	{
		#if openfl_flight_web
		if (childElement != null) childElement.remove();
		#end
	}

	@:noCompletion private function __applyStyle(displayObject:DisplayObject, setTransform:Bool, setAlpha:Bool, setClip:Bool):Void {}
	#if (js && html5)
	@:noCompletion private function __initializeElement(displayObject:DisplayObject, element:Element):Void {}
	#end
	@:noCompletion private function __renderDrawable(object:IBitmapDrawable):Void {}
	@:noCompletion private function __renderDrawableClear(object:IBitmapDrawable):Void {}
	@:noCompletion private function __updateClip(displayObject:DisplayObject):Void {}
}
#else
typedef DOMRenderer = Dynamic;
#end
