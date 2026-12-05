import haxe.Int64;
import haxe.io.Bytes;
import lime.media.vorbis.VorbisFile;
import sys.io.File;

class LimeVorbisFileProbe
{
	static function main():Void
	{
		#if harness_capture
		Sys.println(harness.CaptureProvenance.requireReference());
		#end
		final path = Sys.args()[0];
		final file = VorbisFile.fromFile(path);
		check(file != null, "file open");
		probe(file);
		file.clear();
		final encoded = File.getBytes(path);
		final memory = VorbisFile.fromBytes(encoded);
		check(memory != null, "memory open");
		#if !harness_capture
		encoded.fill(0, encoded.length, 0);
		#end
		probe(memory);
		memory.clear();
		#if !harness_capture
		memory.clear();
		check(memory.info() == null && memory.read(Bytes.alloc(4), 0, 4) == -131, "cleared handle");
		check(VorbisFile.fromBytes(Bytes.ofString("bad")) == null && VorbisFile.fromFile(path + ".missing") == null, "invalid sources");
		final donor = VorbisFile.fromFile(path);
		final receiver = VorbisFile.fromFile(path);
		check(donor.crosslap(receiver) == 0, "crosslap");
		donor.clear();
		receiver.clear();
		#end
		Sys.println("PASS VorbisFile metadata, packed reads, logical streams and seek modes");
	}

	private static function probe(file:VorbisFile):Void
	{
		check(file.seekable() && file.streams() == 2, "stream discovery");
		check(file.info(0).channels == 2 && file.info(0).rate == 22050 && file.info(1).rate == 44100, "stream formats");
		check(file.info(0).version == 0 && file.info(2) == null, "header version and invalid link");
		check(file.serialNumber(0) == 1592590337 && file.serialNumber(1) == 1592590338, "bitstream serials");
		check(file.pcmTotal(0) == 1024 && file.pcmTotal(1) == 512 && file.pcmTotal() == 1536, "PCM totals");
		check(file.rawTotal() > 0 && file.timeTotal() > 0.058 && file.timeTotal() < 0.059 && file.bitrate() > 0, "file totals");

		final pcm = Bytes.alloc(32);
		pcm.fill(0, pcm.length, 0xAA);
		check(file.pcmSeek(3) == 0 && file.pcmTell() == 3, "exact PCM seek");
		check(file.read(pcm, 3, 24) == 24 && file.bitstream == 0 && file.pcmTell() == 9, "packed PCM read");
		check(pcm.sub(3, 24).toHex() == "1cff0000f6f8000030f300001dee000006ea000027e70000"
			&& pcm.get(2) == 0xAA && pcm.get(27) == 0xAA, "signed 16-bit samples at an offset");
		check(file.pcmSeek(3) == 0 && file.read(pcm, 0, 4, true) == 4 && pcm.sub(0, 4).toHex() == "ff1c0000", "big-endian packing");
		check(file.pcmSeek(0) == 0 && file.read(pcm, 0, 2, false, 1, false) == 2 && pcm.sub(0, 2).toHex() == "9080", "unsigned 8-bit packing");
		check(file.pcmSeek(1024) == 0 && file.read(pcm, 0, 4) == 4 && file.bitstream == 1 && file.info().rate == 44100,
			"reading after a logical-bitstream boundary");
		check(file.pcmSeek(1536) == 0 && file.read(pcm, 0, 4) == 0, "end of stream");

		check(file.pcmSeekLap(128) == 0 && file.pcmTell() == 128, "PCM lapped seek");
		check(file.pcmSeekPage(200) == 0 && file.pcmTell() <= 200, "PCM page seek");
		check(file.pcmSeekPageLap(250) == 0 && file.pcmTell() <= 250, "PCM lapped page seek");
		check(file.rawSeek(0) == 0 && file.rawTell() >= 0, "raw seek");
		check(file.rawSeekLap(0) == 0, "raw lapped seek");
		final seconds = 0.02;
		check(file.timeSeek(seconds) == 0 && Math.abs(file.timeTell() - seconds) < 0.0001, "time seek");
		check(file.timeSeekLap(seconds) == 0 && Math.abs(file.timeTell() - seconds) < 0.0001, "time lapped seek");
		check(file.timeSeekPage(seconds) == 0 && file.timeTell() <= seconds, "time page seek");
		check(file.timeSeekPageLap(seconds) == 0 && file.timeTell() <= seconds, "time lapped page seek");
		check(file.pcmSeek(Int64.make(1, 0)) == -131, "64-bit range check");
		#if !harness_capture
		final comment = file.comment(1);
		check(comment.vendor == "Flight stream two" && comment.userComments.join(",") == "TITLE=Right tone,ARTIST=OpenFL", "Vorbis comments");
		check(file.pcmSeek(0) == 0 && file.readFloat(pcm, 4) == 4 && file.pcmTell() == 4, "planar floating-point read");
		check(Math.abs(pcm.getFloat(0) - 4210 / 32768) < 0.0001 && pcm.getFloat(16) == 0, "float channel order");
		#end
	}

	private static function check(condition:Bool, description:String):Void
	{
		if (!condition) throw 'VorbisFile failed $description.';
	}
}
