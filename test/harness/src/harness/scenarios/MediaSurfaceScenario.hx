package harness.scenarios;

import openfl.events.Event;
#if sys
// sys-only in stock OpenFL 9.6.0 (`#if (!flash && sys && ...)`): the browser overlay holds stock HTML5's values without it
import openfl.media.AudioPlaybackMode;
import openfl.media.CameraPosition;
#end
import openfl.media.Sound;
import openfl.media.SoundChannel;
import openfl.media.SoundMixer;
import openfl.media.Video;
import openfl.net.NetStream;

@:access(openfl.media.SoundChannel)
@:access(openfl.media.SoundMixer)
@:access(openfl.media.Video)
class MediaSurfaceScenario
{
	public static function run():Dynamic
	{
		return {
			soundSurface: testSoundSurface(),
			channelCompletion: testChannelCompletion(),
			mixerSurface: testMixerSurface(),
			videoSampling: testVideoSampling(),
			constants: testConstants()
		};
	}

	private static function testSoundSurface():Dynamic
	{
		var sound = new Sound();
		return {
			hasClose: Reflect.isFunction(sound.close),
			hasCompressedLoader: Reflect.isFunction(sound.loadCompressedDataFromByteArray),
			hasPCMLoader: Reflect.isFunction(sound.loadPCMFromByteArray),
			extractAbsent: Type.getInstanceFields(Sound).indexOf("extract") == -1,
			hasFromFile: Reflect.isFunction(Sound.fromFile),
			hasLoadFromFile: Reflect.isFunction(Sound.loadFromFile),
			hasLoadFromFiles: Reflect.isFunction(Sound.loadFromFiles)
		};
	}

	private static function testChannelCompletion():Dynamic
	{
		var sound = new Sound();
		var channel = sound.play();
		var events = 0;
		if (channel != null)
		{
			channel.addEventListener(Event.SOUND_COMPLETE, function(_):Void events++);
			#if harness_capture
			channel.audioSource_onComplete();
			#else
			channel.__flight_onComplete();
			#end
		}
		return {
			channelIsNull: channel == null,
			events: events,
			positionAfterComplete: channel == null ? -1 : channel.position
		};
	}

	private static function testMixerSurface():Dynamic
	{
		var fields = Type.getClassFields(SoundMixer);
		return {
			computeSpectrumAbsent: fields.indexOf("computeSpectrum") == -1,
			audioPlaybackModeAbsent: fields.indexOf("audioPlaybackMode") == -1
		};
	}

	private static function testVideoSampling():Dynamic
	{
		var video = new Video();
		var stream = new NetStream(null);
		video.attachNetStream(stream);
		Reflect.setField(video, "smoothing", true);
		#if harness_capture
		var linear = video.smoothing ? "linear" : "nearest";
		#elseif openfl_flight_native_host
		video.__enterFrame(0);
		var linear = video.__desktopSurface.isLinear() ? "linear" : "nearest";
		#else
		video.__enterFrame(0);
		var linear = video.__flightTexture.sampler.magFilter;
		#end
		Reflect.setField(video, "smoothing", false);
		#if harness_capture
		var nearest = video.smoothing ? "linear" : "nearest";
		#elseif openfl_flight_native_host
		video.__enterFrame(0);
		var nearest = video.__desktopSurface.isLinear() ? "linear" : "nearest";
		#else
		video.__enterFrame(0);
		var nearest = video.__flightTexture.sampler.magFilter;
		#end
		video.clear();
		return {
			linear: linear,
			nearest: nearest,
			streamRetainedAfterClear: video.__stream == stream,
			attachCameraAbsent: Type.getInstanceFields(Video).indexOf("attachCamera") == -1
		};
	}

	private static function testConstants():Dynamic
	{
		return {
			audio: #if sys [Std.string(AudioPlaybackMode.AMBIENT), Std.string(AudioPlaybackMode.MEDIA), Std.string(AudioPlaybackMode.VOICE)] #else null #end,
			camera: #if sys [Std.string(CameraPosition.BACK), Std.string(CameraPosition.FRONT), Std.string(CameraPosition.UNKNOWN)] #else null #end
		};
	}
}
