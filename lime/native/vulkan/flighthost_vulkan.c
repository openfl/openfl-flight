/*
 * Lime 8.4's Vulkan bindings for lime-flight. The bindings are Lime's own C++ (src/, MIT), carried from Lime's
 * project/src/ExternalInterface.cpp and project/src/graphics/vulkan/VKRenderer.cpp with their headers, over the
 * Vulkan headers SDL bundles at the commit Lime pins (include/vulkan). The Vulkan loader is opened at run time, as
 * SDL opens it for Lime. hxcpp registers the calls in the application under Lime's names, and HashLink loads them
 * from flighthost_vulkan.hdll. Recorded in agents/flight-gaps.md.
 */

/* The module's C file, which the binding build compiles with its sources; the bindings are all C++ */
int flighthost_vulkan_module(void)
{
    return 1;
}
