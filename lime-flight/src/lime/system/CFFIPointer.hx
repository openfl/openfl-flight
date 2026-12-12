package lime.system;

#if (!lime_doc_gen || lime_cffi)
@:access(lime._internal.backend.native.NativeCFFI)
abstract CFFIPointer(Dynamic) from Dynamic to Dynamic
{
	public inline function new(handle:Dynamic)
	{
		this = handle;
	}

	public function get():Float
	{
		if (this == null) return 0;
		final handle = Std.downcast(this, ManagedHandle);
		if (handle != null) return handle.id;
		#if (cpp && !cppia && lime_cffi && !macro)
		return untyped __cpp__("static_cast<double>(reinterpret_cast<uintptr_t>({0}.mPtr->__GetHandle()))", this);
		#else
		return 0;
		#end
	}

	@:noCompletion @:op(A == B) private static inline function equals(a:CFFIPointer, b:Int):Bool
	{
		return a.get() == b;
	}

	@:noCompletion @:op(A == B) private static inline function equalsPointer(a:CFFIPointer, b:CFFIPointer):Bool
	{
		return a.get() == b.get();
	}

	@:noCompletion @:op(A > B) private static inline function greaterThan(a:CFFIPointer, b:Int):Bool
	{
		return a.get() > b;
	}

	@:noCompletion @:op(A > B) private static inline function greaterThanPointer(a:CFFIPointer, b:CFFIPointer):Bool
	{
		return a.get() > b.get();
	}

	@:noCompletion @:op(A >= B) private static inline function greaterThanOrEqual(a:CFFIPointer, b:Int):Bool
	{
		return a.get() >= b;
	}

	@:noCompletion @:op(A >= B) private static inline function greaterThanOrEqualPointer(a:CFFIPointer, b:CFFIPointer):Bool
	{
		return a.get() >= b.get();
	}

	@:noCompletion @:op(A < B) private static inline function lessThan(a:CFFIPointer, b:Int):Bool
	{
		return a.get() < b;
	}

	@:noCompletion @:op(A < B) private static inline function lessThanPointer(a:CFFIPointer, b:CFFIPointer):Bool
	{
		return a.get() < b.get();
	}

	@:noCompletion @:op(A <= B) private static inline function lessThanOrEqual(a:CFFIPointer, b:Int):Bool
	{
		return a.get() <= b;
	}

	@:noCompletion @:op(A <= B) private static inline function lessThanOrEqualPointer(a:CFFIPointer, b:CFFIPointer):Bool
	{
		return a.get() <= b.get();
	}

	@:noCompletion @:op(A != B) private static inline function notEquals(a:CFFIPointer, b:Int):Bool
	{
		return a.get() != b;
	}

	@:noCompletion @:op(A != B) private static inline function notEqualsPointer(a:CFFIPointer, b:CFFIPointer):Bool
	{
		return a.get() != b.get();
	}
}

/** Reference identity for a Flight-backed object passed through a Lime handle. **/
@:noCompletion
class ManagedHandle
{
	private static var nextId:Float = 1;
	public final id:Float;

	public function new()
	{
		id = nextId++;
	}
}
#end
