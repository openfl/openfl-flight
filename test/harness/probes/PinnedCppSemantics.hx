/** Compiler/runtime diagnostics for the pinned harness; no OpenFL or Flight dependency. */
class PinnedCppSemantics {
	static function main():Void {
		var dynamicValues:Array<Dynamic> = [];
		var typedValues:Array<PinnedArrayItem> = [];
		var dynamicArrayRetained = new PinnedArrayHolder(cast dynamicValues).values == dynamicValues;
		var typedArrayRetained = new PinnedArrayHolder(typedValues).values == typedValues;
		var object:Dynamic = objectResult();
		var objectDiffersFromInt:Bool = object != 0;
		var objectDiffersFromDynamicInt:Bool = object != (0 : Dynamic);
		check(Std.isOfType(object, PinnedArrayHolder), "Dynamic result retains its class");
		var source:String = null;
		var nullSplit:Dynamic;
		try {
			nullSplit = {errorClass: null, value: source.split("&")};
		} catch (error:Dynamic) {
			nullSplit = {errorClass: Type.getClassName(Type.getClass(error))};
		}
		#if cpp
		check(!objectDiffersFromInt, "native mixed Dynamic/Int comparison coerces the object to zero");
		check(!objectDiffersFromDynamicInt, "casting the zero literal to Dynamic does not prevent native coercion");
		check(!dynamicArrayRetained, "native Dynamic-to-typed array conversion changes identity");
		check(nullSplit.errorClass == null && nullSplit.value.length == 1 && nullSplit.value[0] == "",
			"native null String.split does not throw with checked pointers");
		#elseif eval
		check(objectDiffersFromInt, "interp distinguishes an object from Int zero");
		check(objectDiffersFromDynamicInt, "interp distinguishes an object from a Dynamic zero literal");
		check(dynamicArrayRetained, "interp array cast retains identity");
		check(nullSplit.errorClass == "String", "interp null String.split throws a String");
		#else
		#error "PinnedCppSemantics is verified only on interp and cpp"
		#end
		check(typedArrayRetained, "a correctly typed array retains identity");
		Sys.println(haxe.Json.stringify({
			dynamicArrayRetained: dynamicArrayRetained,
			typedArrayRetained: typedArrayRetained,
			objectDiffersFromInt: objectDiffersFromInt,
			objectDiffersFromDynamicInt: objectDiffersFromDynamicInt,
			nullSplit: nullSplit
		}));
	}

	static function objectResult():Dynamic {
		return new PinnedArrayHolder([]);
	}

	static function check(ok:Bool, message:String):Void {
		if (!ok) throw message;
	}
}

private class PinnedArrayItem {}

private class PinnedArrayHolder {
	public var values:Array<PinnedArrayItem>;
	public function new(values:Array<PinnedArrayItem>) this.values = values;
}
