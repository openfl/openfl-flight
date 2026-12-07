package lime.utils;

#if (js && html5)
/** A byte offset passed to the browser's WebGL commands. **/
@:transitive
abstract DataPointer(Int) to Int
{
	@:from private static inline function fromFloat(value:Float):DataPointer
	{
		return cast value;
	}
}
#end
