package lime._internal.flight;

#if macro
/**
	Selects flight-hx's ESM generator. From flight-hx 9260bd3d it emits the interface,
	property-accessor and Math class metadata Haxe's runtime type and property lookup need,
	which this class used to add itself.
**/
class FlightEsmGenerator
{
	public static function configure():Void
	{
		EsmGenerator.use();
	}
}
#end
