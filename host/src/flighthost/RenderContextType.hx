package flighthost;

/** Values exposed by the Lime render-context contract. **/
enum abstract RenderContextType(String) from String to String
{
	var CAIRO = "cairo";
	var CANVAS = "canvas";
	var DOM = "dom";
	var FLASH = "flash";
	var OPENGL = "opengl";
	var OPENGLES = "opengles";
	var WEBGL = "webgl";
	var VULKAN = "vulkan";
	var CUSTOM = "custom";
}
