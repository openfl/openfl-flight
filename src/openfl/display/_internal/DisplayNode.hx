package openfl.display._internal;

/** A display object's render node and the root submitted by Stage. **/
#if (js && flight_esm && flight >= "0.6.0")
typedef DisplayNode = flight.esm.types.scene2d_contract.Types.Node2D;
#elseif ((hl || cpp) && flight >= "0.6.0")
typedef DisplayNode = flight.FlightNode;
#else
typedef DisplayNode = flight.types.Node2D;
#end
