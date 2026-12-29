package lime._internal.backend.flight;

#if (openfl_flight_native_host && (hl || cpp))
import haxe.io.Bytes;
import lime._internal.flight.CairoImageContext;
import lime._internal.flight.NativeGLCommands;

/**
	A desktop window's software surface, as Lime's `CAIRO` context gives it: the application draws into a Cairo image
	the size of the window in pixels, and each frame is shown by copying that image into the window. Lime draws it
	through an SDL window surface; Flight's SDL window has an OpenGL context, so the image is uploaded to a texture and
	blitted to the window's framebuffer. Nothing else draws to the window.
**/
@:noCompletion
class LimeCairoWindowSurface
{
	public var surface(default, null):CairoImageContext;
	/** The image's pixel memory, which the surface's data points at **/
	public var storage(default, null):Bytes;

	private final selectContext:Void->Bool;
	// Where the window has no OpenGL context, as after Lime's fallback, the image is shown through this instead
	private final presentSoftware:(Bytes, Int, Int)->Bool;
	private var gl:NativeGLCommands;
	private var texture:Null<Int>;
	private var framebuffer:Null<Int>;
	private var textureWidth = 0;
	private var textureHeight = 0;
	private var pixels:Bytes;

	public function new(selectContext:Void->Bool, ?presentSoftware:(Bytes, Int, Int)->Bool)
	{
		this.selectContext = selectContext;
		this.presentSoftware = presentSoftware;
	}

	/** The Cairo image for a window of this size in pixels, made again when the size changes **/
	public function resize(width:Int, height:Int):CairoImageContext
	{
		width = width < 1 ? 1 : width;
		height = height < 1 ? 1 : height;
		if (surface != null && surface.width == width && surface.height == height) return surface;
		final previous = surface;
		// The image's memory is the window's, as Lime's window surface is: Cairo's ARGB32 rows, read through the
		// surface's data, as stock's are
		final stride = CairoImageContext.strideForWidth(0, width); // ARGB32
		storage = Bytes.alloc(stride * height);
		surface = new CairoImageContext(width, height, storage, 0, 0, stride);
		if (previous != null) previous.close();
		pixels = null;
		return surface;
	}

	/** The bytes last copied to the window, which is what it shows, or null before the first **/
	public function shownPixels():Null<Bytes>
	{
		return pixels;
	}

	/** Copies the image into the window's framebuffer; the window presents it **/
	public function present():Bool
	{
		if (surface == null) return false;
		if (presentSoftware != null)
		{
			final width = surface.width;
			final height = surface.height;
			if (pixels == null || pixels.length != width * height * 4) pixels = Bytes.alloc(width * height * 4);
			surface.flush();
			surface.copyPixels(pixels);
			return presentSoftware(pixels, width, height);
		}
		if (gl == null) gl = new NativeGLCommands(selectContext);
		gl.makeCurrent();
		final width = surface.width;
		final height = surface.height;
		if (pixels == null || pixels.length != width * height * 4) pixels = Bytes.alloc(width * height * 4);
		surface.flush();
		surface.copyPixels(pixels);
		if (texture == null)
		{
			texture = gl.createTexture();
			framebuffer = gl.createFramebuffer();
			textureWidth = textureHeight = 0;
		}
		final previousTexture = gl.getInteger(0x8069); // TEXTURE_BINDING_2D
		final previousUnpack = gl.getInteger(0x0CF5); // UNPACK_ALIGNMENT
		gl.bindTexture(gl.TEXTURE_2D, texture);
		gl.pixelStorei(0x0CF5, 4);
		if (textureWidth != width || textureHeight != height)
		{
			gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.NEAREST);
			gl.texParameteri(gl.TEXTURE_2D, 0x2800, gl.NEAREST); // TEXTURE_MAG_FILTER
			textureWidth = width;
			textureHeight = height;
		}
		// copyPixels gives the image as R, G, B, A bytes, as Lime's Image reads them
		gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, width, height, 0, gl.RGBA, gl.UNSIGNED_BYTE, pixels);
		gl.pixelStorei(0x0CF5, previousUnpack);
		gl.bindFramebuffer(0x8CA8, framebuffer); // READ_FRAMEBUFFER
		gl.framebufferTexture2D(0x8CA8, gl.COLOR_ATTACHMENT0, gl.TEXTURE_2D, texture, 0);
		gl.bindFramebuffer(0x8CA9, null); // DRAW_FRAMEBUFFER: the window's
		// Cairo's first row is the top of the window; OpenGL's is the bottom
		gl.blitFramebuffer(0, 0, width, height, 0, height, width, 0, gl.COLOR_BUFFER_BIT, gl.NEAREST);
		gl.bindFramebuffer(gl.FRAMEBUFFER, null);
		gl.bindTexture(gl.TEXTURE_2D, previousTexture);
		return true;
	}

	/** The window's OpenGL context was lost: the texture and framebuffer went with it, the image stays **/
	public function contextLost():Void
	{
		if (gl != null) gl.close();
		gl = null;
		texture = null;
		framebuffer = null;
	}

	public function close():Void
	{
		if (gl != null)
		{
			if (selectContext())
			{
				if (texture != null) gl.deleteTexture(texture);
				if (framebuffer != null) gl.deleteFramebuffer(framebuffer);
			}
			gl.close();
		}
		gl = null;
		texture = null;
		framebuffer = null;
		if (surface != null) surface.close();
		surface = null;
		storage = null;
		pixels = null;
	}
}
#end
