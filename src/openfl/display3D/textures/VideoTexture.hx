package openfl.display3D.textures;

#if !flash
#if (js && flight_esm)
import flight.esm.HostWeb as FlightHostWeb;
import flight.esm.Texture as FlightTexture;
import flight.esm.Video as FlightVideo;
import flight.esm.types.video.Types.VideoResource as FlightVideoResource;
#elseif !openfl_flight_native_host
import flight.Texture as FlightTexture;
import flight.Video as FlightVideo;
import flight.types.VideoResource as FlightVideoResource;
#end
import openfl.display3D.Context3D;
import openfl.errors.Error;
import openfl.media.Camera;
import openfl.net.NetStream;
#if (js && html5)
import haxe.Timer;
import js.html.VideoElement;
import openfl.events.Event;
import openfl.display3D._internal.Stage3DGL.GLTexture;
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

	#if !openfl_flight_native_host
	@:noCompletion private var __flightResource:FlightVideoResource;
	#end
	@:noCompletion private var __netStream:NetStream;
	#if (js && html5)
	private var __video:VideoElement;
	private var __attachment:Int = 0;
	private var __frameTime:Float = -1;
	#end

	@:noCompletion private function new(context:Context3D)
	{
		super(context);
		#if !(js && html5)
		videoHeight = 0;
		videoWidth = 0;
		#end
		#if !openfl_flight_native_host
		__flightResource = FlightVideo.createVideoResource();
		__flightTexture = FlightTexture.createVideoTexture(#if (js && flight_esm) FlightHostWeb.webHostVideo, #end __flightResource);
		#end
		#if (js && html5)
		__width = __height = 1;
		__initGLTexture(false, false);
		#end
	}

	/** Detaches the video source when passed a null camera. **/
	public function attachCamera(camera:Camera):Void
	{
		if (camera != null) throw new Error("Camera video textures are not supported on this platform");
		attachNetStream(null);
	}

	public function attachNetStream(netStream:NetStream):Void
	{
		if (__context == null) return;
		__netStream = netStream;
		#if (js && html5)
		__detachVideo();
		__video = netStream == null ? null : netStream.__video;
		var resource = FlightVideo.createVideoResource(cast __video);
		// NetStream owns the element. Replacing the texture source only drops our reference.
		FlightVideo.destroyVideoResource(#if (js && flight_esm) FlightHostWeb.webHostVideo, #end __flightResource);
		__flightResource = resource;
		FlightTexture.setVideoTextureSource(#if (js && flight_esm) FlightHostWeb.webHostVideo, #end __flightTexture, resource);
		__frameTime = -1;
		if (__glTexture != null)
		{
			__width = __height = 1;
			__uploadGLPixels(null, 1, 1, 0);
		}
		if (__video != null)
		{
			if (FlightVideo.isVideoResourceReady(#if (js && flight_esm) FlightHostWeb.webHostVideo, #end resource))
			{
				final attachment = __attachment;
				Timer.delay(function():Void {
					if (__attachment == attachment) __textureReady();
				}, 0);
			}
			else
			{
				__video.addEventListener("canplay", __videoCanPlay);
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
		#if !openfl_flight_native_host
		if (__flightTexture != null) FlightTexture.destroyVideoTexture(cast __flightTexture);
		if (__flightResource != null)
		{
			FlightVideo.destroyVideoResource(#if (js && flight_esm) FlightHostWeb.webHostVideo, #end __flightResource);
			__flightResource = null;
		}
		#end
		super.dispose();
	}

	#if (js && html5)
	private function __detachVideo():Void
	{
		__attachment++;
		if (__video != null)
		{
			__video.removeEventListener("canplay", __videoCanPlay);
			__video.removeEventListener("timeupdate", __videoTimeUpdate);
			__video = null;
		}
	}

	private function __videoCanPlay(event:js.html.Event):Void
	{
		if (__video == null) return;
		__video.addEventListener("timeupdate", __videoTimeUpdate);
		__textureReady();
	}

	private function __videoTimeUpdate(event:js.html.Event):Void
	{
		if (__video != null && __video.currentTime != __frameTime) __textureReady();
	}

	private function __textureReady():Void
	{
		if (__video == null || !FlightVideo.isVideoResourceReady(#if (js && flight_esm) FlightHostWeb.webHostVideo, #end __flightResource)) return;
		videoWidth = Std.int(FlightVideo.getVideoResourceWidth(#if (js && flight_esm) FlightHostWeb.webHostVideo, #end __flightResource));
		videoHeight = Std.int(FlightVideo.getVideoResourceHeight(#if (js && flight_esm) FlightHostWeb.webHostVideo, #end __flightResource));
		dispatchEvent(new Event(Event.TEXTURE_READY));
	}

	@:noCompletion private override function __getTexture():GLTexture
	{
		if (__glTexture != null && __video != null && FlightVideo.isVideoResourceReady(#if (js && flight_esm) FlightHostWeb.webHostVideo, #end __flightResource)
			&& __frameTime != __video.currentTime)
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
}
#else
typedef VideoTexture = flash.display3D.textures.VideoTexture;
#end
