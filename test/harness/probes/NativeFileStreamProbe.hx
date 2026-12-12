import haxe.io.Bytes;
import openfl.display._internal.FlightDesktopHost;
import openfl.display._internal.FlightDesktopHost.FlightDesktopBackend;
import openfl.events.Event;
import openfl.events.FileListEvent;
import openfl.events.IOErrorEvent;
import openfl.events.OutputProgressEvent;
import openfl.events.ProgressEvent;
import openfl.filesystem.File;
import openfl.filesystem.FileMode;
import openfl.filesystem.FileStream;
import openfl.net.ObjectEncoding;
import openfl.utils.ByteArray;
import openfl.utils.Endian;
import sys.io.File as SysFile;
import sys.thread.Thread;

class NativeFileStreamProbe
{
	private static inline final PAGE_SIZE = 4096000;

	static function main():Void
	{
		final backend = Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND") == "winit" ? FlightDesktopBackend.WINIT : FlightDesktopBackend.SDL;
		final host = new FlightDesktopHost("OpenFL FileStream test", 160, 100, true, Sys.args()[0], "file-stream-test", backend);
		final directory = File.createTempDirectory();
		directory.createDirectory();
		final owner = Thread.current();
		var done = false;
		try
		{
			verifyRead(directory, owner, () -> verifyWrites(directory, owner, () -> verifyObjects(directory, () ->
				verifyFileOperations(directory, owner, () -> done = true))));
			final deadline = Sys.time() + 8;
			while (!done && Sys.time() < deadline && host.pump(true)) Sys.sleep(0.005);
			if (!done) throw new haxe.Exception("The native FileStream test timed out.");
		}
		catch (error:Dynamic)
		{
			host.close();
			directory.deleteDirectory(true);
			throw error;
		}
		host.close();
		directory.deleteDirectory(true);
		Sys.println("OPENFL_NATIVE_FILE_STREAM_OK");
	}

	private static function verifyRead(directory:File, owner:Thread, done:Void->Void):Void
	{
		final file = directory.resolvePath("paged.bin");
		final data = Bytes.alloc(PAGE_SIZE + 3);
		data.set(0, 0x31);
		data.set(PAGE_SIZE - 1, 0x32);
		data.blit(PAGE_SIZE, Bytes.ofHex("e180ff"), 0, 3);
		SysFile.saveBytes(file.nativePath, data);

		final reader = new FileStream();
		reader.readAhead = 0;
		var returned = false;
		var progress = 0;
		reader.addEventListener(IOErrorEvent.IO_ERROR, event -> throw event.text);
		reader.addEventListener(ProgressEvent.PROGRESS, function(event)
		{
			progress++;
			if (!returned || !(Thread.current() == owner) || event.bytesTotal != data.length)
				throw "FileStream progress was not delivered on the owner loop.";
			if (progress == 1)
			{
				if (event.bytesLoaded != PAGE_SIZE || reader.bytesAvailable != PAGE_SIZE || reader.readUnsignedByte() != 0x31)
					throw "The first read-ahead page was unavailable.";
				reader.position = PAGE_SIZE - 1;
				if (reader.readUnsignedByte() != 0x32) throw "An in-buffer seek lost the last byte of the first page.";
			}
			else if (progress == 2)
			{
				if (event.bytesLoaded != data.length || reader.bytesAvailable != 3)
					throw "The final read-ahead page was unavailable.";
				final tail = new ByteArray();
				reader.readBytes(tail);
				if (tail.length != 3 || tail.readUnsignedByte() != 0xe1 || tail.readUnsignedByte() != 0x80 || tail.readUnsignedByte() != 0xff)
					throw "The final page data was corrupted.";
			}
			else
			{
				throw "The same read-ahead page was delivered twice.";
			}
		});
		reader.addEventListener(Event.COMPLETE, function(_)
		{
			if (progress != 2 || reader.bytesAvailable != 0 || reader.position != data.length)
				throw "The progressive read completed in the wrong state.";
			reader.close();
		});
		reader.addEventListener(Event.CLOSE, _ -> done());
		reader.openAsync(file, FileMode.READ);
		returned = true;
		openfl.utils._internal.NativeWorkerLoop.current().run(() -> reader.readAhead = 1);
	}

	private static function verifyWrites(directory:File, owner:Thread, done:Void->Void):Void
	{
		final file = directory.resolvePath("pending.bin");
		final writer = new FileStream();
		var progress = 0;
		writer.addEventListener(IOErrorEvent.IO_ERROR, event -> throw event.text);
		writer.addEventListener(OutputProgressEvent.OUTPUT_PROGRESS, function(event)
		{
			if (!(Thread.current() == owner) || event.bytesPending < 0 || event.bytesTotal != 7)
				throw "Unexpected FileStream output progress.";
			progress++;
		});
		writer.addEventListener(Event.CLOSE, function(_)
		{
			if (writer.isWriting || progress != 1 || SysFile.getContent(file.nativePath) != "abZdef")
				throw "Closing the writer lost ordered writes.";
			verifyReplacement(directory, file, done);
		});

		writer.openAsync(file, FileMode.WRITE);
		writer.writeUTFBytes("abcdef");
		writer.position = 2;
		writer.writeByte("Z".code);
		if (!writer.isWriting || writer.position != 3) throw "The queued writer lost its logical position.";
		writer.close();
	}

	private static function verifyReplacement(directory:File, file:File, done:Void->Void):Void
	{
		final next = directory.resolvePath("replacement.bin");
		final writer = new FileStream();
		final unexpected = function(_:Event):Void throw "Reopening dispatched an event from the earlier stream.";
		writer.addEventListener(Event.CLOSE, unexpected);
		writer.addEventListener(OutputProgressEvent.OUTPUT_PROGRESS, unexpected);
		writer.openAsync(file, FileMode.WRITE);
		writer.writeUTFBytes("prior");
		writer.open(next, FileMode.WRITE);
		writer.writeUTFBytes("replacement");
		writer.close();
		if (SysFile.getContent(file.nativePath) != "prior" || SysFile.getContent(next.nativePath) != "replacement")
			throw "Reopening lost bytes or routed them to the wrong file.";

		// Leave time for stale native callbacks to run before declaring success.
		final loop = openfl.utils._internal.NativeWorkerLoop.current();
		loop.run(done);
	}

	private static function verifyObjects(directory:File, done:Void->Void):Void
	{
		final file = directory.resolvePath("objects.bin");
		final writer = new FileStream();
		writer.addEventListener(IOErrorEvent.IO_ERROR, event -> throw event.text);
		writer.addEventListener(Event.CLOSE, function(_)
		{
			final bytes = SysFile.getBytes(file.nativePath);
			if (bytes.toHex() != "0800000079353a68656c6c6f020000006937")
				throw "Asynchronous FileStream object bytes differ from OpenFL 9.5.2.";
			final paged = Bytes.alloc(PAGE_SIZE + 6);
			paged.blit(0, bytes, 0, 12);
			paged.blit(PAGE_SIZE, bytes, 12, 6);
			SysFile.saveBytes(file.nativePath, paged);

			final reader = new FileStream();
			reader.readAhead = 1;
			reader.addEventListener(IOErrorEvent.IO_ERROR, event -> throw event.text);
			reader.addEventListener(ProgressEvent.PROGRESS, function(event)
			{
				if (event.bytesLoaded == PAGE_SIZE)
				{
					if (reader.readObject() != "hello" || reader.position != 12)
						throw "The first asynchronous object did not consume exactly one frame.";
					reader.position = PAGE_SIZE;
				}
			});
			reader.addEventListener(Event.COMPLETE, function(_)
			{
				if (reader.readObject() != 7 || reader.position != paged.length || reader.bytesAvailable != 0 || reader.endian != BIG_ENDIAN)
					throw "The next page lost the asynchronous object encoding or byte order.";
				reader.close();
			});
			reader.addEventListener(Event.CLOSE, _ -> done());
			openWithObjectDefaults(reader, file, FileMode.READ);
		});
		openWithObjectDefaults(writer, file, FileMode.WRITE);
		writer.writeObject("hello");
		writer.writeObject(7);
		writer.close();
	}

	private static function openWithObjectDefaults(stream:FileStream, file:File, mode:FileMode):Void
	{
		final encoding = ByteArray.defaultObjectEncoding;
		final endian = ByteArray.defaultEndian;
		ByteArray.defaultObjectEncoding = ObjectEncoding.LARGE_HXSF;
		ByteArray.defaultEndian = Endian.LITTLE_ENDIAN;
		stream.openAsync(file, mode);
		ByteArray.defaultObjectEncoding = encoding;
		ByteArray.defaultEndian = endian;
		stream.objectEncoding = ObjectEncoding.AMF3;
		stream.endian = Endian.BIG_ENDIAN;
	}

	private static function verifyFileOperations(directory:File, owner:Thread, done:Void->Void):Void
	{
		final folder = directory.resolvePath("worker");
		folder.createDirectory();
		final source = folder.resolvePath("source.txt");
		final copy = folder.resolvePath("copy.txt");
		final moved = folder.resolvePath("moved.txt");
		final original = source.nativePath;
		SysFile.saveContent(original, "contents");
		var copyReturned = false;
		source.addEventListener(IOErrorEvent.IO_ERROR, event -> throw event.text);
		source.addEventListener(Event.COMPLETE, function(_)
		{
			if (!copyReturned || Thread.current() != owner || SysFile.getContent(copy.nativePath) != "contents")
				throw "The async copy used the wrong path or event loop.";
			copy.moveToAsync(moved);
		});
		copy.addEventListener(IOErrorEvent.IO_ERROR, event -> throw event.text);
		copy.addEventListener(Event.COMPLETE, function(_)
		{
			if (Thread.current() != owner || copy.exists || SysFile.getContent(moved.nativePath) != "contents")
				throw "The async move did not complete on the owner loop.";
			moved.deleteFileAsync();
		});
		moved.addEventListener(Event.COMPLETE, function(_)
		{
			if (Thread.current() != owner || moved.exists) throw "The async file delete did not complete on the owner loop.";
			moved.deleteFileAsync();
		});
		moved.addEventListener(IOErrorEvent.IO_ERROR, function(event)
		{
			if (Thread.current() != owner || event.errorID != 0 || event.text != "")
				throw "The failed delete differs from OpenFL 9.5.2.";
			folder.getDirectoryListingAsync();
			folder.cancel();
		});

		var cancellations = 0;
		var listings = 0;
		folder.addEventListener(Event.CANCEL, function(_)
		{
			if (Thread.current() != owner) throw "The cancel event left the owner loop.";
			cancellations++;
			folder.getDirectoryListingAsync();
		});
		folder.addEventListener(FileListEvent.DIRECTORY_LISTING, function(event)
		{
			listings++;
			if (Thread.current() != owner || cancellations != 1 || listings != 1 || event.files.length != 1 || event.files[0].nativePath != original)
				throw "Canceling and replacing the directory listing produced an unexpected result.";
			folder.deleteDirectoryAsync(true);
		});
		folder.addEventListener(IOErrorEvent.IO_ERROR, event -> throw event.text);
		folder.addEventListener(Event.COMPLETE, function(_)
		{
			if (Thread.current() != owner || folder.exists) throw "The async directory delete did not complete on the owner loop.";
			done();
		});

		source.copyToAsync(copy);
		source.nativePath = folder.resolvePath("changed.txt").nativePath;
		copyReturned = true;
	}
}
