import haxe.ds.ObjectMap;

/** Haxe-only reduction: compare the standard JS generator with Flight's scoped ESM generator. */
class EsmValueRuntimeProbe {
	static function main():Void {
		#if probe_esm_object_map
		var map = new ObjectMap<{}, Int>();
		var first = {};
		var second = {};
		map.set(first, 11);
		map.set(second, 22);
		if (map.get(first) != 11 || map.get(second) != 22) throw "ObjectMap keys must remain distinct";
		trace("PASS ObjectMap distinct keys");
		#elseif probe_esm_inheritance
		var value:Dynamic = new ProbeChild();
		if (!Std.isOfType(value, ProbeBase)) throw "Subclass must be an instance of its base";
		trace("PASS subclass is base");
		#else
		#error "Select probe_esm_object_map or probe_esm_inheritance"
		#end
	}
}

private class ProbeBase {
	public function new() {}
}

private class ProbeChild extends ProbeBase {
	public function new() {
		super();
	}
}
