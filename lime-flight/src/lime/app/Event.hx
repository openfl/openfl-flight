package lime.app;

/** A typed signal with prioritized listeners and cancelable dispatch. **/
#if !macro
@:genericBuild(flighthost.EventMacro.alias())
#end
class Event<T> {}
