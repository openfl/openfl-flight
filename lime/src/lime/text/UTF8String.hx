package lime.text;

// Lime 8.4's UTF8String for targets where String is indexed by code point; Lime 8.3 gave UnicodeString itself
#if ((lime >= "8.4.0-rc.1") && target.unicode)
import haxe.io.Bytes;
import haxe.io.Encoding;
import lime.system.Locale;

/**
	A String indexed by code point, as `UnicodeString` is, with the API Lime's
	UTF8String has had: `fromCharCode()`, `fromCharCodes()` and the `locale`
	parameter of `toLowerCase()` and `toUpperCase()`.

	Where `String` holds UTF-16, `indexOf("")` and `lastIndexOf("")` find the
	empty string, `split("")` gives code points, and comparison follows code
	points rather than UTF-16 code units.
**/
@:forward
abstract UTF8String(UnicodeString) from UnicodeString to UnicodeString from String to String
{
	/**
		Creates a UTF8String holding `string`.
	**/
	public inline function new(string:String)
	{
		this = new UnicodeString(string);
	}

	/**
		Returns the String of the code point `code`.

		If `code` is negative or has another invalid value, the result is
		unspecified.
	**/
	public static function fromCharCode(code:Int):String
	{
		return String.fromCharCode(code);
	}

	/**
		Returns the String made of the code points in `codes`, in order.
	**/
	public static function fromCharCodes(codes:Array<Int>):String
	{
		var buffer = new StringBuf();

		for (code in codes)
		{
			buffer.addChar(code);
		}

		return buffer.toString();
	}

	/**
		Returns whether `b` is correctly encoded text in `encoding`.
	**/
	public static inline function validate(b:Bytes, encoding:Encoding):Bool
	{
		return UnicodeString.validate(b, encoding);
	}

	#if target.utf16
	/**
		Returns the position of the leftmost occurrence of `str`, in code points,
		searching from `startIndex` where it is given, or -1 if `str` isn't found.
		An empty `str` is found at `startIndex`, kept within the String.
	**/
	public function indexOf(str:String, ?startIndex:Int):Int
	{
		if (str == "")
		{
			// As String, the start, kept within the string
			var length = this.length;
			var start = (startIndex == null || startIndex < 0) ? 0 : startIndex;
			return start > length ? length : start;
		}

		return this.indexOf(str, startIndex);
	}

	/**
		Returns the position of the rightmost occurrence of `str`, in code points,
		searching back from `startIndex` where it is given, or -1 if `str` isn't
		found. An empty `str` is found at `startIndex`, kept within the String, or
		at its end.
	**/
	public function lastIndexOf(str:String, ?startIndex:Int):Int
	{
		if (str == "")
		{
			var length = this.length;
			if (startIndex == null || startIndex > length) return length;
			return startIndex < 0 ? 0 : startIndex;
		}

		return this.lastIndexOf(str, startIndex);
	}
	#end

	/**
		Splits the String at each occurrence of `delimiter`. An empty `delimiter`
		splits it into its code points.
	**/
	public function split(delimiter:String):Array<String>
	{
		if (delimiter != "") return (this : String).split(delimiter);

		// One element for each code point, where String splits UTF-16 code units
		return [for (code in this) String.fromCharCode(code)];
	}

	/**
		Returns the String with its characters in lower case. With a Turkish
		`locale`, `I` becomes the dotless `ı` and `İ` becomes `i`.
	**/
	public function toLowerCase(?locale:Locale):String
	{
		if (locale == null || locale.language != "tr") return (this : String).toLowerCase();

		var buffer = new StringBuf();

		for (code in this)
		{
			switch (code)
			{
				case 0x130: buffer.addChar(0x69); // İ-->i (large dotted İ to small i)
				case 0x49: buffer.addChar(0x131); // I-->ı (large I to small dotless ı)
				default: buffer.add(String.fromCharCode(code).toLowerCase());
			}
		}

		return buffer.toString();
	}

	/**
		Returns the String with its characters in upper case. With a Turkish
		`locale`, `i` becomes the dotted `İ`.
	**/
	public function toUpperCase(?locale:Locale):String
	{
		if (locale == null || locale.language != "tr") return (this : String).toUpperCase();

		var buffer = new StringBuf();

		for (code in this)
		{
			switch (code)
			{
				case 0x69: buffer.addChar(0x130); // i-->İ (small i to large dotted İ)
				default: buffer.add(String.fromCharCode(code).toUpperCase());
			}
		}

		return buffer.toString();
	}

	/**
		Returns the String itself.
	**/
	public inline function toString():String
	{
		return this;
	}

	// Code point order. UTF-16 code units only differ from it when one of them
	// is a surrogate and the other is from U+E000 to U+FFFF, so those are moved
	// past each other.
	@:noCompletion private static function compare(a:String, b:String):Int
	{
		#if target.utf16
		var length = a.length < b.length ? a.length : b.length;

		for (i in 0...length)
		{
			var unitA = StringTools.fastCodeAt(a, i);
			var unitB = StringTools.fastCodeAt(b, i);

			if (unitA != unitB)
			{
				if (unitA >= 0xD800 && unitB >= 0xD800)
				{
					unitA = unitA >= 0xE000 ? unitA - 0x800 : unitA + 0x2000;
					unitB = unitB >= 0xE000 ? unitB - 0x800 : unitB + 0x2000;
				}

				return unitA < unitB ? -1 : 1;
			}
		}

		return a.length == b.length ? 0 : (a.length < b.length ? -1 : 1);
		#else
		return a < b ? -1 : (a > b ? 1 : 0);
		#end
	}

	@:op(A < B) private static inline function lt(a:UTF8String, b:UTF8String):Bool
	{
		return compare(a, b) < 0;
	}

	@:op(A <= B) private static inline function lte(a:UTF8String, b:UTF8String):Bool
	{
		return compare(a, b) <= 0;
	}

	@:op(A > B) private static inline function gt(a:UTF8String, b:UTF8String):Bool
	{
		return compare(a, b) > 0;
	}

	@:op(A >= B) private static inline function gte(a:UTF8String, b:UTF8String):Bool
	{
		return compare(a, b) >= 0;
	}

	@:op(A == B) private static inline function eq(a:UTF8String, b:UTF8String):Bool
	{
		return (a : String) == (b : String);
	}

	@:op(A != B) private static inline function neq(a:UTF8String, b:UTF8String):Bool
	{
		return (a : String) != (b : String);
	}

	@:op(A + B) private static inline function add(a:UTF8String, b:UTF8String):UTF8String
	{
		return (a : String) + (b : String);
	}

	@:op(A + B) @:commutative private static inline function addString(a:UTF8String, b:String):UTF8String
	{
		return (a : String) + b;
	}
}
#else
typedef UTF8String = UnicodeString;
#end
