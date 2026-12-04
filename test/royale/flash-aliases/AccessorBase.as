package {
    public class AccessorBase {
        protected var storage:Object;

        public function AccessorBase() { storage = {value: 1}; }
        public function get readHalf():int { return storage.value; }
        public function set writeHalf(value:int):void { storage.value = value; }
        public function get both():int { return storage.value; }
        public function set both(value:int):void { storage.value = value; }
    }
}
