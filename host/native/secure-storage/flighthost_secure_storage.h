#ifndef FLIGHTHOST_SECURE_STORAGE_H
#define FLIGHTHOST_SECURE_STORAGE_H

#ifdef __cplusplus
extern "C" {
#endif

/* Strings are UTF-8 and end in a zero. Each call waits for the system's store, which may prompt the user. */
int flighthost_secure_storage_is_supported(void);
int flighthost_secure_storage_clear(const unsigned char *id);
/* The value's length, copying as much as fits into buffer, or -1 where key has none or it can't be read */
int flighthost_secure_storage_get(const unsigned char *id, const unsigned char *key, unsigned char *buffer, int capacity);
int flighthost_secure_storage_remove(const unsigned char *id, const unsigned char *key);
int flighthost_secure_storage_set(const unsigned char *id, const unsigned char *key, const unsigned char *data, int length);

#ifdef __cplusplus
}
#endif

#endif
