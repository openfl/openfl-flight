package lime.graphics;

import lime._internal.flight.HostRenderContext as HostRenderContext;
import lime.ui.Window;

/** Provides access to the rendering APIs available for a Lime window. **/
class RenderContext
{
	public var attributes(default, null):RenderContextAttributes;
	public var cairo(default, null):CairoRenderContext;
	public var canvas2D(default, null):Canvas2DRenderContext;
	public var dom(default, null):DOMRenderContext;
	public var flash(default, null):FlashRenderContext;
	public var gl(default, null):OpenGLRenderContext;
	public var gles2(default, null):OpenGLES2RenderContext;
	public var gles3(default, null):OpenGLES3RenderContext;
	public var type(default, null):RenderContextType;
	public var version(default, null):String;
	public var webgl(default, null):WebGLRenderContext;
	public var webgl2(default, null):WebGL2RenderContext;
	#if (lime >= "8.4.0-rc.1")
	/** Access to the current Vulkan render API bootstrap helpers, if available **/
	public var vulkan(default, null):VulkanRenderContext;
	#end
	public var window(default, null):Window;

	@:allow(lime.ui.Window)
	private static function fromHost(host:HostRenderContext, window:Window):RenderContext
	{
		if (host == null) return null;
		var view:RenderContext = host.limeView;
		if (view == null || view.window != window)
		{
			view = new RenderContext(host, window);
			host.limeView = view;
		}
		view.refresh(host);
		return view;
	}

	private function new(host:HostRenderContext, window:Window)
	{
		this.window = window;
		attributes = cast host.attributes;
		type = cast host.type;
		version = host.version;
		#if (openfl_flight_native_host && (hl || cpp))
		gl = host.gl;
		if (gl != null)
		{
			gles2 = gl;
			webgl = gl;
			type = gles2.type;
			if (type == OPENGLES && Std.parseFloat(version) >= 3)
			{
				gles3 = gl;
				webgl2 = gl;
			}
		}
		#end
		#if (openfl_flight_native_host && (hl || cpp) && lime_vulkan && lime >= "8.4.0-rc.1")
		// As Lime's window: a Vulkan context's version is the one its attributes ask for, or empty
		if (Std.isOfType(host, lime._internal.backend.flight.LimeVulkanContext))
		{
			final vulkanHost:lime._internal.backend.flight.LimeVulkanContext = cast host;
			vulkan = @:privateAccess new VulkanRenderContext(vulkanHost.window);
			type = VULKAN;
			version = attributes.version != null ? attributes.version : "";
			attributes.hardware = true;
		}
		#end
		attributes.type = type;
	}

	private function refresh(host:HostRenderContext):Void
	{
		#if (openfl_flight_native_host && (hl || cpp))
		cairo = lime.graphics.cairo.Cairo.bindWindowSurface(cairo, host.cairo);
		#elseif (js && html5)
		canvas2D = host.canvas2D;
		dom = host.dom;
		webgl = host.webgl;
		webgl2 = host.webgl2;
		#end
	}
}
