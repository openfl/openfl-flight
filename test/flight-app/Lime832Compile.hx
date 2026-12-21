/** Compiles every lime-flight class in its default Lime 8.3.2 mode, with no lime version define, so a member used
	outside its Lime 8.4 guard fails here rather than in the first app that happens to reach it. **/
#if lime
#error "Lime832Compile must build without a lime version define; something in the environment set one"
#end
class Lime832Compile
{
	static function main():Void {}
}
