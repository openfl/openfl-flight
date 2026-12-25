::if coupled::
import lime._internal.backend.flight.ApplicationBootstrap;
import openfl.display.Application;
::else::
import lime.ui.WindowAttributes;
::end::

class ApplicationMain
{
	static function main():Void
	{
		#if (html5 && lime_threads)
		if (js.Syntax.code("typeof window === 'undefined'")) return;
		#end
		final metadata = new Map<String, String>();
		::foreach metadata::metadata.set(::key::, ::value::);
		::end::
		::if coupled::
		final application = new Application();
		application.meta = metadata;
		final attributes:Dynamic = haxe.Json.parse(::attributes::);
		#if html5
		// The window goes in a content element, as on Lime's HTML5 template. A window of width 0 and height 0 fills
		// it, and the element fills the page, so the window measures the page and follows the browser's resizes
		final content = js.Browser.document.createDivElement();
		if ((attributes.width ?? 0) == 0 && (attributes.height ?? 0) == 0)
			content.style.cssText = "position:fixed;left:0;top:0;width:100%;height:100%;overflow:hidden;";
		js.Browser.document.body.appendChild(content);
		attributes.element = content;
		application.createWindow(attributes);
		final canvas:js.html.CanvasElement = cast content.querySelector("canvas");
		canvas.focus();
		::if stockOpenFL::
		application.exec();
		::else::
		ApplicationBootstrap.bind(metadata, canvas);
		::end::
		#else
		application.createWindow(attributes);
		::if stockOpenFL::
		// stock OpenFL makes its stage from the window itself, as on Lime
		::else::
		ApplicationBootstrap.bind(metadata);
		::end::
		#end
		ManifestResources.load(start);
		#if sys
		Sys.exit(application.exec());
		#end
		::else::
		ManifestResources.init();
		final application = ApplicationEntry.create();
		application.meta = metadata;
		final windows:Array<WindowAttributes> = haxe.Json.parse(::attributes::);
		for (attributes in windows)
		{
			final window = application.createWindow(attributes);
			#if sys
			if (window == null && application.window == null) Sys.exit(application.exec());
			#end
		}
		ManifestResources.preload(application.preloader);
		final result = application.exec();
		#if sys
		Sys.exit(result);
		#end
		::end::
	}

	::if coupled::
	static function start():Void
	{
		ApplicationEntry.run();
	}
	::end::

}
