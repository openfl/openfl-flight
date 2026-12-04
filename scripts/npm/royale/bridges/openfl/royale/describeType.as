package openfl.royale {
    import openfl.Lib;

    public function describeType(target:*):XML {
        return new XML(Lib.describeType(target).toString());
    }
}
