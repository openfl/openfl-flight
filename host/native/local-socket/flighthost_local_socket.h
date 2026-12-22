#ifndef FLIGHTHOST_LOCAL_SOCKET_H
#define FLIGHTHOST_LOCAL_SOCKET_H

#ifdef __cplusplus
extern "C" {
#endif

/*
	Lime 8.4's local sockets, carried from Lime 8.4.0-rc.1's LocalSocket.cpp (MIT) over native-ipc's Channel layer
	(native/thirdparty/native-ipc, Apache-2.0). A server or connection is named by its endpoint id, which its events
	carry; 0 names none. Every call is made from the main thread.
*/

/* Whether local sockets are built in: Windows, macOS and Linux */
int flighthost_local_socket_is_supported(void);
/* A connection to the server on name (UTF-8), made in the background, or 0 */
int flighthost_local_socket_connect(const unsigned char *name, int timeout);
/* A server on name (UTF-8), listening, or 0, with flighthost_local_socket_last_error saying why */
int flighthost_local_socket_listen(const unsigned char *name);
/* Why the last listen failed, as lime.net.LocalSocketError numbers it */
int flighthost_local_socket_last_error(void);
/* Closes a server or connection; it has no events after this */
void flighthost_local_socket_close(int id);
int flighthost_local_socket_bytes_pending(int id);
int flighthost_local_socket_send(int id, const unsigned char *data, int length);
void flighthost_local_socket_set_max_queued(int id, int bytes);

/*
	The next event into event (type, id, length, error, as Lime's LocalSocketEvent has them), or 0 when none is
	waiting. The message of a data event and the connection of an accept event are taken until the next poll; an
	accepted connection not taken by then is closed, so its peer learns it is gone.
*/
int flighthost_local_socket_poll(unsigned char *event);
/* The message of the event polled, into buffer */
void flighthost_local_socket_read(unsigned char *buffer, int length);
/* The connection of the accept event polled, or 0 */
int flighthost_local_socket_take_accepted(void);

#ifdef __cplusplus
}
#endif

#endif
