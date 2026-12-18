package lime.app;

typedef Future<T> = flighthost.Future<T>;

#if (lime_threads && !html5 && target.threaded)
typedef FutureWork = flighthost.Future.FutureWork;
#end
