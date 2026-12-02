package openfl.display3D.textures;

#if !flash
import flight.Texture as FlightTexture;
import flight.Video as FlightVideo;
import flight.types.VideoResource as FlightVideoResource;
import openfl.display3D.Context3D;
import openfl.net.NetStream;
#if (js && html5)
import haxe.Timer;
import js.html.VideoElement;
import openfl.events.Event;
#if lime
import lime.graphics.opengl.GLTexture;
#end
#end

/** A texture populated from a video stream. **/
#if !openfl_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
@:access(openfl.display3D.Context3D)
@:access(openfl.net.NetStream)
@:final class VideoTexture extends TextureBase
{
	public var videoHeight(default, null):Int;
	public var videoWidth(default, null):Int;

	@:noCompletion private var __flightResource:FlightVideoResource;
	@:noCompletion private var __netStream:NetStream;
	#if (js && html5)
	private var __video:VideoElement;
	private var __attachment:Int;
	private var __eventTime:Float = -1;
	#if lime
	private var __frameTime:Float = -1;
	#end
	#end

	@:noCompletion private function new(context:Context3D)
	{
		super(context);
		videoHeight = 0;
		videoWidth = 0;
		__flightResource = FlightVideo.createVideoResource();
		__flightTexture = FlightTexture.createVideoTexture(__flightResource);
		#if (lime && js && html5)
		__width = __height = 1;
		__initGLTexture(false, false);
		#end
	}

	public function attachNetStream(netStream:NetStream):Void
	{
		if (__context == null) return;
		__netStream = netStream;
		#if (js && html5)
		__detachVideo();
		__video = netStream == null ? null : netStream.__video;
		var resource = FlightVideo.createVideoResource(cast __video);
		FlightVideo.disposeVideoResource(__flightResource);
		__flightResource = resource;
		FlightTexture.setVideoTextureSource(__flightTexture, resource);
		videoHeight = Std.int(FlightVideo.getVideoResourceHeight(resource));
		videoWidth = Std.int(FlightVideo.getVideoResourceWidth(resource));
		#if lime
		__frameTime = -1;
		if (__glTexture != null)
		{
			__width = __height = 1;
			__uploadGLPixels(null, 1, 1, 0);
		}
		#end
		if (__video != null)
		{
			__video.addEventListener("canplay", __videoEvent);
			__video.addEventListener("timeupdate", __videoEvent);
			__video.addEventListener("resize", __videoEvent);
			if (FlightVideo.isVideoResourceReady(resource))
			{
				var attachment = __attachment;
				Timer.delay(function():Void {
					if (__attachment == attachment) __videoEvent(null);
				}, 0);
			}
		}
		#end
	}

	public override function dispose():Void
	{
		#if (js && html5)
		__detachVideo();
		#end
		__netStream = null;
		if (__flightTexture != null) FlightTexture.destroyVideoTexture(cast __flightTexture);
		if (__flightResource != null)
		{
			FlightVideo.disposeVideoResource(__flightResource);
			__flightResource = null;
		}
		super.dispose();
	}

	#if (js && html5)
	private function __detachVideo():Void
	{
		__attachment++;
		__eventTime = -1;
		if (__video != null)
		{
			__video.removeEventListener("canplay", __videoEvent);
			__video.removeEventListener("timeupdate", __videoEvent);
			__video.removeEventListener("resize", __videoEvent);
			__video = null;
		}
	}

	private function __videoEvent(event:js.html.Event):Void
	{
		if (__video == null || !FlightVideo.isVideoResourceReady(__flightResource)) return;
		var width = Std.int(FlightVideo.getVideoResourceWidth(__flightResource));
		var height = Std.int(FlightVideo.getVideoResourceHeight(__flightResource));
		if (__eventTime == __video.currentTime && videoWidth == width && videoHeight == height) return;
		__eventTime = __video.currentTime;
		videoWidth = width;
		videoHeight = height;
		dispatchEvent(new Event(Event.TEXTURE_READY));
	}

	#if lime
	@:noCompletion private override function __getTexture():GLTexture
	{
		if (__glTexture != null && __video != null && FlightVideo.isVideoResourceReady(__flightResource)
			&& (__frameTime != __video.currentTime || __width != __video.videoWidth || __height != __video.videoHeight))
		{
			var gl = __context.gl;
			gl.bindTexture(gl.TEXTURE_2D, __glTexture);
			gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, gl.RGBA, gl.UNSIGNED_BYTE, __video);
			__frameTime = __video.currentTime;
			__width = __video.videoWidth;
			__height = __video.videoHeight;
		}
		return __glTexture;
	}
	#end
	#end
}
#else
typedef VideoTexture = flash.display3D.textures.VideoTexture;
#end
