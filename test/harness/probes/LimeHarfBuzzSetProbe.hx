import lime.text.harfbuzz.HBSet;

class LimeHarfBuzzSetProbe
{
	static function main():Void
	{
		#if harness_capture
		trace(harness.CaptureProvenance.requireReference());
		#end
		final set = new HBSet();
		#if (lime_cffi && lime_harfbuzz)
		if (!set.allocationSuccessful) throw "A new set should be mutable.";
		assertState("empty", set, 0, -1, -1, -1);
		set.add(0);
		assertState("zero alone", set, 1, 0, 0, -1);
		set.addRange(1, 2);
		set.add(7);
		assertState("range plus point", set, 4, 0, 7, 1, 2);
		set.delRange(1, 2);
		assertState("delete range", set, 2, 0, 7, 7, 7);
		set.invert();
		assertState("complement", set, -3, 1, -2, 1, 6);
		if (set.has(0) || set.has(7) || !set.has(8) || !set.has(-1)) throw "Incorrect complement membership.";

		set.clear();
		set.addRange(-4, -1);
		assertState("invalid high range", set, 0, -1, -1, -1);
		set.addRange(-4, -2);
		assertState("high range", set, 3, -4, -2, -4, 4294967294.0);
		set.delRange(-3, -1);
		assertState("delete through invalid value", set, 1, -4, -4, -4, 4294967292.0);
		set.del(-4);
		assertState("delete point", set, 0, -1, -1, -1);

		set.addRange(1, 3);
		final other = new HBSet();
		other.addRange(3, 5);
		final copy = new HBSet();
		copy.set(set);
		if (!copy.isEqual(set)) throw "A copied set differs from its source.";
		copy.union(other);
		assertState("union", copy, 5, 1, 5, 1, 5);
		copy.set(set);
		copy.intersect(other);
		assertState("intersection", copy, 1, 3, 3, 3, 3);
		copy.set(set);
		copy.subtract(other);
		assertState("difference", copy, 2, 1, 2, 1, 2);
		copy.set(set);
		copy.symmetricDifference(other);
		assertState("symmetric difference", copy, 4, 1, 5, 1, 2);
		if (copy.has(3) || !copy.has(4) || copy.isEqual(set)) throw "Incorrect symmetric difference membership.";
		copy.union(copy);
		assertState("self-union", copy, 4, 1, 5, 1, 2);
		copy.subtract(copy);
		assertState("self-subtract", copy, 0, -1, -1, -1);
		assertState("unmodified source", set, 3, 1, 3, 1, 3);

		final empty = HBSet.empty;
		empty.add(9);
		empty.invert();
		if (empty.allocationSuccessful) throw "The shared empty set should be immutable.";
		assertState("shared empty", empty, 0, -1, -1, -1);
		#else
		if (set.allocationSuccessful || set.isEmpty || set.population != 0 || set.min != 0 || set.max != 0 || set.next() != 0
			|| set.has(1) || set.nextRange() != null || set.isEqual(set))
			throw "Incorrect disabled HarfBuzz result.";
		set.add(1);
		if (set.has(1)) throw "Disabled HarfBuzz accepted a code point.";
		#end

		#if js
		js.Browser.document.body.dataset.flightApp = "pass";
		#else
		Sys.println("PASS Lime HarfBuzz set operations and iteration");
		#end
	}

	#if (lime_cffi && lime_harfbuzz)
	static function assertState(label:String, set:HBSet, population:Int, min:Int, max:Int, next:Int, ?rangeEnd:Float):Void
	{
		if (set.population != population || set.isEmpty != (population == 0) || set.min != min || set.max != max || set.next() != next)
			throw '$label produced the wrong population or bounds.';
		final range = set.nextRange();
		if (rangeEnd == null)
		{
			if (range != null) throw '$label returned an unexpected range.';
		}
		else
		{
			final rangeStart = next < 0 ? next + 4294967296.0 : next;
			if (range == null || range.x != rangeStart || range.y != rangeEnd)
				throw '$label returned the wrong initial range.';
		}
	}
	#end
}
