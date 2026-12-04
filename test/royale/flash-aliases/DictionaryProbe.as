package {
    import FlashDictionary = flash.utils.Dictionary;
    import OpenDictionary = openfl.utils.Dictionary;

    public class DictionaryProbe {
        private var keyReads:int;
        private var receiverReads:int;
        private var traceOrder:String = "";
        private var dictionary:OpenDictionary;

        public function DictionaryProbe() {
            dictionary = new FlashDictionary();
            var erased:* = dictionary;
            var object:Object = dictionary;
            if (!(erased is OpenDictionary) || !(object is FlashDictionary)
                || (erased as FlashDictionary) !== dictionary || FlashDictionary !== OpenDictionary)
                throw new Error("Dictionary constructor and cast identity");

            var first:Object = { toString: function():String { return "collision"; } };
            var second:Object = { toString: function():String { return "collision"; } };
            dictionary[first] = 10;
            erased[second] = 20;
            object["collision"] = 30;
            erased[1] = 40;
            if (object[first] != 10 || dictionary[second] != 20 || erased["collision"] != 30
                || dictionary["1"] != 40 || !(first in erased) || !("1" in dictionary))
                throw new Error("Dictionary identity or primitive normalization");

            var assigned:* = access()[key(first)] += amount();
            var old:* = access()[key(first)]++;
            var previous:* = --access()[key(first)];
            if (assigned != 12 || old != 12 || previous != 12 || dictionary[first] != 12
                || keyReads != 3 || receiverReads != 3 || traceOrder != "rkarkrk")
                throw new Error("Dictionary assignment order and result: " + traceOrder);

            var keyCount:int = 0;
            var identityKeys:int = 0;
            var sum:int = 0;
            for (var entry:* in erased) {
                if (entry === first || entry === second) identityKeys++;
                keyCount++;
            }
            for each (var value:* in dictionary) sum += value;
            if (keyCount != 4 || identityKeys != 2 || sum != 102)
                throw new Error("Dictionary key and value enumeration");

            if (!delete erased[first] || first in object || dictionary[first] !== undefined
                || object[second] != 20 || !delete dictionary[first])
                throw new Error("Dictionary deletion and membership");

            var weak:FlashDictionary = new FlashDictionary(true);
            weak[first] = 7;
            weak["kept"] = 8;
            var live:int = 0;
            for (var retained:* in weak) {
                if (retained === first || retained === "kept") live++;
            }
            if (live != 2 || weak[first] != 7) throw new Error("Dictionary live weak keys");

            var ordinary:* = { value: 9, read: function():int { return this.value; } };
            ordinary["value"] -= 2;
            if (ordinary["read"]() != 7 || !("value" in ordinary) || !delete ordinary["value"])
                throw new Error("Erased ordinary property fallback");
            if (typedArray([1, 2]) != 2) throw new Error("Typed array access");
        }

        private function access():Object {
            receiverReads++;
            traceOrder += "r";
            return dictionary;
        }

        private function key(value:Object):Object {
            keyReads++;
            traceOrder += "k";
            return value;
        }

        private function amount():int {
            traceOrder += "a";
            return 2;
        }

        private function typedArray(values:Array):int {
            return values[1];
        }
    }
}
