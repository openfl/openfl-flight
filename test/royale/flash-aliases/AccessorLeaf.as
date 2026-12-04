package {
    public class AccessorLeaf extends AccessorMiddle {
        public function set readHalf(value:int):void { storage.value = value + 1; }
        public function get writeHalf():int { return storage.value + 2; }
        override public function get both():int { return storage.value + 3; }
        override public function set both(value:int):void { storage.value = value + 4; }

        public static function run():void {
            var instance:AccessorLeaf = new AccessorLeaf();
            instance.readHalf = 10;
            if (instance.readHalf != 13) throw new Error("Inherited getter was lost");
            instance.writeHalf = 20;
            if (instance.writeHalf != 25) throw new Error("Inherited setter was lost");
            instance.both = 30;
            if (instance.both != 37) throw new Error("Both accessor overrides did not run");
        }
    }
}
