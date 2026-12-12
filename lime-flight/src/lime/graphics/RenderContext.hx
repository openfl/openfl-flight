package lime.graphics;

import flighthost.RenderContext as HostRenderContext;
import lime.ui.Window;

@:allow(lime.ui.Window)
@:forward(type, attributes, version)
abstract RenderContext(HostRenderContext) from HostRenderContext to HostRenderContext
{
	public var window(get, never):Window;

	#if (openfl_flight_native_host && (hl || cpp))
	public var cairo(get, never):flighthost.CairoImageContext;
	public var gl(get, never):OpenGLRenderContext;
	public var gles2(get, never):OpenGLES2RenderContext;
	public var gles3(get, never):OpenGLES3RenderContext;
	public var webgl(get, never):WebGLRenderContext;
	public var webgl2(get, never):WebGL2RenderContext;
	#elseif (js && html5)
	public var canvas2D(get, never):Canvas2DRenderContext;
	public var webgl(get, never):WebGLRenderContext;
	public var webgl2(get, never):WebGL2RenderContext;
	#elseif js
	public var canvas2D(get, never):js.html.CanvasRenderingContext2D;
	public var webgl(get, never):js.html.webgl.WebGL2RenderingContext;
	public var webgl2(get, never):js.html.webgl.WebGL2RenderingContext;
	#end

	private inline function bindWindow(window:Window):RenderContext
	{
		this.limeWindow = window;
		return this;
	}

	private inline function get_window():Window return this.limeWindow;

	#if (openfl_flight_native_host && (hl || cpp))
	private inline function get_cairo():flighthost.CairoImageContext return this.cairo;
	private inline function get_gl():OpenGLRenderContext return this.gl;
	private inline function get_gles2():OpenGLES2RenderContext return get_gl();
	private inline function get_gles3():OpenGLES3RenderContext return this.type == OPENGLES && Std.parseFloat(this.version) >= 3 ? get_gl() : null;
	private inline function get_webgl():WebGLRenderContext return get_gl();
	private inline function get_webgl2():WebGL2RenderContext return this.type == OPENGLES && Std.parseFloat(this.version) >= 3 ? get_gl() : null;
	#elseif (js && html5)
	private inline function get_canvas2D():Canvas2DRenderContext return this.canvas2D;
	private inline function get_webgl():WebGLRenderContext return this.webgl;
	private inline function get_webgl2():WebGL2RenderContext return this.webgl2;
	#elseif js
	private inline function get_canvas2D():js.html.CanvasRenderingContext2D return this.canvas2D;
	private inline function get_webgl():js.html.webgl.WebGL2RenderingContext return this.webgl;
	private inline function get_webgl2():js.html.webgl.WebGL2RenderingContext return this.webgl2;
	#end
}
