#ifndef FLIGHTHOST_LOCAL_CONNECTION_H
#define FLIGHTHOST_LOCAL_CONNECTION_H

#include <stdbool.h>

#ifdef __cplusplus
extern "C" {
#endif

typedef struct LocalEndpoint LocalEndpoint;

LocalEndpoint *flighthost_local_connection_open(const unsigned char *name, bool own_name);
int flighthost_local_connection_read(LocalEndpoint *endpoint, unsigned char *bytes, int capacity);
bool flighthost_local_connection_send(const unsigned char *name, const unsigned char *bytes, int length);
void flighthost_local_connection_close(LocalEndpoint *endpoint);

#ifdef __cplusplus
}
#endif

#endif
