package openfl.display._internal;

#if openfl_flight_web
import flighthost.RenderContext;
import flighthost.RenderContextAttributes;
import flighthost.WebWindowHost;
import js.html.CanvasElement;
import js.html.Element;

/** Adds the OpenFL display renderer to the shared Flight browser host. **/
@:noCompletion
class FlightWebWindow extends WebWindowHost
{
	public final frame:FlightWebFrame;
	public final renderContext:RenderContext;

	public function new(canvas:CanvasElement, width:Int, height:Int, pixelRatio:Float, ?title:String, ?mode:String, ?domElement:Element,
		?contextAttributes:RenderContextAttributes)
	{
		var created:FlightWebFrame = null;
		super(canvas, width, height, pixelRatio, title, () -> {
			created = new FlightWebFrame(canvas, null, mode, domElement);
			return created.close;
		});
		frame = created;
		final type:flighthost.RenderContextType = switch (mode)
		{
			case "canvas": CANVAS;
			case "dom": DOM;
			default: frame.usesCanvasFallback ? CANVAS : WEBGL;
		};
		renderContext = new RenderContext(type, contextAttributes, frame.context, type == CANVAS ? canvas.getContext2d() : null, domElement);
	}
}
#end
