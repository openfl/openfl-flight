package openfl.utils._internal;

#if (js && html5)
typedef ArrayBufferView = js.lib.ArrayBufferView;
#elseif (!lime_flight && lime)
typedef ArrayBufferView = lime.utils.ArrayBufferView;
#elseif js
typedef ArrayBufferView = js.lib.ArrayBufferView;
#else
typedef ArrayBufferView = Dynamic;
#end
