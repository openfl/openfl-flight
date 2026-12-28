#if macro
import haxe.macro.Context;
#end
::if coupled::
#if !macro
import lime._internal.backend.flight.ApplicationBootstrap;
import openfl.display.Application;
#end
::else::
import lime.ui.WindowAttributes;
::end::

class ApplicationMain
{
	#if !macro
	static function main():Void
	{
		#if (html5 && lime_threads)
		if (js.Syntax.code("typeof window === 'undefined'")) return;
		#end
		final metadata = new Map<String, String>();
		::foreach metadata::metadata.set(::key::, ::value::);
		::end::
		#if (openfl_flight_native_host && (hl || cpp))
		// The application starts its desktop services and sound device as it is made, named after the project
		@:privateAccess lime.app.Application.__startupMeta = metadata;
		#end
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
		// As stock OpenFL's template: the project's preloader (or OpenFL's default) shows Lime's progress loading the
		// preloaded libraries, and the application starts when it completes
		final preloader = getPreloader();
		application.preloader.onProgress.add(function(loaded, total)
		{
			@:privateAccess preloader.update(loaded, total);
		});
		application.preloader.onComplete.add(function()
		{
			@:privateAccess preloader.start();
		});
		preloader.onComplete.add(start);
		ManifestResources.preload(application.preloader);
		application.preloader.load();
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
	#end

	::if coupled::
	// Stock OpenFL's: a preloader class that extends openfl.display.Preloader is made itself; any other display
	// class is shown inside one
	macro public static function getPreloader()
	{
		::if (preloaderName != "")::
		var type = Context.getType("::preloaderName::");
		switch (type)
		{
			case TInst(classType, _):
				var searchTypes = classType.get();
				while (searchTypes != null)
				{
					if (searchTypes.pack.length == 2 && searchTypes.pack[0] == "openfl" && searchTypes.pack[1] == "display" && searchTypes.name == "Preloader")
					{
						return macro
						{
							new ::preloaderName::();
						};
					}
					searchTypes = searchTypes.superClass != null ? searchTypes.superClass.t.get() : null;
				}
			default:
		}
		return macro
		{
			new openfl.display.Preloader(new ::preloaderName::());
		};
		::else::
		return macro
		{
			new openfl.display.Preloader(new openfl.display.Preloader.DefaultPreloader());
		};
		::end::
	}
	::end::

}
