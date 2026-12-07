import lime._internal.backend.flight.ApplicationBootstrap;
import openfl.display.Application;

class ApplicationMain
{
	static function main():Void
	{
		#if (html5 && lime_threads)
		if (js.Syntax.code("typeof window === 'undefined'")) return;
		#end
		final application = new Application();
		final metadata = new Map<String, String>();
		::foreach metadata::metadata.set(::key::, ::value::);
		::end::
		application.meta = metadata;
		final attributes:Dynamic = haxe.Json.parse(::attributes::);
		#if html5
		final canvas = js.Browser.document.createCanvasElement();
		js.Browser.document.body.appendChild(canvas);
		attributes.element = canvas;
		application.createWindow(attributes);
		ApplicationBootstrap.bind(metadata, canvas);
		#else
		application.createWindow(attributes);
		ApplicationBootstrap.bind(metadata);
		#end
		ManifestResources.load(start);
		#if sys
		Sys.exit(application.exec());
		#end
	}

	static function start():Void
	{
		ApplicationEntry.run();
	}

}
