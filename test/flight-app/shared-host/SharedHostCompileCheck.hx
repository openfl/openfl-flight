// Compiles every shared host module and the raw Flight adapter on the native targets, so a
// Flight re-pin or SDK option that changes generated externs fails here before a suite project.
class SharedHostCompileCheck
{
	public static function main():Void {}
}
