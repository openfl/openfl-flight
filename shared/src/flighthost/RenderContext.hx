package flighthost;

class RenderContext
{
	public var type(default, null):RenderContextType;
	public var attributes(default, null):RenderContextAttributes;
	#if openfl_flight_native_host
	public var cairo(default, null):CairoImageContext;
	#end
	#if js
	public var webgl(default, null):js.html.webgl.WebGL2RenderingContext;
	public var canvas2D(default, null):js.html.CanvasRenderingContext2D;
	#end

	public function new(type:RenderContextType, ?attributes:RenderContextAttributes #if js, ?webgl:js.html.webgl.WebGL2RenderingContext,
		?canvas2D:js.html.CanvasRenderingContext2D #end)
	{
		this.type = type;
		this.attributes = attributes == null ? {} : attributes;
		#if js
		this.webgl = webgl;
		this.canvas2D = canvas2D;
		#end
	}
}
