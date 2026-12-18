package lime.text.harfbuzz;

#if (!lime_doc_gen || lime_harfbuzz)
import lime.system.CFFIPointer;
#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro)
import lime.system.CFFIPointer.ManagedHandle;
#end

abstract HBLanguage(CFFIPointer) from CFFIPointer to CFFIPointer
{
	public function new(language:String = null)
	{
		#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro)
		final name = language == null ? "c" : language;
		this = name.length == 0 ? cast null : new CFFIPointer(LanguageHandle.get(name));
		#else
		this = null;
		#end
	}

	public function toString():String
	{
		#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro)
		final handle:LanguageHandle = cast this;
		return handle == null ? null : handle.name;
		#else
		return null;
		#end
	}

	@:from private static function fromString(value:String):HBLanguage
	{
		return new HBLanguage(value);
	}
}

#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro)
private class LanguageHandle extends ManagedHandle
{
	private static final names = new Map<String, LanguageHandle>();
	private static final lock = new sys.thread.Mutex();

	public final name:String;

	private function new(name:String)
	{
		super();
		this.name = name;
	}

	public static function get(value:String):LanguageHandle
	{
		final valid = ~/^[A-Za-z0-9_-]*/;
		valid.match(value);
		final name = StringTools.replace(valid.matched(0).toLowerCase(), "_", "-");

		lock.acquire();
		try
		{
			var existing = names.get(name);
			if (existing == null)
			{
				existing = new LanguageHandle(name);
				names.set(name, existing);
			}
			lock.release();
			return existing;
		}
		catch (error:Dynamic)
		{
			lock.release();
			throw error;
		}
	}
}
#end
#end
