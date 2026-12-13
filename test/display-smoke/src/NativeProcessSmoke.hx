import openfl.Vector;
import openfl.desktop.NativeProcess;
import openfl.desktop.NativeProcessStartupInfo;
import openfl.events.IOErrorEvent;
import openfl.events.NativeProcessExitEvent;
import openfl.events.ProgressEvent;
import openfl.filesystem.File;
import openfl.filesystem.FileMode;
import openfl.filesystem.FileStream;
import openfl.net.ObjectEncoding;
import openfl.utils.ByteArray;
import sys.thread.Deque;
import sys.thread.Lock;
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

		final nonExecutable = haxe.io.Path.join([directory, "native-process-nonexecutable"]);
		sys.io.File.saveContent(nonExecutable, "This file cannot be executed.");
		info.executable = new File(nonExecutable);
		try
		{
			process.start(info);
			throw "The OS launch failure must throw before start returns.";
		}
		catch (error:openfl.errors.Error)
		{
			if (error.errorID != 3219 || process.running) throw error;
		}
		sys.FileSystem.deleteFile(nonExecutable);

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
				if (event.exitCode != 127 || output.toString() != data || error.toString() != "stderr marker"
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
					throw 'The restarted process failed to preserve cwd or arguments. Code: ${event.exitCode}, stdout: ${output.toString()}';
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
		info.arguments = Vector.ofValues("-c", "printf 'stderr marker' >&2; cat; exit 127");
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
		checkConcurrentDirectories(directory);
		Sys.println("PASS native pipes, restart, forced exit and concurrent working-directory isolation");
	}

	static function checkConcurrentDirectories(directory:String):Void
	{
		final root = sys.FileSystem.fullPath(directory);
		final parent = haxe.io.Path.join([root, "parent"]);
		final children = ["first", "second"];
		final marker = "native-process-cwd.txt";
		for (entry in ["parent"].concat(children))
		{
			final path = haxe.io.Path.join([root, entry]);
			sys.FileSystem.createDirectory(path);
			sys.io.File.saveContent(haxe.io.Path.join([path, marker]), entry);
		}

		final cwd = Sys.getCwd();
		final start = new Lock();
		final started = new Lock();
		final launches = new Lock();
		final stop = new Lock();
		final reader = new Lock();
		final errors = new Deque<String>();
		Sys.setCwd(parent);

		Thread.createWithEventLoop(() -> {
			final stream = new FileStream();
			var reads = 0;
			try
			{
				do
				{
					stream.open(new File("./" + marker), FileMode.READ);
					final data = stream.readUTFBytes(stream.bytesAvailable);
					stream.close();
					if (data != "parent") throw 'Relative FileStream opened the child directory: $data';
					if (++reads == 1) started.release();
				}
				while (!stop.wait(0));
			}
			catch (failure:Dynamic)
			{
				errors.add(Std.string(failure));
				if (reads == 0) started.release();
			}
			reader.release();
		});

		for (entry in children)
		{
			Thread.createWithEventLoop(() -> {
				final info = new NativeProcessStartupInfo();
				info.executable = new File("/bin/cat");
				info.workingDirectory = new File(haxe.io.Path.join([root, entry]));
				info.arguments = Vector.ofValues(marker);
				final process = new NativeProcess();
				var remaining = 32;
				function launch():Void
				{
					try
					{
						process.start(info);
						process.closeInput();
					}
					catch (failure:Dynamic)
					{
						errors.add(Std.string(failure));
						launches.release();
					}
				}
				process.addEventListener(NativeProcessExitEvent.EXIT, event -> {
					final bytes = process.standardOutput;
					final data = bytes.readUTFBytes(bytes.bytesAvailable);
					if (event.exitCode != 0 || data != entry)
					{
						errors.add('Expected child in $entry, got $data (exit ${event.exitCode})');
						launches.release();
					}
					else if (--remaining == 0) launches.release();
					else launch();
				});
				start.wait();
				launch();
			});
		}

		if (!started.wait(5)) throw "The relative FileStream worker did not start.";
		for (_ in children) start.release();
		for (_ in children) if (!launches.wait(15)) throw "Timed out waiting for concurrent child processes.";
		stop.release();
		if (!reader.wait(5)) throw "The relative FileStream worker did not finish.";
		Sys.setCwd(cwd);
		final failure = errors.pop(false);
		if (failure != null) throw failure;
	}

}
