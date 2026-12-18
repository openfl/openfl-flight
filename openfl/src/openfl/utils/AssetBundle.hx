package openfl.utils;

#if (!lime_flight && lime)
typedef AssetBundle = lime.utils.AssetBundle;
#else
typedef AssetBundle = Dynamic;
#end
