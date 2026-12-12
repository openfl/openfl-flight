package {
  public dynamic class OwnPropertyProbe extends OwnPropertyParent {
    public static var staticValue:int = 12;
    public var publicValue:int;
    private var storedValue:int;

    public function OwnPropertyProbe() {
      publicValue = 3;
      this["dynamicValue"] = 7;
    }

    public function get accessor():int {
      return storedValue;
    }

    public function set accessor(value:int):void {
      storedValue = value;
    }

    public function method():int {
      return publicValue;
    }

    public function observe():Array {
      var target:* = this;
      var overrider:* = {};
      overrider["hasOwnProperty"] = function(name:String):Boolean {
        return name == "custom";
      };
      return [
        target.hasOwnProperty("publicValue"),
        target.hasOwnProperty("accessor"),
        target.hasOwnProperty("inheritedAccessor"),
        target.hasOwnProperty("method"),
        target.hasOwnProperty("dynamicValue"),
        overrider.hasOwnProperty("custom"),
        overrider.hasOwnProperty("missing"),
        target.hasOwnProperty("missing"),
        target.hasOwnProperty("latePrototypeMethod"),
        target.hasOwnProperty("staticValue"),
        target.hasOwnProperty("OwnPropertyProbe")
      ];
    }
  }
}
