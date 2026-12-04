package reflection {
    import flash.display.Sprite;

    [Inspect(label="document")]
    public final class RoyaleNamedProbe extends Sprite {
        [Embed(source="../assets/red.png")]
        public static const PlayerArt:Class;

        [Embed(source="../assets/red.png")]
        private static const Secret:Class;

        public static const Answer:int = 42;
        public var counter:int;

        public function RoyaleNamedProbe() {
            super();
        }

        [Inspect(label="readonly")]
        public function get caption():String {
            return "probe";
        }

        [Inspect(label="method")]
        public function sample(number:int, text:String = "default"):String {
            return text;
        }
    }
}
