#ifndef FLIGHTHOST_SYSTEM_H
#define FLIGHTHOST_SYSTEM_H

#ifdef __cplusplus
extern "C" {
#endif

/* Paths are UTF-8 and end with a zero byte */
double flighthost_system_free_space(const unsigned char *path);
int flighthost_system_is_hidden(const unsigned char *path);
int flighthost_system_is_symbolic_link(const unsigned char *path);
int flighthost_system_move_to_trash(const unsigned char *path);
double flighthost_system_private_memory(void);
double flighthost_system_x11_idle_time(void);
/* The mounted volumes as Lime's records, into buffer; the length they need, or -1 where they cannot be listed */
int flighthost_system_storage_volumes(unsigned char *buffer, int capacity);
/* length bytes from the platform's cryptographically secure source, as Lime 8.4 takes them; whether all came */
int flighthost_system_secure_random(unsigned char *data, int length);

#ifdef __cplusplus
}
#endif

#endif
