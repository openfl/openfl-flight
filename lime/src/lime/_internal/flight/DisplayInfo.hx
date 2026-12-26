package lime._internal.flight;

typedef DisplayBounds =
{
	final x:Int;
	final y:Int;
	final width:Int;
	final height:Int;
}

typedef DisplayModeInfo =
{
	final width:Int;
	final height:Int;
	final refreshRate:Int;
	final pixelFormat:Int;
}

typedef DisplayInfo =
{
	final id:Int;
	final name:String;
	final dpi:Float;
	final orientation:Int;
	final bounds:DisplayBounds;
	final safeArea:DisplayBounds;
	final currentMode:DisplayModeInfo;
	final supportedModes:Array<DisplayModeInfo>;
}

typedef DisplayOperations =
{
	final count:Void->Int;
	final get:Int->DisplayInfo;
	final getMode:Void->DisplayModeInfo;
	final setMode:DisplayModeInfo->Bool;
}
