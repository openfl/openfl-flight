package lime._internal.flight;

#if ((hl || cpp) && lime_vulkan)
/**
	Links Lime 8.4's Vulkan bindings (native/vulkan) into an application built with lime_vulkan, as lime-flight's
	windows make a Vulkan surface through them: hxcpp compiles them into the application, which registers them under
	Lime's names, and HashLink builds flighthost_vulkan.hdll beside it. Lime's NativeCFFI declares the calls.
**/
@:build(lime._internal.flight.NativeBindingBuild.link("native/vulkan", "flighthost_vulkan", null, ["src"]))
@:keep
@:noCompletion
class VulkanNatives
{
	/** Names the class, so a build that uses Lime's Vulkan calls links them **/
	public static inline function link():Void {}
}
#end
