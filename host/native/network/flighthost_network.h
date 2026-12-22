#ifndef FLIGHTHOST_NETWORK_H
#define FLIGHTHOST_NETWORK_H

#ifdef __cplusplus
extern "C" {
#endif

/* Whether this platform can list its network interfaces */
int flighthost_network_interfaces_supported(void);
/* The network interfaces as Lime's records, into buffer; the length they need, or -1 where they cannot be listed */
int flighthost_network_interfaces(unsigned char *buffer, int capacity);

#ifdef __cplusplus
}
#endif

#endif
