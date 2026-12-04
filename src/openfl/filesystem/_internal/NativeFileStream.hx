package openfl.filesystem._internal;

#if (flight >= "0.6.0" && (hl || cpp))
import haxe.io.Bytes;
import haxe.io.BytesBuffer;
import haxe.io.Input;
import haxe.io.Output;
import openfl.errors.EOFError;
import openfl.errors.Error;
import openfl.events.Event;
import openfl.events.IOErrorEvent;
import openfl.events.OutputProgressEvent;
import openfl.events.ProgressEvent;
import openfl.filesystem.FileMode;
import openfl.filesystem.FileStream;
import openfl.utils.ByteArray;
import openfl.utils._internal.NativeWorkerLoop;
import sys.io.File as SysFile;
import sys.io.FileInput;
import sys.io.FileOutput;
import sys.io.FileSeek;
import sys.thread.EventLoop;
import sys.thread.EventLoop.EventHandler;
import sys.thread.Lock;
import sys.thread.Thread;

private typedef WriteSegment = {
	final offset:Int;
	final bytes:BytesBuffer;
};

private enum FileRequest
{
	Read(offset:Int, length:Int, revision:Int);
	Write(segments:Array<WriteSegment>, size:Int);
	Stop;
}

@:access(openfl.filesystem.FileStream)
@:allow(openfl.filesystem.FileStream)
@:allow(openfl.filesystem._internal.NativeBufferedInput)
@:allow(openfl.filesystem._internal.NativeBufferedOutput)
@:noCompletion
class NativeFileStream
{
	private static inline final PAGE_SIZE = 4096000;

	public final input:Input;
	public final output:Output;
	public final path:String;
	public final mode:FileMode;
	public final asynchronous:Bool;

	private final owner:FileStream;
	private final inputFile:FileInput;
	private final outputFile:FileOutput;
	private final loop:EventLoop;
	private final worker:Thread;
	private final stopped:Lock = new Lock();
	private var closing = false;
	private var emitClose = false;
	private var shutdownError:String;

	private var cursor = 0;
	private var fileSize = 0;
	private var buffer = new ByteArray();
	private var bufferStart = 0;
	private var readRevision = 0;
	private var readPending = false;
	private var readComplete = false;
	private var readAheadWait:EventHandler;

	private var queuedWrites:Array<WriteSegment> = [];
	private var pendingBytes = 0;
	private var totalBytes = 0;
	private var writeScheduled = false;
	private var writeFailed = false;

	public function new(owner:FileStream, path:String, mode:FileMode, asynchronous:Bool, truncateOnOpen:Bool = true)
	{
		this.owner = owner;
		this.path = path;
		this.mode = mode;
		this.asynchronous = asynchronous;
		if (mode == READ)
		{
			inputFile = SysFile.read(path, true);
			outputFile = null;
			input = asynchronous ? new NativeBufferedInput(this) : inputFile;
			output = null;
		}
		else
		{
			inputFile = null;
			outputFile = switch (mode)
			{
				case WRITE if (truncateOnOpen): SysFile.write(path, true);
				case APPEND: SysFile.append(path, true);
				case WRITE, UPDATE: SysFile.update(path, true);
				default: throw new Error("Invalid file mode.");
			}
			input = null;
			output = asynchronous ? new NativeBufferedOutput(this) : outputFile;
		}
		try
		{
			fileSize = measure();
			if (mode == APPEND)
			{
				cursor = fileSize;
				outputFile.seek(cursor, SeekBegin);
			}
			if (input != null) input.bigEndian = true;
			if (output != null) output.bigEndian = true;
			loop = asynchronous ? NativeWorkerLoop.current() : null;
			worker = asynchronous ? Thread.create(work) : null;
		}
		catch (error:Dynamic)
		{
			closeFiles();
			throw error;
		}
	}

	public function start():Void
	{
		if (asynchronous && input != null) requestPage();
	}

	public function getPosition():Int
	{
		return asynchronous ? cursor : (inputFile != null ? inputFile.tell() : outputFile.tell());
	}

	public function setPosition(value:Int):Void
	{
		if (!asynchronous)
		{
			if (inputFile != null) inputFile.seek(value, SeekBegin); else outputFile.seek(value, SeekBegin);
			return;
		}
		cursor = value;
		if (inputFile == null) return;

		final bufferEnd = bufferStart + buffer.length;
		if (value >= bufferStart && value <= bufferEnd)
		{
			buffer.position = value - bufferStart;
		}
		else
		{
			readRevision++;
			readComplete = false;
			buffer.clear();
			bufferStart = value;
		}
		requestPage();
	}

	public function available():Int
	{
		if (inputFile != null && asynchronous) return buffer.bytesAvailable;
		return Std.int(Math.max(0, (asynchronous ? fileSize : measure()) - getPosition()));
	}

	private function readBufferedObject():Dynamic
	{
		final start = buffer.position;
		var value:Dynamic;
		try
		{
			value = buffer.readObject();
		}
		catch (error:Dynamic)
		{
			consume(buffer.position - start);
			throw error;
		}
		consume(buffer.position - start);
		return value;
	}

	public function close(notify:Bool, wait:Bool):String
	{
		if (!asynchronous) return closeFiles();
		if (!closing)
		{
			closing = true;
			emitClose = notify;
			stopReadAheadWait();
			flushWrites();
			loop.promise();
			worker.sendMessage(Stop);
		}
		if (!wait) return null;
		stopped.wait();
		return shutdownError;
	}

	private function work():Void
	{
		var outputError:String = null;
		while (true)
		{
			final request:FileRequest = Thread.readMessage(true);
			switch (request)
			{
				case Read(offset, length, revision):
					var bytes:Bytes = null;
					var error:String = null;
					try
					{
						inputFile.seek(offset, SeekBegin);
						final page = Bytes.alloc(length);
						var count = 0;
						while (count < length)
						{
							try
							{
								final read = inputFile.readBytes(page, count, length - count);
								if (read <= 0) break;
								count += read;
							}
							catch (_:haxe.io.Eof)
							{
								break;
							}
						}
						bytes = count == length ? page : page.sub(0, count);
					}
					catch (cause:Dynamic)
					{
						error = Std.string(cause);
					}
					loop.runPromised(() -> finishRead(offset, revision, bytes, error));
				case Write(segments, size):
					if (outputError == null)
					{
						try
						{
							for (segment in segments)
							{
								final bytes = segment.bytes.getBytes();
								if (mode != APPEND) outputFile.seek(segment.offset, SeekBegin);
								outputFile.writeFullBytes(bytes, 0, bytes.length);
							}
							outputFile.flush();
						}
						catch (cause:Dynamic)
						{
							outputError = Std.string(cause);
						}
					}
					final error = outputError;
					loop.runPromised(() -> finishWrite(size, error));
				case Stop:
					final error = closeFiles();
					shutdownError = outputError ?? error;
					loop.runPromised(() -> {
						if (owner.__nativeStream != this) return;
						if (error != null) dispatchError(error);
						if (owner.__nativeStream == this) owner.__finishNativeClose(emitClose);
					});
					stopped.release();
					return;
			}
		}
	}

	private function closeFiles():String
	{
		try
		{
			if (inputFile != null) inputFile.close(); else outputFile.close();
			return null;
		}
		catch (error:Dynamic)
		{
			return Std.string(error);
		}
	}

	private function measure():Int
	{
		if (inputFile != null)
		{
			final offset = inputFile.tell();
			inputFile.seek(0, SeekEnd);
			final length = inputFile.tell();
			inputFile.seek(offset, SeekBegin);
			return length;
		}
		final offset = outputFile.tell();
		outputFile.seek(0, SeekEnd);
		final length = outputFile.tell();
		outputFile.seek(offset, SeekBegin);
		return length;
	}

	private function requestPage():Void
	{
		if (closing || readPending || readComplete || owner.__nativeStream != this) return;
		final offset = bufferStart + buffer.length;
		if (offset >= fileSize)
		{
			stopReadAheadWait();
			readComplete = true;
			final revision = readRevision;
			loop.run(() -> {
				if (!closing && owner.__nativeStream == this && readComplete && revision == readRevision)
					owner.dispatchEvent(new Event(Event.COMPLETE));
			});
			return;
		}
		if (buffer.bytesAvailable >= owner.readAhead)
		{
			if (readAheadWait == null) readAheadWait = loop.repeat(requestPage, 10);
			return;
		}

		stopReadAheadWait();
		readPending = true;
		loop.promise();
		worker.sendMessage(Read(offset, Std.int(Math.min(PAGE_SIZE, fileSize - offset)), readRevision));
	}

	private function stopReadAheadWait():Void
	{
		if (readAheadWait == null) return;
		loop.cancel(readAheadWait);
		readAheadWait = null;
	}

	private function finishRead(offset:Int, revision:Int, bytes:Bytes, error:String):Void
	{
		readPending = false;
		if (closing || owner.__nativeStream != this) return;
		if (revision != readRevision)
		{
			requestPage();
			return;
		}
		if (error != null)
		{
			readComplete = true;
			dispatchError(error);
			return;
		}

		final readPosition = buffer.position;
		if (readPosition > 0)
		{
			final remaining = buffer.bytesAvailable;
			final unread = remaining == 0 ? new ByteArray() : ByteArray.fromBytes((buffer : Bytes).sub(readPosition, remaining));
			unread.objectEncoding = buffer.objectEncoding;
			unread.endian = buffer.endian;
			bufferStart += readPosition;
			buffer = unread;
		}
		final positionInBuffer = buffer.position;
		buffer.position = buffer.length;
		buffer.writeBytes(ByteArray.fromBytes(bytes));
		buffer.position = positionInBuffer;
		if (bytes.length == 0) fileSize = offset;
		if (bytes.length > 0)
			owner.dispatchEvent(new ProgressEvent(ProgressEvent.PROGRESS, false, false, offset + bytes.length, fileSize));
		requestPage();
	}

	private function consume(count:Int):Void
	{
		cursor += count;
		requestPage();
	}

	private function writeSegment(size:Int):WriteSegment
	{
		if (closing || writeFailed) throw new Error("This FileStream object does not have an output stream opened.", 2092);
		if (mode == APPEND) cursor = fileSize;
		var segment = queuedWrites[queuedWrites.length - 1];
		if (segment == null || segment.offset + segment.bytes.length != cursor)
		{
			segment = {offset: cursor, bytes: new BytesBuffer()};
			queuedWrites.push(segment);
		}
		cursor += size;
		if (cursor > fileSize) fileSize = cursor;
		pendingBytes += size;
		totalBytes += size;
		owner.isWriting = true;
		if (!writeScheduled)
		{
			writeScheduled = true;
			loop.run(flushWrites);
		}
		return segment;
	}

	private function flushWrites():Void
	{
		writeScheduled = false;
		if (queuedWrites.length == 0) return;
		final segments = queuedWrites;
		queuedWrites = [];
		var size = 0;
		for (segment in segments) size += segment.bytes.length;
		loop.promise();
		worker.sendMessage(Write(segments, size));
	}

	private function finishWrite(size:Int, error:String):Void
	{
		pendingBytes -= size;
		if (owner.__nativeStream != this) return;
		owner.isWriting = pendingBytes != 0;
		@:privateAccess owner.__file.__fileStatsDirty = true;
		if (error != null)
		{
			if (!writeFailed)
			{
				writeFailed = true;
				dispatchError(error);
			}
			return;
		}
		owner.dispatchEvent(new OutputProgressEvent(OutputProgressEvent.OUTPUT_PROGRESS, false, false, pendingBytes, totalBytes));
	}

	private function dispatchError(message:String):Void
	{
		owner.dispatchEvent(new IOErrorEvent(IOErrorEvent.IO_ERROR, false, false, message));
	}
}

private class NativeBufferedInput extends Input
{
	private final stream:NativeFileStream;
	public function new(stream:NativeFileStream) this.stream = stream;

	public override function readByte():Int
	{
		if (stream.buffer.bytesAvailable == 0) throw new EOFError();
		final value = stream.buffer.readUnsignedByte();
		stream.consume(1);
		return value;
	}

	public override function readBytes(bytes:Bytes, offset:Int, length:Int):Int
	{
		final count = Std.int(Math.min(length, stream.buffer.bytesAvailable));
		if (length > 0 && count == 0) throw new EOFError();
		bytes.blit(offset, stream.buffer, stream.buffer.position, count);
		stream.buffer.position += count;
		stream.consume(count);
		return count;
	}
}

private class NativeBufferedOutput extends Output
{
	private final stream:NativeFileStream;
	public function new(stream:NativeFileStream) this.stream = stream;

	public override function writeByte(value:Int):Void
	{
		stream.writeSegment(1).bytes.addByte(value);
	}

	public override function writeBytes(bytes:Bytes, offset:Int, length:Int):Int
	{
		if (length == 0) return 0;
		stream.writeSegment(length).bytes.addBytes(bytes, offset, length);
		return length;
	}
}
#end
