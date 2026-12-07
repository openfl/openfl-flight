package lime.app;

/** A typed signal with prioritized listeners and cancelable dispatch. **/
#if macro
typedef Event<T> = flighthost.Event<T>;
#else
@:genericBuild(flighthost.EventMacro.alias())
class Event<T> {}
#end
