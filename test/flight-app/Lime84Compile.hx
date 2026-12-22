/** Compiles every lime-flight class in Lime 8.4 mode, so a Lime 8.4 member that one route lacks fails here rather
	than in the first app that happens to reach it. **/
#if !(lime >= "8.4.0-rc.1")
#error "Lime84Compile must build with -D lime=8.4.0-rc.1"
#end
class Lime84Compile
{
	static function main():Void {}
}
