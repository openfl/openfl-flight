package lime._internal.backend.flight;

#if (openfl_flight_native_host && (hl || cpp) && lime_vulkan && lime >= "8.4.0-rc.1")
import lime.system.CFFIPointer;

/**
	A window's Vulkan context, as Lime 8.4 gives a window made with a `VULKAN` context type: the window draws through
	Lime's Vulkan calls on a surface made from it (NativeCFFI's lime_flight_vulkan_window), and nothing is presented
	with OpenGL. lime.graphics.RenderContext gives it a VulkanRenderContext over `window`.
**/
@:noCompletion
class LimeVulkanContext extends lime._internal.flight.HostRenderContext
{
	/** The native window Lime's Vulkan calls take, as Lime's window handle **/
	public final window:CFFIPointer;

	public function new(attributes:lime.graphics.RenderContextAttributes, window:CFFIPointer)
	{
		super(lime.graphics.RenderContextType.VULKAN, attributes);
		this.window = window;
	}
}
#end
