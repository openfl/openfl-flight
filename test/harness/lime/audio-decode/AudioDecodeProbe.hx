package;

import haxe.Json;
import haxe.crypto.Sha1;
import haxe.io.Bytes;
import haxe.io.Path;
import lime.app.Application;
import lime.media.AudioBuffer;
import lime.system.System;
import lime.ui.Window;

/**
	Decodes each file in test/fixtures/media/decode through AudioBuffer.fromFile and AudioBuffer.fromBytes, and prints
	what came out: the format, the frame count, the first and last samples and a digest of them all. Built against the
	stock Lime 8.4.0-rc.1 release with `-D harness_lime_capture`, it writes the reference; against lime-flight, it is
	compared with it (check-behavior.py --suite audio-decode). The fixture folder comes from LIME_AUDIO_DECODE_FIXTURES.
**/
class AudioDecodeProbe extends Application
{
	static final FILES = [
		"aiff-16-stereo.aiff", "aifc-8-mono.aifc", "aifc-16-mono-short-comm.aifc", "au-mulaw-mono.au", "au-linear8-stereo.au", "au-16-stereo.au",
		"headerless.au", "flac-16-stereo.flac", "flac-24-mono.flac", "flac-8-mono.flac", "aiff-truncated.aiff",
		"au-truncated.au", "voc-8-mono.voc", "voc-16-stereo.voc", "voc-8-data16-mono.voc", "voc-extended-stereo.voc",
		"voc-rate-change.voc", "voc-marker.voc", "voc-silence-first.voc", "voc-truncated.voc", "tone.raw", "shn-16-stereo.shn",
		"shn-16-bitshift-mono.shn", "shn-16be-mono.shn", "shn-v0-16-mono.shn", "shn-u8-mono.shn", "shn-s8-stereo.shn", "shn-u16-stereo.shn",
		"shn-ulaw-mono.shn", "shn-alaw-mono.shn", "shn-au1-mono.shn", "shn-au3-mono.shn", "shn-prefixed.shn", "shn-no-quit.shn"
	];

	public function new()
	{
		#if harness_lime_capture
		harness.CaptureProvenance.requireLimeReference("8.4.0-rc.1");
		#end
		super();
	}

	public override function onWindowCreate():Void
	{
		final folder = Sys.getEnv("LIME_AUDIO_DECODE_FIXTURES");
		final observations:Dynamic = {};
		for (name in FILES)
		{
			final path = Path.join([folder, name]);
			Reflect.setField(observations, name, {
				file: describe(AudioBuffer.fromFile(path)),
				bytes: describe(AudioBuffer.fromBytes(lime.utils.Bytes.fromBytes(sys.io.File.getBytes(path))))
			});
		}
		Sys.println(Json.stringify({
			reference: #if harness_lime_capture true #else false #end,
			version: "8.4.0-rc.1",
			target: #if hl "hl" #else "cpp" #end,
			observations: observations
		}));
		System.exit(0);
	}

	static function describe(buffer:AudioBuffer):Dynamic
	{
		if (buffer == null) return null;
		final data = buffer.data == null ? null : buffer.data.toBytes().sub(buffer.data.byteOffset, buffer.data.byteLength);
		final frameSize = Std.int(buffer.channels * buffer.bitsPerSample / 8);
		final result = {
			channels: buffer.channels,
			sampleRate: buffer.sampleRate,
			bitsPerSample: buffer.bitsPerSample,
			frames: data == null || frameSize <= 0 ? null : Std.int(data.length / frameSize),
			first: data == null ? null : data.sub(0, Std.int(Math.min(8, data.length))).toHex(),
			last: data == null ? null : data.sub(Std.int(Math.max(0, data.length - 8)), Std.int(Math.min(8, data.length))).toHex(),
			sha1: data == null ? null : Sha1.make(data).toHex()
		};
		buffer.dispose();
		return result;
	}
}
