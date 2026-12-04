package {
    public class E4XIterationProbe {
        public static function run():void {
            check(<root/>, "");
            check(<root><item id="a"><leaf hit="y">a</leaf></item></root>, "a");
            check(<root>
                <item id="a"><leaf hit="y">a</leaf></item>
                <item id="b"><leaf hit="y">b</leaf></item>
                <item id="c"><leaf hit="y">c</leaf></item>
            </root>, "abc");
        }

        private static function check(root:XML, expected:String):void {
            var item:XML;
            var key:String;
            var values:String = "";
            var keys:String = "";
            for each (item in root.item.(@id != "skip")) values += String(item.@id);
            for (key in root.item.(@id != "skip")) keys += key;
            verify("filter", values, keys, expected);

            values = keys = "";
            for each (item in root..item) values += String(item.@id);
            for (key in root..item) keys += key;
            verify("descendant", values, keys, expected);

            values = keys = "";
            for each (item in root.item.@id) values += String(item);
            for (key in root.item.@id) keys += key;
            verify("attribute", values, keys, expected);

            values = keys = "";
            for each (item in root.item) values += String(item.@id);
            for (key in root.item) keys += key;
            verify("child", values, keys, expected);

            values = keys = "";
            for each (item in root.*) values += String(item.@id);
            for (key in root.*) keys += key;
            verify("wildcard", values, keys, expected);

            values = keys = "";
            for each (item in items(root)) values += String(item.@id);
            for (key in items(root)) keys += key;
            verify("method result", values, keys, expected);

            values = "";
            for each (item in root.item) {
                for each (var leaf:XML in item.leaf.(@hit == "y")) {
                    values += String(leaf);
                }
            }
            if (values != expected) throw new Error("Nested E4X filter values: " + values);
        }

        private static function items(root:XML):XMLList {
            return root.child("item");
        }

        private static function verify(kind:String, values:String, keys:String, expected:String):void {
            if (values != expected || keys != "012".substr(0, expected.length))
                throw new Error("E4X " + kind + ": values=" + values + ", indices=" + keys);
        }
    }
}
