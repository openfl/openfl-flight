import openfl.Vector;
import openfl.desktop.NativeProcess;
import openfl.desktop.NativeProcessStartupInfo;
import openfl.events.IOErrorEvent;
import openfl.events.NativeProcessExitEvent;
import openfl.events.ProgressEvent;
import openfl.filesystem.File;
import openfl.net.ObjectEncoding;
import openfl.utils.ByteArray;
import sys.thread.Thread;

class NativeProcessSmoke
{
	static function main():Void
	{
		final mainThread = Thread.current();
		final process = new NativeProcess();
		final info = new NativeProcessStartupInfo();
		final output = new StringBuf();
		final error = new StringBuf();
		final binary = new ByteArray();
		final data = "line with spaces and é\n";
		var sent:Float = 0;
		var exitCount = 0;
		var failure:String = null;
		final directory = Sys.args()[0];
		final cwd = Sys.getCwd();
		final out = process.standardOutput;
		final input = process.standardInput;
		final err = process.standardError;
		if (!NativeProcess.isSupported || process.running) throw "Incorrect initial NativeProcess state.";

		process.addEventListener(ProgressEvent.STANDARD_OUTPUT_DATA, event -> {
			if (Thread.current() != mainThread || !process.running) throw "stdout callback left the initiating thread.";
			if (exitCount == 2) out.readBytes(binary, binary.length);
			else output.add(out.readUTFBytes(out.bytesAvailable));
		});
		process.addEventListener(ProgressEvent.STANDARD_ERROR_DATA, event -> {
			if (Thread.current() != mainThread || !process.running) throw "stderr callback left the initiating thread.";
			error.add(err.readUTFBytes(err.bytesAvailable));
		});
		process.addEventListener("standardInputProgress", (event:ProgressEvent) -> {
			if (Thread.current() != mainThread || !process.running) throw "stdin callback left the initiating thread.";
			sent += event.bytesLoaded;
		});
		process.addEventListener(IOErrorEvent.STANDARD_OUTPUT_IO_ERROR, event -> failure = event.text);
		process.addEventListener(IOErrorEvent.STANDARD_ERROR_IO_ERROR, event -> failure = event.text);
		process.addEventListener("standardInputIoError", (event:IOErrorEvent) -> failure = event.text);
		process.addEventListener(NativeProcessExitEvent.EXIT, event -> {
			if (Thread.current() != mainThread || process.running || failure != null) throw 'Incorrect process exit state $failure';
			exitCount++;
			if (exitCount == 1)
			{
				if (event.exitCode != 7 || output.toString() != data || error.toString() != "stderr marker"
					|| sent != haxe.io.Bytes.ofString(data).length) throw "Process did not forward stdin, stdout, stderr and exit code.";
				if (out != process.standardOutput || input != process.standardInput || err != process.standardError)
					throw "Process stream wrappers changed identity.";
				info.arguments = Vector.ofValues("-c", "printf '%s' \"$PWD\"; printf '%s' \"$1\"", "sh", " / argument with spaces");
				process.start(info);
				process.closeInput();
			}
			else if (exitCount == 2)
			{
				if (event.exitCode != 0 || output.toString() != data + haxe.io.Path.removeTrailingSlashes(sys.FileSystem.fullPath(directory)) + " / argument with spaces")
					throw "The restarted process failed to preserve cwd or arguments.";
				info.executable = new File("/bin/cat");
				info.arguments = null;
				process.start(info);
				input.objectEncoding = ObjectEncoding.AMF3;
				input.endian = BIG_ENDIAN;
				input.writeBoolean(false);
				input.writeUTF("é");
				input.writeObject({name: "pipe"});
				process.closeInput();
			}
			else if (exitCount == 3)
			{
				binary.position = 0;
				binary.endian = BIG_ENDIAN;
				binary.objectEncoding = ObjectEncoding.AMF3;
				if (event.exitCode != 0 || binary.readBoolean() || binary.readUTF() != "é" || binary.readObject().name != "pipe")
					throw "The binary pipe altered its payload.";
				info.executable = new File("/bin/sleep");
				info.arguments = Vector.ofValues("5");
				process.start(info);
				process.exit(true);
			}
			else if (!Math.isNaN(event.exitCode))
			{
				throw "A forced process exit did not report Math.NaN.";
			}
		});

		info.executable = new File("/bin/sh");
		info.workingDirectory = new File(directory);
		info.arguments = Vector.ofValues("-c", "printf 'stderr marker' >&2; cat; exit 7");
		process.start(info);
		if (!process.running || Sys.getCwd() != cwd) throw "Process start did not leave the caller's cwd intact.";
		input.writeUTFBytes(data);
		process.closeInput();
		process.closeInput();

		final deadline = Sys.time() + 10;
		while (exitCount < 4 && Sys.time() < deadline)
		{
			mainThread.events.progress();
			Sys.sleep(0.01);
		}
		if (exitCount != 4) throw "Timed out waiting for native exits.";
		Sys.println("PASS native stdin, stdout, stderr, cwd, arguments, binary payload, restart, and forced exit");
	}
}
