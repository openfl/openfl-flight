package flight.host;

import lime._internal.flight.FlightDesktopAudioAuxiliarySlot;
import lime._internal.flight.FlightDesktopAudioSamples;

import lime._internal.flight.AudioClip.AudioClipResource;
#if (js && flight_esm)
import flight.esm.Audio;
import flight.esm.MediaWeb;
import flight.esm.Media;
import flight.esm.types.host_contract.Types.AudioDeviceHandle;
import flight.esm.types.media.Types.AudioChannel;
#elseif flight_host_desktop_audio
import flight.AudioChannel;
import flight.SdlServiceHost;
#if hl
private typedef ChannelPointer = hl.Bytes;
#else
private typedef ChannelPointer = cpp.Star<cpp.Void>;
#end
#end

/** Shared output for decoded audio and the desktop sample stream. **/
@:noCompletion
@:unreflective
class AudioDevice
{
	public static inline final SAMPLE_RATE = 44100;

	public static function clock():Float
	{
		#if (js && flight_esm)
		if (webDevice != null) return MediaWeb.webHostAudioDevice.getDeviceTime(webDevice) * 1000;
		#elseif flight_host_desktop_audio_suspend
		if (desktop != null) return (desktop.suspendedAt ?? haxe.Timer.stamp() * 1000) - desktop.suspendedTime;
		#end
		return haxe.Timer.stamp() * 1000;
	}

	#if (js && flight_esm)
	private static var webDevice:AudioDeviceHandle;

	public static function getWebDevice():AudioDeviceHandle
	{
		if (webDevice == null)
		{
			try webDevice = MediaWeb.webHostAudioDevice.createDevice(SAMPLE_RATE) catch (_) {}
		}
		return webDevice;
	}

	public static function getWebContext():js.html.audio.AudioContext
	{
		final device = getWebDevice();
		return device == null ? null : untyped MediaWeb.webHostAudioDevice.getDeviceAudioContext(device);
	}
	#elseif flight_host_desktop_audio
	public static var desktop(default, null):AudioDevice;
	public final update = new HostSignal<AudioDevice>();
	public final closing = new HostSignal<AudioDevice>();
	private var services:SdlServiceHost;
	private var device:Int = 0;
	#if flight_host_desktop_audio_suspend
	private var suspendedAt:Null<Float>;
	private var suspendedTime:Float = 0;
	#end

	public static function attach(services:SdlServiceHost):AudioDevice
	{
		final output = new AudioDevice();
		output.services = services;
		desktop = output;
		return output;
	}

	private function new() {}

	public function getHandle():Int
	{
		if (desktop == this && device == 0)
		{
			device = DesktopAudioAbi.open(services, SAMPLE_RATE);
			#if flight_host_desktop_audio_suspend
			if (device != 0 && suspendedAt != null && !DesktopAudioAbi.setSuspended(services, device, true))
			{
				DesktopAudioAbi.close(services, device);
				device = 0;
			}
			#end
		}
		return device;
	}
	#if flight_host_desktop_audio_suspend
	/** Pauses or resumes mixing without consuming queued audio or moving any playback cursor. **/
	public function setSuspended(suspended:Bool):Bool
	{
		if (desktop != this) return false;
		if (suspended == (suspendedAt != null)) return true;
		if (device != 0 && !DesktopAudioAbi.setSuspended(services, device, suspended)) return false;
		final now = haxe.Timer.stamp() * 1000;
		if (suspended) suspendedAt = now;
		else
		{
			suspendedTime += now - suspendedAt;
			suspendedAt = null;
		}
		return true;
	}
	#end
	#if flight_host_desktop_audio_samples
	public function openSamples():FlightDesktopAudioSamples
	{
		final handle = getHandle();
		return handle == 0 ? null : FlightDesktopAudioSamples.open(services, handle);
	}
	#end

	public function pump():Void
	{
		if (device != 0) update.dispatch(this);
	}

	#if flight_host_desktop_audio_aux_echo
	public function openAuxiliarySlot():FlightDesktopAudioAuxiliarySlot
	{
		final handle = getHandle();
		return handle == 0 ? null : FlightDesktopAudioAuxiliarySlot.open(services, handle);
	}
	#end

	public function close():Void
	{
		if (desktop != this) return;
		desktop = null;
		try
		{
			closing.dispatch(this);
		}
		catch (error:haxe.Exception)
		{
			release();
			throw error;
		}
		release();
	}

	private function release():Void
	{
		update.clear();
		closing.clear();
		if (device != 0) DesktopAudioAbi.close(services, device);
		device = 0;
	}
	#end

	#if (flight_host_desktop_audio || (js && flight_esm))
	public static function play(resource:AudioClipResource, time:Float, gain:Float, pan:Float, loops:Int = 0):AudioChannel
	{
		#if (js && flight_esm)
		final rate = Audio.getAudioResourceSampleRate(resource);
		if (rate < 3000 || rate > 768000) return null;
		final device = getWebDevice();
		if (device == null) return null;
		final channel = Media.playAudioResource(MediaWeb.webHostAudioDevice, device, resource, {
			currentTime: time,
			gain: gain,
			loops: loops
		});
		if (channel != null && pan != 0) Media.setAudioChannelPan(channel, pan);
		return channel;
		#else
		final output = desktop;
		if (output == null) return null;
		final device = output.getHandle();
		return device == 0 ? null : cast DesktopAudioAbi.play(output.services, device, resource, time, gain, pan, loops);
		#end
	}
	#end
}

#if flight_host_desktop_audio
#if cpp
@:include("openfl_desktop_audio.h")
#end
private extern class DesktopAudioAbi
{
	#if hl @:hlNative("flight", "openfl_desktop_audio_open") #else @:native("openfl_desktop_audio_open") #end
	static function open(host:SdlServiceHost, sampleRate:Single):Int;

	#if hl @:hlNative("flight", "openfl_desktop_audio_close") #else @:native("openfl_desktop_audio_close") #end
	static function close(host:SdlServiceHost, device:Int):Void;
	#if flight_host_desktop_audio_suspend
	#if hl @:hlNative("flight", "openfl_desktop_audio_set_suspended") #else @:native("openfl_desktop_audio_set_suspended") #end
	static function setSuspended(host:SdlServiceHost, device:Int, suspended:Bool):Bool;
	#end

	#if hl @:hlNative("flight", "openfl_desktop_audio_play") #else @:native("openfl_desktop_audio_play") #end
	static function play(host:SdlServiceHost, device:Int, resource:AudioClipResource, time:Single, gain:Single, pan:Single, loops:Int):ChannelPointer;
}
#end
