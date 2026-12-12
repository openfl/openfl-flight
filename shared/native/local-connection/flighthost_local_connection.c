#include "flighthost_local_connection.h"

#include <errno.h>
#include <fcntl.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/file.h>
#include <sys/socket.h>
#include <sys/stat.h>
#include <sys/un.h>
#include <unistd.h>

#ifdef OPENFL_HASHLINK
#define HL_NAME(name) flighthost_local_connection_##name
#include <hl.h>
#endif

struct LocalEndpoint {
    int socket;
    int lock;
    struct sockaddr_un address;
};

static bool address_for(const unsigned char *name, struct sockaddr_un *out)
{
    if (!name) return false;
    for (int n = 0; n < 64; n++) {
        unsigned char c = name[n];
        if (!((c >= '0' && c <= '9') || (c >= 'a' && c <= 'f'))) return false;
    }

    uid_t owner = geteuid();
    char directory[40];
    int length = snprintf(directory, sizeof(directory), "/tmp/openfl-lc-v1-%lu", (unsigned long)owner);
    if (length < 0 || (size_t)length >= sizeof(directory)) return false;
    if (mkdir(directory, 0700) != 0 && errno != EEXIST) return false;
    struct stat info;
    if (lstat(directory, &info) != 0 || !S_ISDIR(info.st_mode) || info.st_uid != owner || (info.st_mode & 077) != 0)
        return false;

    memset(out, 0, sizeof(*out));
    out->sun_family = AF_UNIX;
    length = snprintf(out->sun_path, sizeof(out->sun_path), "%s/%.64s", directory, (const char *)name);
    return length > 0 && (size_t)length < sizeof(out->sun_path);
}

LocalEndpoint *flighthost_local_connection_open(const unsigned char *name, bool own_name)
{
    struct sockaddr_un address;
    if (!address_for(name, &address)) return NULL;

    int lock = -1;
    if (own_name) {
        char owner_path[sizeof(address.sun_path) + sizeof(".owner")];
        snprintf(owner_path, sizeof(owner_path), "%s.owner", address.sun_path);
        lock = open(owner_path, O_WRONLY | O_CREAT | O_CLOEXEC | O_NOFOLLOW, 0600);
        if (lock == -1) return NULL;
        if (flock(lock, LOCK_EX | LOCK_NB) != 0) {
            close(lock);
            return NULL;
        }
        // The lock is released on process exit even if the old socket pathname survives.
        unlink(address.sun_path);
    }

    int socket_id = socket(AF_UNIX, SOCK_DGRAM | SOCK_CLOEXEC | SOCK_NONBLOCK, 0);
    if (socket_id == -1 || bind(socket_id, (const struct sockaddr *)&address, sizeof(address)) != 0) {
        if (socket_id != -1) close(socket_id);
        if (lock != -1) close(lock);
        return NULL;
    }

    LocalEndpoint *endpoint = malloc(sizeof(*endpoint));
    if (!endpoint) {
        unlink(address.sun_path);
        close(socket_id);
        if (lock != -1) close(lock);
        return NULL;
    }
    *endpoint = (LocalEndpoint){socket_id, lock, address};
    return endpoint;
}

int flighthost_local_connection_read(LocalEndpoint *endpoint, unsigned char *bytes, int capacity)
{
    if (!endpoint || !bytes || capacity <= 0) return 0;
    ssize_t length = recv(endpoint->socket, bytes, (size_t)capacity, MSG_TRUNC);
    return length > 0 && length <= capacity ? (int)length : 0;
}

bool flighthost_local_connection_send(const unsigned char *name, const unsigned char *bytes, int length)
{
    struct sockaddr_un address;
    if (!bytes || length <= 0 || !address_for(name, &address)) return false;
    int socket_id = socket(AF_UNIX, SOCK_DGRAM | SOCK_CLOEXEC | SOCK_NONBLOCK, 0);
    if (socket_id == -1) return false;
    ssize_t written = sendto(socket_id, bytes, (size_t)length, 0, (const struct sockaddr *)&address, sizeof(address));
    close(socket_id);
    return written == length;
}

void flighthost_local_connection_close(LocalEndpoint *endpoint)
{
    if (!endpoint) return;
    unlink(endpoint->address.sun_path);
    close(endpoint->socket);
    if (endpoint->lock != -1) close(endpoint->lock);
    free(endpoint);
}

#ifdef OPENFL_HASHLINK
DEFINE_PRIM(_BYTES, open, _BYTES _BOOL);
DEFINE_PRIM(_I32, read, _BYTES _BYTES _I32);
DEFINE_PRIM(_BOOL, send, _BYTES _BYTES _I32);
DEFINE_PRIM(_VOID, close, _BYTES);
#endif
