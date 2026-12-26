package lime._internal.flight;

#if macro
/**
	Selects flight-hx's ESM generator. From flight-hx 0.8.0 it emits the interface,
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
