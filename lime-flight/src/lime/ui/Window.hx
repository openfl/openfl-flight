package lime.ui;

import flighthost.WindowHost;
import lime.app.Application;
import lime.app.Event;
import lime.graphics.RenderContext;

@:allow(lime.app.Application)
class Window
{
	public var application(default, null):Application;
	public var context(default, null):RenderContext;
	public var width(get, set):Int;
	public var height(get, set):Int;
	public var scale(get, null):Float;
	public var onClose(default, null) = new Event<Void->Void>();
	public var onFocusIn(default, null) = new Event<Void->Void>();
	public var onFocusOut(default, null) = new Event<Void->Void>();
	public var onResize(default, null) = new Event<Int->Int->Void>();

	private final host:WindowHost;
	private var requestingClose = false;

	private function new(application:Application, host:WindowHost)
	{
		this.application = application;
		this.host = host;
		context = host.operations.context();
		host.events.subscribeFocus(focused -> {
			if (focused) onFocusIn.dispatch() else onFocusOut.dispatch();
		});
		host.resized.subscribe(metrics -> onResize.dispatch(metrics.width, metrics.height));
		host.events.subscribeClose(() -> {
			context = null;
			if (!requestingClose) onClose.dispatch();
		});
	}

	public function close():Void
	{
		if (host.events.closed || requestingClose) return;
		requestingClose = true;
		try
		{
			onClose.dispatch();
			if (!onClose.canceled) host.operations.close();
		}
		catch (error:haxe.Exception)
		{
			requestingClose = false;
			throw error;
		}
		requestingClose = false;
	}

	public function resize(width:Int, height:Int):Void host.operations.resize(width, height);

	private inline function get_width():Int return host.operations.measure().width;
	private inline function get_height():Int return host.operations.measure().height;
	private inline function get_scale():Float return host.operations.measure().scale;

	private function set_width(value:Int):Int
	{
		resize(value, height);
		return width;
	}

	private function set_height(value:Int):Int
	{
		resize(width, value);
		return height;
	}
}
