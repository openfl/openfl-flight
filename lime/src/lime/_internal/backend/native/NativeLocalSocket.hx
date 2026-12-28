package lime._internal.backend.native;


import lime.net.LocalSocket;
import lime.net.LocalSocketError;
import lime.utils.Bytes;
#if (!macro && lime_cffi)
import lime._internal.backend.native.NativeApplication.LocalSocketEventInfo;
#end

#if !lime_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
@:access(lime._internal.backend.native.NativeApplication)
@:access(lime.app.Application)
@:access(lime.net.LocalSocket)
class NativeLocalSocket
{
	// native-ipc's default: two messages of the largest size, with their lengths
	private static inline var DEFAULT_MAX_QUEUED:Int = 2 * (LocalSocket.MAX_MESSAGE_SIZE + 4);

	private static var socketsByID = new Map<Int, NativeLocalSocket>();

	public var connected(default, null):Bool;
	public var handle:Dynamic;
	public var maxQueuedBytes(default, null):Int;

	private var id:Int;
	private var parent:LocalSocket;

	public function new(parent:LocalSocket)
	{
		this.parent = parent;
		connected = false;
		id = -1;
		maxQueuedBytes = DEFAULT_MAX_QUEUED;
	}

	public function close():Void
	{
		if (handle != null)
		{
			#if (!macro && lime_cffi)
			lime._internal.flight.LocalSockets.close(handle);
			#end

			socketsByID.remove(id);
			handle = null;
		}

		connected = false;
	}

	public function connect(name:String, timeout:Int):Void
	{
		close();

		#if (!macro && lime_cffi)
		setHandle(nullIfNone(lime._internal.flight.LocalSockets.connect(name, timeout > 0 ? timeout : 0)));
		#end

		// Where local sockets are not built in, as on mobile, or the connection cannot even be started
		if (handle == null)
		{
			parent.onError.dispatch(LocalSocketError.FAILED);
			parent.onClose.dispatch();
		}
	}

	public function getBytesPending():Int
	{
		#if (!macro && lime_cffi)
		if (handle != null) return lime._internal.flight.LocalSockets.bytesPending(handle);
		#end

		return 0;
	}

	public static function getSocket(id:Int):NativeLocalSocket
	{
		return socketsByID.get(id);
	}

	public function handleClose():Void
	{
		close();
		parent.onClose.dispatch();
	}

	public function handleConnect():Void
	{
		connected = true;
		parent.onConnect.dispatch();
	}

	public function handleData(length:Int):Void
	{
		var data = Bytes.alloc(length);

		#if (!macro && lime_cffi)
		if (length > 0) lime._internal.flight.LocalSockets.read(data);
		#end

		parent.onData.dispatch(data);
	}

	public function handleError(error:Int):Void
	{
		parent.onError.dispatch((error : LocalSocketError));
	}

	public static function isSupported():Bool
	{
		#if (!macro && lime_cffi)
		return lime._internal.flight.LocalSockets.isSupported();
		#else
		return false;
		#end
	}

	public function send(data:Bytes, offset:Int, length:Int):Bool
	{
		#if (!macro && lime_cffi)
		if (handle != null) return lime._internal.flight.LocalSockets.send(handle, data, offset, length);
		#end

		return false;
	}

	public function setMaxQueuedBytes(value:Int):Void
	{
		maxQueuedBytes = value;

		#if (!macro && lime_cffi)
		if (handle != null) lime._internal.flight.LocalSockets.setMaxQueued(handle, value);
		#end
	}

	// A connection a server took, already connected
	private function adopt(handle:Dynamic, name:String):Void
	{
		parent.name = name;
		connected = true;
		setHandle(handle);
	}

	private function setHandle(handle:Dynamic):Void
	{
		this.handle = handle;

		#if (!macro && lime_cffi)
		if (handle != null)
		{
			id = handle;
			socketsByID.set(id, this);
			listenForEvents();

			if (maxQueuedBytes != DEFAULT_MAX_QUEUED) lime._internal.flight.LocalSockets.setMaxQueued(handle, maxQueuedBytes);
		}
		#end
	}
	// lime-flight: Lime's native library dispatches each event it polls by calling the handler registered with
	// lime_local_socket_event_manager_register, with the event filled into the record registered with it. These do
	// the same over lime._internal.flight.LocalSockets. The application's handler is registered, and the desktop loop polls,
	// once there is a server or a connection, so an application without one registers and polls nothing
	#if (!macro && lime_cffi)
	private static var eventCallback:Void->Void;
	private static var eventInfo:LocalSocketEventInfo;
	private static var dispatching = false;

	@:allow(lime._internal.backend.native)
	private static function registerEvents(callback:Void->Void, info:LocalSocketEventInfo):Void
	{
		eventCallback = callback;
		eventInfo = info;
	}

	@:allow(lime._internal.backend.native)
	private static function listenForEvents():Void
	{
		NativeApplication.__updateLocalSockets = update;

		if (eventCallback == null)
		{
			final application = lime.app.Application.current;
			if (application != null) registerEvents(application.__backend.handleLocalSocketEvent, application.__backend.localSocketEventInfo);
		}
	}

	/** Dispatches what is waiting, as Lime's lime_local_socket_update does, through the handler registered **/
	@:allow(lime._internal.backend.native)
	private static function update():Void
	{
		// A handler that polls is not dispatched to again until it returns
		if (eventCallback == null || dispatching) return;
		dispatching = true;

		try
		{
			while (lime._internal.flight.LocalSockets.poll())
			{
				eventInfo.type = cast lime._internal.flight.LocalSockets.eventType();
				eventInfo.id = lime._internal.flight.LocalSockets.eventID();
				eventInfo.length = lime._internal.flight.LocalSockets.eventLength();
				eventInfo.error = lime._internal.flight.LocalSockets.eventError();
				eventCallback();
			}
		}
		catch (exception:Dynamic)
		{
			dispatching = false;
			throw exception;
		}

		dispatching = false;

		// Once every socket and server is closed and what they left has been dispatched, the loop stops polling for
		// them, so it can sleep again; the next socket or server opened asks again
		if (!socketsByID.iterator().hasNext() && !@:privateAccess NativeLocalServer.serversByID.iterator().hasNext()
			&& NativeApplication.__updateLocalSockets == update) NativeApplication.__updateLocalSockets = null;
	}

	private static inline function nullIfNone(id:Int):Dynamic
	{
		return id == 0 ? null : id;
	}
	#end
}

