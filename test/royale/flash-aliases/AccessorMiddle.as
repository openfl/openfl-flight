package {
    public class AccessorMiddle extends AccessorBase {
        override public function get readHalf():int { return storage.value + 2; }
        override public function set writeHalf(value:int):void { storage.value = value + 3; }
    }
}
