import haxe.io.Bytes;
import haxe.io.Path;
import openfl.display._internal.FlightDesktopHost;
import openfl.display._internal.FlightDesktopHost.FlightDesktopBackend;
import openfl.system.System;
import sys.FileSystem;
import sys.io.File;

@:access(openfl.display._internal.FlightDesktopHost)
class FlightDesktopHostProbe
{
	static inline final TITLE = "OpenFL Flight desktop probe é";
	static inline final NAMESPACE = "openfl-flight-probe";

	static function main():Void
	{
		final args = Sys.args();
		final checkKeyboard = args.length == 2 && args[1] == "--keyboard";
		final checkSystemExit = args.length == 2 && args[1] == "--system-exit";
		require(args.length == 1 || checkKeyboard || checkSystemExit,
			"Supply an absolute path to an empty service storage directory and optionally --keyboard or --system-exit.");
		final root = args[0];
		require(Path.isAbsolute(root) && FileSystem.exists(root) && FileSystem.isDirectory(root) && FileSystem.readDirectory(root).length == 0,
			"Service storage must be an existing, empty directory.");

		var rejected = false;
		try
		{
			new FlightDesktopHost("Invalid", 0, 48, false, root, NAMESPACE);
		}
		catch (_:haxe.Exception)
		{
			rejected = true;
		}
		require(rejected, "Host accepted a zero-width window.");

		final host = new FlightDesktopHost(TITLE, 160, 100, true, root, NAMESPACE, FlightDesktopBackend.WINIT);
		try
		{
			require(FlightDesktopHost.current == host, "The live desktop host is unavailable to System.");
			require(host.wgpuDevice != null && host.renderTarget != null, "Missing WGPU device or render target.");
			require(host.inputSource != null && host.inputIngress != null, "Missing Winit input capabilities.");
			require(host.lifecycle != null && host.appLoop != null, "Missing Winit lifecycle or app-loop capability.");
			if (Sys.systemName() != "Windows")
			{
				final services = host.services;
				require(services != null && flight.HostSdlServices.getSdlServiceHostFileSystem(services.handle) != null,
					"Missing SDL filesystem capability.");
				checkPreferences(host, root);
			}
			for (_ in 0...3) require(host.pump(true), "The desktop host stopped pumping.");
			if (checkKeyboard) checkKeyPress(host);
			if (checkSystemExit)
			{
				System.exit(7);
				throw new haxe.Exception("System.exit returned to the application.");
			}
		}
		catch (error:haxe.Exception)
		{
			host.close();
			throw error;
		}
		host.close();
		host.close();
		require(FlightDesktopHost.current == null, "The released host is still registered.");
		require(!host.pump(false), "A closed host can still pump.");
	require(host.renderTarget == null && host.inputSource == null && host.services == null && host.preferences == null,
			"A closed host still lends capabilities.");
		Sys.println("OPENFL_FLIGHT_DESKTOP_HOST_OK");
	}

	static function checkPreferences(host:FlightDesktopHost, root:String):Void
	{
		require(host.preferences != null, "Missing SDL preferences capability.");

		// SDL stores Unix preferences as value-<hex key> files under preferences/<hex namespace>.
		final dir = Path.join([root, "preferences", Bytes.ofString(NAMESPACE).toHex()]);
		FileSystem.createDirectory(dir);
		final fixture = Path.join([dir, "value-" + Bytes.ofString("example").toHex()]);
		File.saveContent(fixture, "test value");

		// The desktop profile and Preferences bind the same host token under different Haxe carrier names.
		final result = flight.Preferences.clearStorage(cast host.preferences, null);
		require(result != null, "SDL preferences did not return a clear result.");
		flight.Preferences.freeStorageClearResult(result);
		require(!FileSystem.exists(fixture), "SDL preferences did not clear the seeded entry.");
		Sys.println("OPENFL_FLIGHT_SDL_PREFERENCES_OK");
	}

	static function checkKeyPress(host:FlightDesktopHost):Void
	{
		final manager = flight.Input.createInputManager();
		final state = flight.Input.createInputState();
		final source:flight.InputIngressSource = cast host.inputSource;
		var connection:flight.InputDisposer = null;
		var failure:haxe.Exception = null;
		var sawKey = false;
		try
		{
			require(manager != null && state != null, "Missing Flight input manager or state.");
			connection = flight.Input.connectInputStateToInputManager(state, manager);
			require(connection != null, "Flight could not connect the input state.");
			flight.Input.attachKeyboardInput(cast host.inputIngress, manager, source, null);
			Sys.println("Focus the probe window and press A within ten seconds.");
			final deadline = Sys.time() + 10;
			final keyA = 0x61; // Flight KEY_CODE_A
			while (Sys.time() < deadline && host.pump(true))
			{
				sawKey = flight.Input.wasInputKeyPressed(state, keyA);
				if (sawKey) break;
				Sys.sleep(0.005);
			}
		}
		catch (error:haxe.Exception)
		{
			failure = error;
		}
		if (connection != null)
		{
			flight.Input.detachKeyboardInput(manager, source);
			flight.Input.freeInputDisposer(connection);
		}
		if (manager != null) flight.Input.freeInputManagerRef(cast manager);
		if (state != null) flight.Input.freeInputStateRef(cast state);

		if (failure != null) throw failure;
		require(sawKey, "Flight's input state did not observe an OS key press.");
		Sys.println("OPENFL_FLIGHT_OS_KEY_OK");
	}

	static function require(condition:Bool, message:String):Void
	{
		if (!condition) throw new haxe.Exception(message);
	}
}
