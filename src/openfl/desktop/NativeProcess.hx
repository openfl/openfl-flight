package openfl.desktop;

#if (haxe4 && !flash && sys && (!flash_doc_gen || air_doc_gen))
import haxe.io.Bytes;
import haxe.io.Eof;
import openfl.errors.Error;
import openfl.errors.IllegalOperationError;
import openfl.events.EventDispatcher;
import openfl.events.IOErrorEvent;
import openfl.events.NativeProcessExitEvent;
import openfl.events.ProgressEvent;
import openfl.net.ObjectEncoding;
import openfl.utils.ByteArray;
import openfl.utils.Endian;
import openfl.utils.IDataInput;
import openfl.utils.IDataOutput;
import sys.io.Process;
import sys.thread.Deque;
import sys.thread.EventLoop;
import sys.thread.Lock;
import sys.thread.Mutex;
import sys.thread.Thread;
#if (hl || cpp)
import openfl.utils._internal.NativeWorkerLoop;
#end

/**
	The NativeProcess class provides command line integration and general
	launching capabilities. The NativeProcess class lets an OpenFL application
	execute native processes on the host operating system. The OpenFL
	application can monitor the standard input (stdin) and standard output
	(stdout) stream of the process as well as the process's standard error
	(stderr) stream.

	The NativeProcess class and its capabilities are only available to Haxe
	"sys" targets and AIR applications installed with a native installer
	("extendedDesktop" profile applications). When debugging an AIR application,
	you can pass the `-profile extendedDesktop` argument to ADL to enable the
	NativeProcess functionality. At runtime, you can check the
	`NativeProcess.isSupported` property to to determine whether native process
	communication is supported.
**/
#if !openfl_debug
@:fileXml('tags="haxe,release"') @:noDebug
#end
class NativeProcess extends EventDispatcher
{
	/**
		Indicates if running native processes is supported in the current
		OpenFL target. This property returns `true` only when running on Haxe
		"sys" targets or the Adobe AIR "extendedDesktop" profile. In addition,
		`NativeProcess.isSupported` is always `false` for applications installed
		as an `.air` file. You must package an AIR application using the ADT
		`-target native` flag or the `-target bundle` flag in order to use the
		NativeProcess class in AIR.
	**/
	public static var isSupported(default, never):Bool = true;

	/**
		Constructs an uninitialized NativeProcess object. Call the `start()`
		method to start the process.
	**/
	public function new()
	{
		super();
		__standardInput = new OutboundPipe();
		__standardOutput = new InboundPipe();
		__standardError = new InboundPipe();
	}

	@:noCompletion private var __process:NativeProcessSession;
	private static final __cwdMutex = new Mutex();

	/**
		Indicates if this native process is currently running. The process is
		running if you have called the `start()` method and the NativeProcess
		object has not yet dispatched an `exit` event. A NativeProcess instance
		corresponds to a single process on the underlying operating system. This
		property remains `true` as long as the underlying operating system
		process is executing (while the native process is starting and until the
		process returns an exit code to the operating system.)
	**/
	public var running(get, never):Bool;

	@:noCompletion private function get_running():Bool
	{
		return __process != null;
	}

	@:noCompletion private var __standardError:InboundPipe;

	/**
		Provides access to the standard error output from this native process.
		As data becomes available on this pipe, the NativeProcess object
		dispatches a ProgressEvent object. If you attempt to read data from this
		stream when no data is available, the NativeProcess object throw an
		EOFError exception.

		The type is IDataInput because data is input from the perspective of the
		current process, even though it is an output stream of the child
		process.
	**/
	public var standardError(get, never):IDataInput;

	@:noCompletion private function get_standardError():IDataInput
	{
		return __standardError;
	}

	@:noCompletion private var __standardOutput:InboundPipe;

	/**
		Provides access to the standard error output from this native process.
		As data becomes available on this pipe, the NativeProcess object
		dispatches a ProgressEvent object. If you attempt to read data from this
		stream when no data is available, the NativeProcess object throw an
		EOFError exception.

		The type is IDataInput because data is input from the perspective of the
		current process, even though it is an output stream of the child
		process.
	**/
	public var standardOutput(get, never):IDataInput;

	@:noCompletion private function get_standardOutput():IDataInput
	{
		return __standardOutput;
	}

	@:noCompletion private var __standardInput:OutboundPipe;

	/**
		Provides access to the standard input of this native process. Use this
		pipe to send data to this process. Each time data is written to the
		input property that data is written to the native process's input pipe
		as soon as possible.

		The type is IDataOutput because data is output from the perspective of
		the current process, even though it is an input stream of the child
		process.
	**/
	public var standardInput(get, never):IDataOutput;

	@:noCompletion private function get_standardInput():IDataOutput
	{
		return __standardInput;
	}

	/**
		Closes the input stream on this process. Some command line applications
		wait until the input stream is closed to start some operations. Once the
		stream is closed it cannot be re-opened until the process exits and is
		started again.
	**/
	public function closeInput():Void
	{
		if (__standardInput.send == null) return;
		__standardInput.send = null;
		__process.input.add(CloseInput);
	}

	/**
		Attempts to exit the native process.
	**/
	public function exit(force:Bool = false):Void
	{
		if (__process != null) __process.kill();
	}

	/**
		Starts the native process identified by the start up info specified.
		Once the process starts, all of the input and output streams will be
		opened. This method returns immediately after the request to start the
		specified process has been made to the operating system. The
		NativeProcess object throws an `IllegalOperationError` exception if the
		process is currently running. The process is running if the `running`
		property of the NativeProcess object returns `true`. If the operating
		system is unable to start the process, an `Error` is thrown.

		A NativeProcess instance corresponds to a single process on the
		underlying operating system. If you want to execute more than one
		instance of the same operating system process concurrently, you can
		create one NativeProcess instance per child process.

		You can call this method whenever the running property of the
		NativeProcess object returns `false`. This means that the NativeProcess
		object can be reused. In other words you can construct a NativeProcess
		instance, call the `start()` method, wait for the `exit` event, and then
		call the `start()` method again. You may use a different
		NativeProcessStartupInfo object as the `info` parameter value in the
		subsequent call to the `start()` method.

		The NativeProcess class and its capabilities are only available to Haxe
		"sys" targets and AIR applications installed with a native installer.
		When debugging AIR, you can pass the `-profile extendedDesktop` argument
		to ADL to enable the NativeProcess functionality. Check the
		`NativeProcess.isSupported` property to to determine whether native
		process communication is supported.

		**Important security considerations:**

		The native process API can run any executable on the user's system. Take
		extreme care when constructing and executing commands. If any part of a
		command to be executed originates from an external source, carefully
		validate that the command is safe to execute. Likewise, your OpenFL
		application should validate data passed to a running process.

		However, validating input can be difficult. To avoid such difficulties,
		it is best to write a native application (such as an EXE file on
		Windows) that has specific APIs. These APIs should process only those
		commands specifically required by the OpenFL application. For example,
		the native application may accept only a limited set of instructions via
		the standard input stream.

		AIR on Windows does not allow you to run .bat files directly. Windows
		.bat files are executed by the command interpreter application
		(cmd.exe). When you invoke a .bat file, this command application can
		interpret arguments passed to the command as additional applications to
		launch. A malicious injection of extra characters in the argument string
		could cause cmd.exe to execute a harmful or insecure application. For
		example, without proper data validation, your AIR application may call
		`myBat.bat myArguments c:/evil.exe`. The command application would
		launch the evil.exe application in addition to running your batch file.

		If you call the `start()` method with a .bat file, the NativeProcess
		object throws an exception. The message property of the Error object
		contains the string "Error #3219: The NativeProcess could not be
		started."
	**/
	public function start(info:NativeProcessStartupInfo):Void
	{
		if (running) throw new IllegalOperationError("This NativeProcess is already running.");
		if (info == null || info.executable == null) throw new Error("The NativeProcess could not be started.", 3219);

		final executable = info.executable.nativePath;
		final directory = info.workingDirectory == null ? null : info.workingDirectory.nativePath;
		final arguments = info.arguments == null ? [] : [for (i in 0...info.arguments.length) info.arguments[i]];
		final child = __spawn(executable, arguments, directory);
		final loop = #if (hl || cpp) NativeWorkerLoop.current() #else Thread.current().events #end;
		final session = new NativeProcessSession(child, loop);
		__process = session;
		__standardOutput.reset();
		__standardError.reset();
		__standardInput.reset(bytes -> session.input.add(WriteInput(bytes)));
		session.start((bytes, standardOutput) -> {
			final pipe = standardOutput ? __standardOutput : __standardError;
			pipe.append(bytes);
			final type = standardOutput ? ProgressEvent.STANDARD_OUTPUT_DATA : ProgressEvent.STANDARD_ERROR_DATA;
			dispatchEvent(new ProgressEvent(type, false, false, bytes.length));
		}, count -> {
			dispatchEvent(new ProgressEvent("standardInputProgress", false, false, count));
		}, (type, error) -> {
			dispatchEvent(new IOErrorEvent(type, false, false, Std.string(error)));
		}, code -> {
			__process = null;
			__standardInput.send = null;
			dispatchEvent(new NativeProcessExitEvent(NativeProcessExitEvent.EXIT, false, false, code));
		});
	}

	private static function __spawn(executable:String, arguments:Array<String>, directory:String):Process
	{
		if (executable == null || executable == "" || !sys.FileSystem.exists(executable) || sys.FileSystem.isDirectory(executable)
			|| (Sys.systemName() == "Windows" && StringTools.endsWith(executable.toLowerCase(), ".bat")))
			throw new Error("The NativeProcess could not be started.", 3219);

		// sys.io.Process inherits the caller's directory and has no cwd parameter.
		__cwdMutex.acquire();
		var previous:Null<String> = null;
		var child:Process = null;
		var failure:haxe.Exception = null;
		try
		{
			if (directory != null)
			{
				previous = Sys.getCwd();
				Sys.setCwd(directory);
			}
			child = new Process(executable, arguments, false);
		}
		catch (error:haxe.Exception)
		{
			failure = error;
		}
		try
		{
			if (previous != null) Sys.setCwd(previous);
		}
		catch (error:haxe.Exception)
		{
			failure = error;
		}
		__cwdMutex.release();
		if (failure != null)
		{
			if (child != null)
			{
				child.kill();
				child.exitCode();
				child.close();
			}
			throw new Error(failure.message, 3219);
		}
		return child;
	}
}

private enum NativeProcessInput
{
	WriteInput(bytes:Bytes);
	CloseInput;
}

#if (cpp && !windows)
@:cppFileCode('#include <signal.h>\n#include <pthread.h>')
#end
private class NativeProcessSession
{
	public final input = new Deque<NativeProcessInput>();
	private final child:Process;
	private final loop:EventLoop;
	private final state = new Mutex();
	private var finished = false;
	private var killed = false;

	public function new(child:Process, loop:EventLoop)
	{
		this.child = child;
		this.loop = loop;
	}

	public function kill():Void
	{
		state.acquire();
		try
		{
			if (!finished && !killed)
			{
				child.kill();
				killed = true;
			}
		}
		catch (error:Dynamic)
		{
			state.release();
			throw error;
		}
		state.release();
	}

	public function start(onData:(Bytes, Bool)->Void, onWritten:Int->Void, onError:(String, Dynamic)->Void, onExit:Float->Void):Void
	{
		final workers = new Lock();
		loop.promise();
		Thread.create(() -> readPipe(true, workers, onData, onError));
		Thread.create(() -> readPipe(false, workers, onData, onError));
		Thread.create(() -> writePipe(workers, onWritten, onError));
		Thread.create(() -> {
			#if (hl || cpp)
			var code:Null<Int> = null;
			while (code == null)
			{
				state.acquire();
				try
				{
					code = child.exitCode(false);
				}
				catch (error:Dynamic)
				{
					code = -1;
				}
				finished = code != null;
				state.release();
				if (code == null) Sys.sleep(0.01);
			}
			#else
			// Some Haxe sys targets only offer the blocking process wait.
			final code = try child.exitCode() catch (_:Dynamic) -1;
			state.acquire();
			finished = true;
			state.release();
			#end
			input.add(CloseInput);
			// Readers post their final data before releasing the lock. EXIT is queued last.
			for (_ in 0...3) workers.wait();
			child.close();
			final exitCode:Float = killed ? Math.NaN : code;
			loop.runPromised(() -> onExit(exitCode));
		});
	}

	private function readPipe(standardOutput:Bool, workers:Lock, onData:(Bytes, Bool)->Void, onError:(String, Dynamic)->Void):Void
	{
		final bytes = Bytes.alloc(8192);
		try
		{
			while (true)
			{
				final count = read(standardOutput, bytes);
				if (count <= 0) break;
				final chunk = bytes.sub(0, count);
				loop.run(() -> onData(chunk, standardOutput));
			}
		}
		catch (_:Eof) {}
		catch (error:Dynamic)
		{
			final type = standardOutput ? IOErrorEvent.STANDARD_OUTPUT_IO_ERROR : IOErrorEvent.STANDARD_ERROR_IO_ERROR;
			loop.run(() -> onError(type, error));
		}
		workers.release();
	}

	private function writePipe(workers:Lock, onWritten:Int->Void, onError:(String, Dynamic)->Void):Void
	{
		#if (cpp && !windows)
		// A child can close its stdin at any moment. Handle EPIPE on this worker.
		untyped __cpp__('sigset_t child_input_signals; sigemptyset(&child_input_signals); sigaddset(&child_input_signals, SIGPIPE); pthread_sigmask(SIG_BLOCK, &child_input_signals, nullptr)');
		#end
		try
		{
			var open = true;
			while (open)
			{
				switch (input.pop(true))
				{
					case CloseInput: open = false;
					case WriteInput(bytes):
						var position = 0;
						while (position < bytes.length)
						{
							final count = write(bytes, position);
							if (count <= 0) throw new Eof();
							position += count;
							loop.run(() -> onWritten(count));
						}
				}
			}
		}
		catch (error:Dynamic)
		{
			loop.run(() -> onError("standardInputIoError", error));
		}
		try
		{
			child.stdin.close();
		}
		catch (error:Dynamic)
		{
			loop.run(() -> onError("standardInputIoError", error));
		}
		workers.release();
	}

	private function read(standardOutput:Bool, bytes:Bytes):Int
	{
		#if hl
		// HashLink's pipe primitives block without releasing the GC rendezvous.
		final handle = @:privateAccess child.p;
		final data = bytes.getData().bytes;
		final length = bytes.length;
		hl.Gc.blocking(true);
		final count = standardOutput ? HashLinkProcessPipe.readOutput(handle, data, 0, length) : HashLinkProcessPipe.readError(handle, data, 0, length);
		hl.Gc.blocking(false);
		return count;
		#else
		return (standardOutput ? child.stdout : child.stderr).readBytes(bytes, 0, bytes.length);
		#end
	}

	private function write(bytes:Bytes, position:Int):Int
	{
		final length = bytes.length - position;
		#if hl
		final handle = @:privateAccess child.p;
		final data = bytes.getData().bytes;
		hl.Gc.blocking(true);
		final count = HashLinkProcessPipe.writeInput(handle, data, position, length);
		hl.Gc.blocking(false);
		return count;
		#else
		return child.stdin.writeBytes(bytes, position, length);
		#end
	}
}

#if hl
private extern class HashLinkProcessPipe
{
	@:hlNative("std", "process_stdout_read")
	static function readOutput(process:hl.Abstract<"hl_process">, bytes:hl.Bytes, position:Int, length:Int):Int;

	@:hlNative("std", "process_stderr_read")
	static function readError(process:hl.Abstract<"hl_process">, bytes:hl.Bytes, position:Int, length:Int):Int;

	@:hlNative("std", "process_stdin_write")
	static function writeInput(process:hl.Abstract<"hl_process">, bytes:hl.Bytes, position:Int, length:Int):Int;
}
#end

private class InboundPipe implements IDataInput
{
	public var bytesAvailable(get, never):Int;
	public var endian(get, set):Endian;
	public var objectEncoding:ObjectEncoding = ObjectEncoding.DEFAULT;
	private var buffer:ByteArray;

	public function new() {}

	public function reset():Void
	{
		buffer = new ByteArray();
	}

	public function append(bytes:Bytes):Void
	{
		if (buffer.position == buffer.length)
		{
			buffer.position = 0;
			buffer.length = 0;
		}
		else if (buffer.position >= 65536 && buffer.position >= buffer.bytesAvailable)
		{
			final unread = new ByteArray();
			unread.endian = buffer.endian;
			buffer.readBytes(unread);
			buffer = unread;
		}
		final position = buffer.position;
		buffer.position = buffer.length;
		buffer.writeBytes(ByteArray.fromBytes(bytes));
		buffer.position = position;
	}

	private inline function readFrom():ByteArray
	{
		if (buffer == null) throw new Error("Cannot perform operation on a NativeProcess that is not running.", 3212);
		return buffer;
	}

	private function get_bytesAvailable():Int return readFrom().bytesAvailable;
	private function get_endian():Endian return readFrom().endian;
	private function set_endian(value:Endian):Endian return readFrom().endian = value;
	public function readBoolean():Bool return readFrom().readBoolean();
	public function readFloat():Float return readFrom().readFloat();
	public function readDouble():Float return readFrom().readDouble();
	public function readByte():Int return readFrom().readByte();
	public function readUnsignedByte():UInt return readFrom().readUnsignedByte();
	public function readShort():Int return readFrom().readShort();
	public function readUnsignedShort():UInt return readFrom().readUnsignedShort();
	public function readInt():Int return readFrom().readInt();
	public function readUnsignedInt():UInt return readFrom().readUnsignedInt();
	public function readBytes(bytes:ByteArray, offset:Int = 0, length:Int = 0):Void readFrom().readBytes(bytes, offset, length);
	public function readUTF():String return readFrom().readUTF();
	public function readUTFBytes(length:Int):String return readFrom().readUTFBytes(length);
	public function readMultiByte(length:Int, charSet:String):String return readFrom().readMultiByte(length, charSet);

	public function readObject():Dynamic
	{
		final source = readFrom();
		source.objectEncoding = objectEncoding;
		return source.readObject();
	}
}

private class OutboundPipe implements IDataOutput
{
	public var send:Bytes->Void;
	public var endian(get, set):Endian;
	public var objectEncoding:ObjectEncoding = ObjectEncoding.DEFAULT;
	private var byteOrder:Endian;

	public function new() {}

	public function reset(send:Bytes->Void):Void
	{
		this.send = send;
		byteOrder = LITTLE_ENDIAN;
	}

	private function requireInput():Void
	{
		if (send == null) throw new Error("Cannot perform operation on a NativeProcess that is not running.", 3212);
	}

	private function get_endian():Endian
	{
		requireInput();
		return byteOrder;
	}

	private function set_endian(value:Endian):Endian
	{
		requireInput();
		return byteOrder = value;
	}

	private inline function writeWith(encode:ByteArray->Void):Void
	{
		requireInput();
		final bytes = new ByteArray();
		bytes.endian = byteOrder;
		encode(bytes);
		if (bytes.length > 0)
		{
			final storage:Bytes = bytes;
			send(storage.length == bytes.length ? storage : storage.sub(0, bytes.length));
		}
	}

	public function writeBoolean(value:Bool):Void writeWith(bytes -> bytes.writeBoolean(value));
	public function writeByte(value:Int):Void writeWith(bytes -> bytes.writeByte(value));
	public function writeDouble(value:Float):Void writeWith(bytes -> bytes.writeDouble(value));
	public function writeFloat(value:Float):Void writeWith(bytes -> bytes.writeFloat(value));
	public function writeInt(value:Int):Void writeWith(bytes -> bytes.writeInt(value));
	public function writeShort(value:Int):Void writeWith(bytes -> bytes.writeShort(value));
	public function writeUnsignedInt(value:UInt):Void writeWith(bytes -> bytes.writeUnsignedInt(value));
	public function writeUTF(value:String):Void writeWith(bytes -> bytes.writeUTF(value));
	public function writeUTFBytes(value:String):Void writeWith(bytes -> bytes.writeUTFBytes(value));
	public function writeMultiByte(value:String, charSet:String):Void writeWith(bytes -> bytes.writeMultiByte(value, charSet));
	public function writeBytes(bytes:ByteArray, offset:Int = 0, length:Int = 0):Void writeWith(dest -> dest.writeBytes(bytes, offset, length));

	public function writeObject(object:Dynamic):Void
	{
		writeWith(bytes -> {
			bytes.objectEncoding = objectEncoding;
			bytes.writeObject(object);
		});
	}
}
#elseif flash
#if air
typedef NativeProcess = flash.desktop.NativeProcess;
#end
#end
