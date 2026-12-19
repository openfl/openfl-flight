package lime.text.harfbuzz;

#if (!lime_doc_gen || lime_harfbuzz)
import lime.math.Vector2;
import lime.system.CFFIPointer;
#if (lime_cffi && lime_harfbuzz && !macro)
import lime.system.CFFIPointer.ManagedHandle;
#end

@:access(lime._internal.backend.native.NativeCFFI)
abstract HBSet(CFFIPointer) from CFFIPointer to CFFIPointer
{
	public static var empty(get, never):HBSet;

	public var allocationSuccessful(get, never):Bool;
	public var isEmpty(get, never):Bool;
	public var max(get, never):Int;
	public var min(get, never):Int;
	public var population(get, never):Int;

	public function new()
	{
		#if (lime_cffi && lime_harfbuzz && !macro)
		this = new CFFIPointer(new HBSetState());
		#else
		this = null;
		#end
	}

	public function add(codepoint:Int):Void
	{
		#if (lime_cffi && lime_harfbuzz && !macro)
		addRange(codepoint, codepoint);
		#end
	}

	public function addRange(first:Int, last:Int):Void
	{
		#if (lime_cffi && lime_harfbuzz && !macro)
		state().combine(HBSetState.range(first, last, false), (left, right) -> left || right);
		#end
	}

	public function clear():Void
	{
		#if (lime_cffi && lime_harfbuzz && !macro)
		state().replace([]);
		#end
	}

	public function del(codepoint:Int):Void
	{
		#if (lime_cffi && lime_harfbuzz && !macro)
		delRange(codepoint, codepoint);
		#end
	}

	public function delRange(first:Int, last:Int):Void
	{
		#if (lime_cffi && lime_harfbuzz && !macro)
		state().combine(HBSetState.range(first, last, true), (left, right) -> left && !right);
		#end
	}

	public function has(codepoint:Int):Bool
	{
		#if (lime_cffi && lime_harfbuzz && !macro)
		return state().contains(HBSetState.unsigned(codepoint));
		#else
		return false;
		#end
	}

	public function intersect(other:HBSet):Void
	{
		#if (lime_cffi && lime_harfbuzz && !macro)
		state().combine(other.state().bounds, (left, right) -> left && right, other.state().includesSentinel);
		#end
	}

	public function invert():Void
	{
		#if (lime_cffi && lime_harfbuzz && !macro)
		state().combine([0.0, HBSetState.LIMIT], (left, right) -> right && !left, true);
		#end
	}

	public function isEqual(other:HBSet):Bool
	{
		#if (lime_cffi && lime_harfbuzz && !macro)
		return state().equals(other.state());
		#else
		return false;
		#end
	}

	public function next():Int
	{
		#if (lime_cffi && lime_harfbuzz && !macro)
		return state().next();
		#else
		return 0;
		#end
	}

	public function nextRange():Vector2
	{
		#if (lime_cffi && lime_harfbuzz && !macro)
		return state().nextRange();
		#else
		return null;
		#end
	}

	public function set(other:HBSet):Void
	{
		#if (lime_cffi && lime_harfbuzz && !macro)
		state().replace(other.state().bounds.copy(), other.state().includesSentinel);
		#end
	}

	public function subtract(other:HBSet):Void
	{
		#if (lime_cffi && lime_harfbuzz && !macro)
		state().combine(other.state().bounds, (left, right) -> left && !right, other.state().includesSentinel);
		#end
	}

	public function symmetricDifference(other:HBSet):Void
	{
		#if (lime_cffi && lime_harfbuzz && !macro)
		state().combine(other.state().bounds, (left, right) -> left != right, other.state().includesSentinel);
		#end
	}

	public function union(other:HBSet):Void
	{
		#if (lime_cffi && lime_harfbuzz && !macro)
		state().combine(other.state().bounds, (left, right) -> left || right, other.state().includesSentinel);
		#end
	}

	#if (lime_cffi && lime_harfbuzz && !macro)
	private inline function state():HBSetState
	{
		return cast this;
	}
	#end

	// Get & Set Methods
	@:noCompletion private inline function get_allocationSuccessful():Bool
	{
		#if (lime_cffi && lime_harfbuzz && !macro)
		return !state().readOnly;
		#else
		return false;
		#end
	}

	private static inline function get_empty():HBSet
	{
		#if (lime_cffi && lime_harfbuzz && !macro)
		return new CFFIPointer(HBSetState.EMPTY);
		#else
		return null;
		#end
	}

	@:noCompletion private inline function get_isEmpty():Bool
	{
		#if (lime_cffi && lime_harfbuzz && !macro)
		return state().bounds.length == 0;
		#else
		return false;
		#end
	}

	@:noCompletion private inline function get_max():Int
	{
		#if (lime_cffi && lime_harfbuzz && !macro)
		return state().max();
		#else
		return 0;
		#end
	}

	@:noCompletion private inline function get_min():Int
	{
		#if (lime_cffi && lime_harfbuzz && !macro)
		return state().min();
		#else
		return 0;
		#end
	}

	@:noCompletion private inline function get_population():Int
	{
		#if (lime_cffi && lime_harfbuzz && !macro)
		return state().population();
		#else
		return 0;
		#end
	}
}

#if (lime_cffi && lime_harfbuzz && !macro)
private class HBSetState extends ManagedHandle
{
	// Each pair is a half-open range of unsigned code points. Float stores every
	// 32-bit boundary exactly, including the invalid code point used as the limit.
	public static inline final LIMIT:Float = 4294967295.0;
	public static final EMPTY = new HBSetState(true);
	public final readOnly:Bool;
	public var bounds(default, null):Array<Float> = [];
	// HarfBuzz can report membership for the invalid marker in an inverted set.
	public var includesSentinel(default, null):Bool = false;

	public function new(readOnly:Bool = false)
	{
		super();
		this.readOnly = readOnly;
	}

	public static inline function unsigned(codepoint:Int):Float
	{
		return codepoint < 0 ? codepoint + 4294967296.0 : codepoint;
	}

	private static inline function signed(codepoint:Float):Int
	{
		return Std.int(codepoint > 2147483647.0 ? codepoint - 4294967296.0 : codepoint);
	}

	public static function range(first:Int, last:Int, deleting:Bool):Array<Float>
	{
		final start = unsigned(first);
		final end = unsigned(last);
		if (start > end || start == LIMIT || (!deleting && end == LIMIT)) return [];
		return [start, Math.min(end + 1, LIMIT)];
	}

	public function combine(other:Array<Float>, includes:(Bool, Bool)->Bool, otherIncludesSentinel:Bool = false):Void
	{
		if (readOnly) return;
		final result:Array<Float> = [];
		var left = 0;
		var right = 0;
		var included = false;
		while (left < bounds.length || right < other.length)
		{
			final leftBound = left < bounds.length ? bounds[left] : Math.POSITIVE_INFINITY;
			final rightBound = right < other.length ? other[right] : Math.POSITIVE_INFINITY;
			final boundary = Math.min(leftBound, rightBound);
			if (leftBound == boundary) left++;
			if (rightBound == boundary) right++;
			final nowIncluded = includes(left % 2 == 1, right % 2 == 1);
			if (nowIncluded != included)
			{
				result.push(boundary);
				included = nowIncluded;
			}
		}
		bounds = result;
		includesSentinel = includes(includesSentinel, otherIncludesSentinel);
	}

	public function replace(value:Array<Float>, includesSentinel:Bool = false):Void
	{
		if (readOnly) return;
		bounds = value;
		this.includesSentinel = includesSentinel;
	}

	public function contains(codepoint:Float):Bool
	{
		if (codepoint == LIMIT) return includesSentinel;
		for (index in 0...bounds.length)
		{
			if (codepoint < bounds[index]) return index % 2 == 1;
		}
		return false;
	}

	public function equals(other:HBSetState):Bool
	{
		if (bounds.length != other.bounds.length) return false;
		for (index in 0...bounds.length)
		{
			if (bounds[index] != other.bounds[index]) return false;
		}
		return true;
	}

	public function min():Int
	{
		return bounds.length == 0 ? -1 : signed(bounds[0]);
	}

	public function max():Int
	{
		return bounds.length == 0 ? -1 : signed(bounds[bounds.length - 1] - 1);
	}

	public function population():Int
	{
		var count:Float = 0;
		for (index in 0...(bounds.length >> 1))
		{
			final start = index * 2;
			count += bounds[start + 1] - bounds[start];
		}
		return signed(count);
	}

	public function next():Int
	{
		final index = firstRangeAfterZero();
		return index < bounds.length ? signed(Math.max(firstValue, bounds[index])) : -1;
	}

	public function nextRange():Vector2
	{
		final index = firstRangeAfterZero();
		return index < bounds.length ? new Vector2(Math.max(firstValue, bounds[index]), bounds[index + 1] - 1) : null;
	}

	private static inline final firstValue = #if (lime >= "8.4.0-rc.1") 0 #else 1 #end;

	private inline function firstRangeAfterZero():Int
	{
		#if (lime >= "8.4.0-rc.1")
		// Lime 8.4 starts each stateless next call from HB_SET_VALUE_INVALID, before the first value, zero included
		return 0;
		#else
		// The Lime 8.3.2 bindings start each stateless next call at code point zero.
		return bounds.length > 0 && bounds[1] == 1 ? 2 : 0;
		#end
	}
}
#end
#end
