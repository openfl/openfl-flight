package lime.text.harfbuzz;

#if (!lime_doc_gen || lime_harfbuzz)
import lime.system.CFFIPointer;
import lime.utils.DataPointer;
#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro)
import lime.system.CFFIPointer.ManagedHandle;
import lime.utils.BytePointer.BytePointerData;
import lime.utils.Bytes;
#end

abstract HBBlob(CFFIPointer) from CFFIPointer to CFFIPointer
{
	public static var empty(get, never):HBBlob;

	public var data(get, never):DataPointer;
	public var dataWritable(get, never):DataPointer;
	public var immutable(get, never):Bool;
	public var length(get, never):Int;

	public function new(data:DataPointer, length:Int, memoryMode:Int)
	{
		#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro)
		final pointer:BytePointerData = cast data;
		final valid = pointer != null && length > 0 && (pointer.bytes != null
			? pointer.offset >= 0 && length <= pointer.bytes.length - pointer.offset
			: DataPointer.externalAddress(pointer) != 0);
		if (!valid)
		{
			this = get_empty();
		}
		else
		{
			final duplicate = memoryMode == HBMemoryMode.DUPLICATE;
			if (duplicate) data = DataPointer.fromBytes(Bytes.__fromNativePointer(data, length));
			// HarfBuzz writes to its own copy, or to data given as writable, and copies read-only data before writing
			this = new CFFIPointer(new BlobState(data, length, false, duplicate || memoryMode == HBMemoryMode.WRITABLE));
		}
		#else
		this = null;
		#end
	}

	public function createSubBlob(offset:Int, length:Int):HBBlob
	{
		#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro)
		final parent = state();
		if (offset < 0 || offset >= parent.length || length == 0) return get_empty();
		parent.immutable = true;
		final available = parent.length - offset;
		final size = length < 0 || length > available ? available : length;
		return new CFFIPointer(new BlobState(parent.data + offset, size));
		#else
		return null;
		#end
	}

	public function makeImmutable():Void
	{
		#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro)
		state().immutable = true;
		#end
	}

	#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro)
	private inline function state():BlobState
	{
		return cast this;
	}
	#end

	@:noCompletion private inline function get_data():DataPointer
	{
		#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro)
		return state().data;
		#else
		return 0;
		#end
	}

	@:noCompletion private #if (lime < "8.4.0-rc.1") inline #end function get_dataWritable():DataPointer
	{
		#if (lime >= "8.4.0-rc.1")
		#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro)
		// hb_blob_get_data_writable(): none once the blob is immutable, and read-only data is copied first, the
		// blob then reading the copy
		final blob = state();
		final none:DataPointer = 0;
		if (blob.immutable || blob.length == 0) return none;
		if (!blob.writable)
		{
			blob.data = DataPointer.fromBytes(Bytes.__fromNativePointer(blob.data, blob.length));
			blob.writable = true;
		}
		return blob.data;
		#else
		return 0;
		#end
		#else
		// Lime 8.3 exposes HarfBuzz's read accessor for both getters.
		return get_data();
		#end
	}

	private static inline function get_empty():HBBlob
	{
		#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro)
		return new CFFIPointer(BlobState.EMPTY);
		#else
		return null;
		#end
	}

	@:noCompletion private inline function get_immutable():Bool
	{
		#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro)
		return state().immutable;
		#else
		return false;
		#end
	}

	@:noCompletion private inline function get_length():Int
	{
		#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro)
		return state().length;
		#else
		return 0;
		#end
	}
}

#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro)
private class BlobState extends ManagedHandle
{
	public static final EMPTY = new BlobState(0, 0, true);

	public var data:DataPointer;
	public final length:Int;
	public var immutable:Bool;
	public var writable:Bool;

	public function new(data:DataPointer, length:Int, immutable:Bool = false, writable:Bool = false)
	{
		super();
		this.data = data;
		this.length = length;
		this.immutable = immutable;
		this.writable = writable;
	}
}
#end
#end
