package openfl.media;

#if !flash
#if (js && flight_esm)
import flight.esm.HostWeb as FlightHostWeb;
import flight.esm.Node as FlightNode;
import flight.esm.Scene2D as FlightScene2D;
import flight.esm.Texture as FlightTexture;
import flight.esm.Video as FlightVideo;
import flight.esm.types.scene2d_contract.Types.Sprite as FlightSpriteData;
import flight.esm.types.texture_contract.Types.Texture2D as FlightTextureData;
import flight.esm.types.video.Types.VideoResource as FlightVideoResource;
#elseif !openfl_flight_native_host
import flight.Scene2D as FlightScene2D;
import flight.Texture as FlightTexture;
import flight.Video as FlightVideo;
import flight.types.Sprite as FlightSpriteData;
import flight.types.Texture2D as FlightTextureData;
import flight.types.VideoResource as FlightVideoResource;
#end
#if openfl_flight_desktop_video
import openfl._internal.flight.DesktopVideoSurface;
import lime._internal.flight.DesktopWindow.FlightDesktopBackend;
import openfl.display._internal.BitmapSpriteTexture;
import openfl.display._internal.FlightDesktopDisplayNodes;
import openfl.display._internal.FlightDesktopNodeOwner;
#end
import openfl.display.DisplayObject;
import openfl.geom.Matrix;
import openfl.geom.Rectangle;
import openfl.net.NetStream;

/** A display-list surface for frames supplied by a `NetStream`. **/
#if !openfl_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
@:access(openfl.net.NetStream)
@:access(openfl.geom.Matrix)
@:access(openfl.geom.Rectangle)
class Video extends DisplayObject
{
	public var deblocking:Int;
	public var smoothing:Bool;
	public var videoHeight(get, never):Int;
	public var videoWidth(get, never):Int;

	@:noCompletion private var __height:Float;
	#if !openfl_flight_native_host
	@:noCompletion private var __flightResource:FlightVideoResource;
	@:noCompletion private var __flightTexture:FlightTextureData;
	#end
	@:noCompletion private var __stream:NetStream;
	#if (!openfl_flight_native_host || openfl_flight_desktop_video)
	private var __appliedSmoothing = false;
	#end
	@:noCompletion private var __width:Float;
	#if (js && flight_esm)
	private var __videoSprite:FlightSpriteData;
	private var __frameTime:Float = -1;
	#end
	#if openfl_flight_desktop_video
	private var __desktopSurface:DesktopVideoSurface;
	private var __desktopSprite:FlightDesktopNodeOwner;
	private var __remoteFrame:openfl.display.BitmapData;
	private var __remoteRevision = 0;
	#end

	public function new(width:Int = 320, height:Int = 240):Void
	{
		super();
		__width = width;
		__height = height;
		smoothing = false;
		deblocking = 0;
		#if !openfl_flight_native_host
		__flightResource = FlightVideo.createVideoResource();
		__flightTexture = FlightTexture.createVideoTexture(#if (js && flight_esm) FlightHostWeb.webHostVideo, #end __flightResource, {sampler: FlightTexture.createPixelArtSampler()});
		#if (js && flight_esm)
		__videoSprite = FlightScene2D.createSprite();
		__videoSprite.data.texture = __flightTexture;
		FlightNode.addNodeChildAt(cast __flightNode, cast __videoSprite, 0);
		#else
		var sprite:FlightSpriteData = FlightScene2D.createSprite({data: {texture: __flightTexture}});
		__flightNode = sprite;
		#end
		#end
		#if openfl_flight_desktop_video
		__desktopSurface = new DesktopVideoSurface();
		__desktopSprite = FlightDesktopNodeOwner.adopt(flight.Scene2D.createSprite());
		BitmapSpriteTexture.bindNativeTexture(__desktopSprite.node, __desktopSurface.texture);
		FlightDesktopDisplayNodes.addNodeChildAt(__flightNode, __desktopSprite.node, 0);
		#end
		__syncFlightNode();
	}

	public function attachNetStream(netStream:NetStream):Void
	{
		__stream = netStream;
		#if (js && html5)
		final element = netStream == null ? null : netStream.__video;
		final resource = FlightVideo.createVideoResource(cast element);
		FlightVideo.destroyVideoResource(#if flight_esm FlightHostWeb.webHostVideo, #end __flightResource);
		__flightResource = resource;
		FlightTexture.setVideoTextureSource(#if flight_esm FlightHostWeb.webHostVideo, #end __flightTexture, resource);
		#if flight_esm
		__frameTime = -1;
		__setRenderDirty();
		#end
		if (element != null && !netStream.__closed)
		{
			final playback = element.play();
			if (playback != null) playback.catchError(_ -> null);
		}
		#end
		#if openfl_flight_desktop_video
		final wasRemote = __resetRemoteTexture();
		if (__desktopSurface.update(null) || wasRemote) __invalidateDesktopVideo();
		#end
	}

	@:noCompletion private override function __enterFrame(deltaTime:Int):Void
	{
		#if !openfl_flight_native_host
		if (__appliedSmoothing != smoothing)
		{
			__appliedSmoothing = smoothing;
			__flightTexture.sampler = smoothing ? FlightTexture.createClampLinearSampler() : FlightTexture.createPixelArtSampler();
			__setRenderDirty();
		}
		#end
		#if (js && flight_esm)
		var video = __stream == null ? null : __stream.__video;
		if (video == null || video.currentTime == __frameTime
			|| !FlightTexture.isVideoTextureFrameReady(FlightHostWeb.webHostVideo, __flightTexture)) return;
		__frameTime = video.currentTime;
		FlightTexture.advanceVideoTexture(FlightHostWeb.webHostVideo, __flightTexture);
		__syncVideoSize();
		FlightNode.invalidateNodeAppearance(cast __videoSprite);
		__setRenderDirty();
		#end
		#if openfl_flight_desktop_video
		final decoded = __stream?.__rtmpVideo;
		final frame = decoded?.frame;
		if (frame != null)
		{
			final rebind = __remoteFrame != frame || __appliedSmoothing != smoothing;
			if (rebind)
			{
				__desktopSurface.update(null);
				__remoteFrame = frame;
				__appliedSmoothing = smoothing;
				BitmapSpriteTexture.assign(__desktopSprite.node, @:privateAccess frame.__bitmap, smoothing);
			}
			if (rebind || __remoteRevision != decoded.revision)
			{
				__remoteRevision = decoded.revision;
				__invalidateDesktopVideo();
			}
			return;
		}
		if (__resetRemoteTexture()) __invalidateDesktopVideo();
		if (__appliedSmoothing != smoothing)
		{
			__appliedSmoothing = smoothing;
			BitmapSpriteTexture.setSmoothing(__desktopSurface.texture, smoothing);
			__invalidateDesktopVideo();
		}
		#if openfl_flight_desktop_video_info
		if (__stream?.__desktopVideoRetainFrame == true) return;
		#end
		final host = @:privateAccess stage?.window?.__desktopHost;
		final playback = host == null ? null : __stream?.__desktopPlayback(host.backend == FlightDesktopBackend.WINIT);
		if (__desktopSurface.update(playback)) __invalidateDesktopVideo();
		#if !openfl_flight_desktop_video_info
		if (playback != null) __stream.__desktopUpdateTime(playback.time());
		#end
		#end
	}

	#if openfl_flight_desktop_video
	private function __resetRemoteTexture():Bool
	{
		if (__remoteFrame == null) return false;
		__remoteFrame = null;
		__remoteRevision = 0;
		BitmapSpriteTexture.bindNativeTexture(__desktopSprite.node, __desktopSurface.texture);
		BitmapSpriteTexture.setSmoothing(__desktopSurface.texture, smoothing);
		return true;
	}

	private function __invalidateDesktopVideo():Void
	{
		final width = __remoteFrame?.width ?? flight.Texture.getTextureWidthTexture(__desktopSurface.texture);
		final height = __remoteFrame?.height ?? flight.Texture.getTextureHeightTexture(__desktopSurface.texture);
		if (width > 0 && height > 0)
			FlightDesktopDisplayNodes.setLocalTransform(__desktopSprite.node, new Matrix(__width / width, 0, 0, __height / height));
		flight.Node.invalidateNodeAppearance(__desktopSprite.node);
		__setRenderDirty();
	}
	#end

	#if (js && flight_esm)
	private function __syncVideoSize():Void
	{
		var width = videoWidth;
		var height = videoHeight;
		if (width > 0 && height > 0)
		{
			var transform = new Matrix(__width / width, 0, 0, __height / height);
			FlightNode.setNodeLocalMatrix(cast __videoSprite, cast transform);
		}
	}
	#end

	public function clear():Void
	{
		// Portable OpenFL 9.5.2 leaves the current frame and stream association
		// intact. Disposing the stream or detaching it releases the frame.
	}

	@:noCompletion private function get_videoHeight():Int
	{
		#if openfl_flight_desktop_video
		if (__remoteFrame != null) return __remoteFrame.height;
		#if openfl_flight_desktop_video_info
		if (__stream?.__desktopVideoRetainFrame != true) return __stream?.__desktopVideoHeight ?? 0;
		#end
		final height = flight.Texture.getTextureHeightTexture(__desktopSurface.texture);
		return height < 0 ? 0 : height;
		#elseif openfl_flight_native_host
		return 0;
		#else
		return __flightResource == null ? 0 : Std.int(FlightVideo.getVideoResourceHeight(#if (js && flight_esm) FlightHostWeb.webHostVideo, #end __flightResource));
		#end
	}

	@:noCompletion private function get_videoWidth():Int
	{
		#if openfl_flight_desktop_video
		if (__remoteFrame != null) return __remoteFrame.width;
		#if openfl_flight_desktop_video_info
		if (__stream?.__desktopVideoRetainFrame != true) return __stream?.__desktopVideoWidth ?? 0;
		#end
		final width = flight.Texture.getTextureWidthTexture(__desktopSurface.texture);
		return width < 0 ? 0 : width;
		#elseif openfl_flight_native_host
		return 0;
		#else
		return __flightResource == null ? 0 : Std.int(FlightVideo.getVideoResourceWidth(#if (js && flight_esm) FlightHostWeb.webHostVideo, #end __flightResource));
		#end
	}

	@:noCompletion private override function __getBounds(rect:Rectangle, matrix:Matrix):Void
	{
		var bounds = new Rectangle(0, 0, __width, __height);
		bounds.__transform(bounds, matrix);
		rect.__expand(bounds.x, bounds.y, bounds.width, bounds.height);
	}

	@:noCompletion private override function __hasBoundsContent():Bool
	{
		return __width > 0 && __height > 0;
	}

	@:noCompletion private override function __hitTest(x:Float, y:Float, shapeFlag:Bool):Bool
	{
		if (!visible) return false;
		var matrix = __getWorldTransform();
		matrix.invert();
		var px = matrix.__transformX(x, y);
		var py = matrix.__transformY(x, y);
		return px > 0 && py > 0 && px <= __width && py <= __height;
	}

	@:noCompletion private override function get_height():Float
	{
		return __height * scaleY;
	}

	@:noCompletion private override function set_height(value:Float):Float
	{
		scaleY = 1;
		__height = value;
		#if (js && flight_esm)
		__syncVideoSize();
		#elseif openfl_flight_desktop_video
		__invalidateDesktopVideo();
		#end
		return value;
	}

	@:noCompletion private override function get_width():Float
	{
		return __width * scaleX;
	}

	@:noCompletion private override function set_width(value:Float):Float
	{
		scaleX = 1;
		__width = value;
		#if (js && flight_esm)
		__syncVideoSize();
		#elseif openfl_flight_desktop_video
		__invalidateDesktopVideo();
		#end
		return value;
	}
}
#else
typedef Video = flash.media.Video;
#end
