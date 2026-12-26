#include "flighthost_local_socket.h"

#include <stdlib.h>
#include <string.h>

#if defined(_WIN32) || defined(__APPLE__) || defined(__linux__)
#define FLIGHTHOST_NATIVE_IPC 1
#include <native_ipc/Channel.h>
#include <native_ipc/Pipe.h>
#endif

/* As lime.net.LocalSocketError numbers them */
enum
{
	LOCAL_SOCKET_ERROR_NONE,
	LOCAL_SOCKET_ERROR_FAILED,
	LOCAL_SOCKET_ERROR_NOT_OWNED,
	LOCAL_SOCKET_ERROR_PROTOCOL_MISMATCH,
	LOCAL_SOCKET_ERROR_NAME_IN_USE,
	LOCAL_SOCKET_ERROR_TIMEOUT,
	LOCAL_SOCKET_ERROR_OVERFLOW,
	LOCAL_SOCKET_ERROR_INVALID_MESSAGE
};

/* As Lime's LocalSocketEventType numbers them */
enum
{
	LOCAL_SOCKET_ACCEPT,
	LOCAL_SOCKET_CLOSE,
	LOCAL_SOCKET_CONNECT,
	LOCAL_SOCKET_DATA,
	LOCAL_SOCKET_ERROR
};

static int lastError = LOCAL_SOCKET_ERROR_NONE;

#ifdef FLIGHTHOST_NATIVE_IPC

/* One for the process, made with the first server or connection */
static native_ipc_context *context = 0;

/* The event being dispatched, whose message and accepted connection are taken while it is */
static native_ipc_event current;

/* The open endpoints, by id */
typedef struct
{
	int id;
	native_ipc_endpoint *endpoint;
} Entry;

static Entry *entries = 0;
static int entryCount = 0;
static int entryCapacity = 0;

/*
	The main loop polls between short sleeps, so nothing needs waking: Lime's wake handler pushes an event to end
	SDL's wait, which lime-flight's loop does not make
*/
static void Wake(void *userData)
{
	(void)userData;
}

static native_ipc_context *GetContext(void)
{
	if (!context)
	{
		memset(&current, 0, sizeof(current));
		context = native_ipc_context_create(Wake, 0);
	}

	return context;
}

static int GetError(int error)
{
	switch (error)
	{
		case NATIVE_IPC_ERROR_NONE: return LOCAL_SOCKET_ERROR_NONE;
		case NATIVE_IPC_ERROR_NOT_OWNED: return LOCAL_SOCKET_ERROR_NOT_OWNED;
		case NATIVE_IPC_ERROR_PROTOCOL: return LOCAL_SOCKET_ERROR_PROTOCOL_MISMATCH;
		case NATIVE_IPC_ERROR_IN_USE: return LOCAL_SOCKET_ERROR_NAME_IN_USE;
		case NATIVE_IPC_ERROR_TIMEOUT: return LOCAL_SOCKET_ERROR_TIMEOUT;
		default: return LOCAL_SOCKET_ERROR_FAILED;
	}
}

static int Add(native_ipc_endpoint *endpoint)
{
	if (!endpoint) return 0;

	if (entryCount == entryCapacity)
	{
		int capacity = entryCapacity ? entryCapacity * 2 : 16;
		Entry *grown = (Entry *)realloc(entries, sizeof(Entry) * capacity);

		if (!grown)
		{
			native_ipc_endpoint_close(endpoint);
			return 0;
		}

		entries = grown;
		entryCapacity = capacity;
	}

	int id = (int)native_ipc_endpoint_id(endpoint);
	entries[entryCount].id = id;
	entries[entryCount].endpoint = endpoint;
	entryCount++;
	return id;
}

static native_ipc_endpoint *Find(int id)
{
	for (int i = 0; i < entryCount; i++)
	{
		if (entries[i].id == id) return entries[i].endpoint;
	}

	return 0;
}

#endif

int flighthost_local_socket_is_supported(void)
{
#ifdef FLIGHTHOST_NATIVE_IPC
	return 1;
#else
	return 0;
#endif
}

int flighthost_local_socket_connect(const unsigned char *name, int timeout)
{
#ifdef FLIGHTHOST_NATIVE_IPC
	return Add(native_ipc_client_open(GetContext(), name ? (const char *)name : "", timeout));
#else
	(void)name;
	(void)timeout;
	return 0;
#endif
}

int flighthost_local_socket_listen(const unsigned char *name)
{
#ifdef FLIGHTHOST_NATIVE_IPC
	int nativeError = NATIVE_IPC_ERROR_NONE;
	native_ipc_endpoint *endpoint = native_ipc_server_open(GetContext(), name ? (const char *)name : "", &nativeError);
	lastError = endpoint ? LOCAL_SOCKET_ERROR_NONE : GetError(nativeError == NATIVE_IPC_ERROR_NONE ? NATIVE_IPC_ERROR_FAILED : nativeError);
	return Add(endpoint);
#else
	(void)name;
	lastError = LOCAL_SOCKET_ERROR_FAILED;
	return 0;
#endif
}

int flighthost_local_socket_last_error(void)
{
	return lastError;
}

void flighthost_local_socket_close(int id)
{
#ifdef FLIGHTHOST_NATIVE_IPC
	for (int i = 0; i < entryCount; i++)
	{
		if (entries[i].id != id) continue;

		native_ipc_endpoint *endpoint = entries[i].endpoint;
		entries[i] = entries[entryCount - 1];
		entryCount--;

		/* A client this server took that is being dispatched, and not taken yet, goes with it, as those still queued do */
		if (current.accepted && current.endpoint == endpoint)
		{
			native_ipc_endpoint_close(current.accepted);
			current.accepted = 0;
		}

		native_ipc_endpoint_close(endpoint);
		return;
	}
#else
	(void)id;
#endif
}

int flighthost_local_socket_bytes_pending(int id)
{
#ifdef FLIGHTHOST_NATIVE_IPC
	native_ipc_endpoint *endpoint = Find(id);
	return endpoint ? native_ipc_endpoint_bytes_pending(endpoint) : 0;
#else
	(void)id;
	return 0;
#endif
}

int flighthost_local_socket_send(int id, const unsigned char *data, int length)
{
#ifdef FLIGHTHOST_NATIVE_IPC
	native_ipc_endpoint *endpoint = Find(id);
	return endpoint && native_ipc_endpoint_send(endpoint, length > 0 ? data : 0, length) ? 1 : 0;
#else
	(void)id;
	(void)data;
	(void)length;
	return 0;
#endif
}

void flighthost_local_socket_set_max_queued(int id, int bytes)
{
#ifdef FLIGHTHOST_NATIVE_IPC
	native_ipc_endpoint *endpoint = Find(id);
	if (endpoint) native_ipc_endpoint_set_max_queued(endpoint, bytes);
#else
	(void)id;
	(void)bytes;
#endif
}

int flighthost_local_socket_poll(unsigned char *event)
{
#ifdef FLIGHTHOST_NATIVE_IPC
	/* A client the last event's handler did not take is closed, so its peer learns it is gone */
	if (current.accepted)
	{
		native_ipc_endpoint_close(current.accepted);
		current.accepted = 0;
	}

	if (!context) return 0;

	while (native_ipc_context_poll(context, &current))
	{
		int type;
		int error = LOCAL_SOCKET_ERROR_NONE;

		switch (current.type)
		{
			case NATIVE_IPC_EVENT_ACCEPT: type = LOCAL_SOCKET_ACCEPT; break;
			case NATIVE_IPC_EVENT_CLOSE: type = LOCAL_SOCKET_CLOSE; break;
			case NATIVE_IPC_EVENT_CONNECT: type = LOCAL_SOCKET_CONNECT; break;
			case NATIVE_IPC_EVENT_DATA: type = LOCAL_SOCKET_DATA; break;

			case NATIVE_IPC_EVENT_ERROR:

				type = LOCAL_SOCKET_ERROR;

				switch (current.reason)
				{
					case NATIVE_IPC_REASON_OVERFLOW: error = LOCAL_SOCKET_ERROR_OVERFLOW; break;
					case NATIVE_IPC_REASON_INVALID_FRAME: error = LOCAL_SOCKET_ERROR_INVALID_MESSAGE; break;
					default: error = GetError(current.error); break;
				}

				break;

			default:
				if (current.accepted)
				{
					native_ipc_endpoint_close(current.accepted);
					current.accepted = 0;
				}
				continue;
		}

		int fields[4] = {type, (int)current.id, current.length, error};
		memcpy(event, fields, sizeof(fields));
		return 1;
	}

	memset(&current, 0, sizeof(current));
	return 0;
#else
	(void)event;
	return 0;
#endif
}

void flighthost_local_socket_read(unsigned char *buffer, int length)
{
#ifdef FLIGHTHOST_NATIVE_IPC
	if (buffer && current.data && current.length > 0)
	{
		memcpy(buffer, current.data, current.length < length ? current.length : length);
	}
#else
	(void)buffer;
	(void)length;
#endif
}

int flighthost_local_socket_take_accepted(void)
{
#ifdef FLIGHTHOST_NATIVE_IPC
	native_ipc_endpoint *accepted = current.accepted;
	current.accepted = 0;
	return Add(accepted);
#else
	return 0;
#endif
}

#ifdef OPENFL_HASHLINK
#define HL_NAME(name) flighthost_local_socket_##name
#include <hl.h>

HL_PRIM bool HL_NAME(is_supported_hl)(void)
{
	return flighthost_local_socket_is_supported() != 0;
}
DEFINE_PRIM_WITH_NAME(_BOOL, is_supported_hl, _NO_ARG, is_supported);
HL_PRIM int HL_NAME(connect_hl)(vbyte *name, int timeout)
{
	return flighthost_local_socket_connect(name, timeout);
}
DEFINE_PRIM_WITH_NAME(_I32, connect_hl, _BYTES _I32, connect);
HL_PRIM int HL_NAME(listen_hl)(vbyte *name)
{
	return flighthost_local_socket_listen(name);
}
DEFINE_PRIM_WITH_NAME(_I32, listen_hl, _BYTES, listen);
HL_PRIM int HL_NAME(last_error_hl)(void)
{
	return flighthost_local_socket_last_error();
}
DEFINE_PRIM_WITH_NAME(_I32, last_error_hl, _NO_ARG, last_error);
/* An endpoint's threads are let go, which takes a moment at most, during which the collector may run */
HL_PRIM void HL_NAME(close_hl)(int id)
{
	hl_blocking(true);
	flighthost_local_socket_close(id);
	hl_blocking(false);
}
DEFINE_PRIM_WITH_NAME(_VOID, close_hl, _I32, close);
HL_PRIM int HL_NAME(bytes_pending_hl)(int id)
{
	return flighthost_local_socket_bytes_pending(id);
}
DEFINE_PRIM_WITH_NAME(_I32, bytes_pending_hl, _I32, bytes_pending);
HL_PRIM bool HL_NAME(send_hl)(int id, vbyte *data, int length)
{
	return flighthost_local_socket_send(id, data, length) != 0;
}
DEFINE_PRIM_WITH_NAME(_BOOL, send_hl, _I32 _BYTES _I32, send);
HL_PRIM void HL_NAME(set_max_queued_hl)(int id, int bytes)
{
	flighthost_local_socket_set_max_queued(id, bytes);
}
DEFINE_PRIM_WITH_NAME(_VOID, set_max_queued_hl, _I32 _I32, set_max_queued);
HL_PRIM bool HL_NAME(poll_hl)(vbyte *event)
{
	return flighthost_local_socket_poll(event) != 0;
}
DEFINE_PRIM_WITH_NAME(_BOOL, poll_hl, _BYTES, poll);
HL_PRIM void HL_NAME(read_hl)(vbyte *buffer, int length)
{
	flighthost_local_socket_read(buffer, length);
}
DEFINE_PRIM_WITH_NAME(_VOID, read_hl, _BYTES _I32, read);
HL_PRIM int HL_NAME(take_accepted_hl)(void)
{
	return flighthost_local_socket_take_accepted();
}
DEFINE_PRIM_WITH_NAME(_I32, take_accepted_hl, _NO_ARG, take_accepted);
#endif
