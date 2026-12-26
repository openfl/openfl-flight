package openfl._internal.flight;

#if (hl || cpp)
import haxe.io.Bytes;
import haxe.io.BytesBuffer;
import haxe.io.Eof;

#if hl
private typedef ChildHandle = hl.Abstract<"flighthost_child">;
private typedef BytePointer = hl.Bytes;
#else
@:include("flighthost_process.h")
@:native("FlighthostChild")
private extern class NativeChildHandle {}
private typedef ChildHandle = cpp.Star<NativeChildHandle>;
private typedef BytePointer = cpp.Star<cpp.UInt8>;
#end

/** Native process and pipe ownership. Join all pipe workers before closing the handle. **/
@:noCompletion
@:unreflective
class ChildProcess
{
	private var handle:ChildHandle;
	private final status = Bytes.alloc(4);

	public static function spawn(executable:String, arguments:Array<String>, ?directory:String):ChildProcess
	{
		final program = Bytes.ofString(executable + "\x00");
		final workingDirectory = directory == null ? null : Bytes.ofString(directory + "\x00");
		final encoded = new BytesBuffer();
		// Keep the buffer addressable even when there are no arguments.
		for (argument in arguments)
		{
			if (argument == null || argument.indexOf("\x00") != -1) throw new haxe.Exception("Invalid native process argument.");
			encoded.addString(argument);
			encoded.addByte(0);
		}
		encoded.addByte(0);
		final args = encoded.getBytes();
		final programPointer = pointer(program);
		final directoryPointer:BytePointer = workingDirectory == null ? null : pointer(workingDirectory);
		final argsPointer = pointer(args);
		#if hl hl.Gc.blocking(true); #end
		final child = ProcessAbi.spawn(programPointer, directoryPointer, argsPointer, arguments.length);
		#if hl hl.Gc.blocking(false); #end
		if (child == null) throw new haxe.Exception("The NativeProcess could not be started.");
		final process = new ChildProcess();
		process.handle = child;
		return process;
	}

	private function new() {}

	public function read(standardOutput:Bool, bytes:Bytes):Int
	{
		final data = pointer(bytes);
		final length = bytes.length;
		#if hl hl.Gc.blocking(true); #end
		final count = ProcessAbi.read(handle, standardOutput ? 1 : 0, data, length);
		#if hl hl.Gc.blocking(false); #end
		if (count < 0) throw new Eof();
		return count;
	}

	public function write(bytes:Bytes, position:Int):Int
	{
		final data = pointer(bytes);
		final length = bytes.length - position;
		#if hl hl.Gc.blocking(true); #end
		final count = ProcessAbi.write(handle, data, position, length);
		#if hl hl.Gc.blocking(false); #end
		if (count < 0) throw new Eof();
		return count;
	}

	public function exitCode(#if !openfl_flight_desktop_process block:Bool #end):Null<Int>
	{
		final data = pointer(status);
		#if hl hl.Gc.blocking(true); #end
		final result = ProcessAbi.wait(handle, #if !openfl_flight_desktop_process block ? 1 : 0, #end data);
		#if hl hl.Gc.blocking(false); #end
		return switch (result)
		{
			case 0: null;
			case 1: status.getInt32(0);
			default: -1;
		};
	}

	public function closeInput():Void ProcessAbi.closeInput(handle);

	public function kill():Void
	{
		if (ProcessAbi.kill(handle) == 0) throw new haxe.Exception("Could not stop the native process.");
	}

	public function close():Void
	{
		if (handle == null) return;
		ProcessAbi.free(handle);
		handle = null;
	}

	private static inline function pointer(bytes:Bytes):BytePointer
	{
		return #if hl bytes.getData().bytes #else cpp.Pointer.arrayElem(bytes.getData(), 0).ptr #end;
	}
}

@:build(lime._internal.flight.NativeBindingBuild.link("native/process", "flighthost_process",
	#if openfl_flight_desktop_process "OPENFL_FLIGHT_PROCESS" #else null #end))
#if cpp
@:include("flighthost_process.h")
#end
private extern class ProcessAbi
{
	#if hl @:hlNative("flighthost_process", "spawn") #else @:native("flighthost_child_spawn") #end
	static function spawn(executable:BytePointer, directory:BytePointer, arguments:BytePointer, count:Int):ChildHandle;

	#if hl @:hlNative("flighthost_process", "read") #else @:native("flighthost_child_read") #end
	static function read(child:ChildHandle, output:Int, bytes:BytePointer, length:Int):Int;

	#if hl @:hlNative("flighthost_process", "write") #else @:native("flighthost_child_write") #end
	static function write(child:ChildHandle, bytes:BytePointer, offset:Int, length:Int):Int;

	#if hl @:hlNative("flighthost_process", "wait") #else @:native("flighthost_child_wait") #end
	static function wait(child:ChildHandle, #if !openfl_flight_desktop_process block:Int, #end code:BytePointer):Int;

	#if hl @:hlNative("flighthost_process", "close_input") #else @:native("flighthost_child_close_input") #end
	static function closeInput(child:ChildHandle):Void;

	#if hl @:hlNative("flighthost_process", "kill") #else @:native("flighthost_child_kill") #end
	static function kill(child:ChildHandle):Int;

	#if hl @:hlNative("flighthost_process", "free") #else @:native("flighthost_child_free") #end
	static function free(child:ChildHandle):Void;
}
#end
