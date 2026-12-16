package openfl.display._internal;

#if (flight >= "0.6.0" && (hl || cpp))
/**
	The GL Scene2D render proxies handle. Flight's generated GL host facade
	returns it typed as a GL render state and takes it as a host pointer when
	preparing, so OpenFL names it once here.
**/
typedef FlightGlScene2DProxies = flight.GlRenderState;
#end
