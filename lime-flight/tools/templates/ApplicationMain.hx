import haxe.macro.Context;
import haxe.macro.Expr;
import haxe.macro.Type;
import lime._internal.backend.flight.ApplicationBootstrap;
import openfl.display.Application;

class ApplicationMain
{
	static function main():Void
	{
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
		startEntry();
	}

	static macro function startEntry():Expr
	{
		final entry = ::entry::;
		switch (Context.follow(Context.getType(entry)))
		{
			case TInst(type, _):
				if (type.get().statics.get().exists(field -> field.name == "main"))
					return Context.parse('@:privateAccess ${entry}.main()', Context.currentPos());
				if (type.get().constructor != null)
					return Context.parse('openfl.Lib.current.addChild(new ${entry}())', Context.currentPos());
			default:
		}
		return Context.error('Invalid OpenFL entry point ${entry}', Context.currentPos());
	}
}
