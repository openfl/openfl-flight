package flighthost;

class RenderContext
{
	public var type(default, null):RenderContextType;
	#if js
	public var webgl(default, null):js.html.webgl.WebGL2RenderingContext;
	#end

	public function new(type:RenderContextType #if js, ?webgl:js.html.webgl.WebGL2RenderingContext #end)
	{
		this.type = type;
		#if js
		this.webgl = webgl;
		#end
	}
}
