/*
 * Values kept by key for lime.system.SecureStorage. Carried from Lime 8.4.0-rc.1 (MIT):
 * project/src/system/SecureStorage.cpp, its Linux store, written in C: items in the Secret Service, as GNOME
 * Keyring and KDE Wallet keep them, through libsecret, which is opened where it is installed rather than linked.
 * An item's attributes are the application's id and the key, under Lime's own schema, so values Lime kept are read
 * here and the other way round. Windows (DPAPI files) and macOS (the Keychain) are still to carry; there the
 * store is unsupported. Recorded in agents/flight-gaps.md.
 */
#ifndef _GNU_SOURCE
#define _GNU_SOURCE
#endif

#include "flighthost_secure_storage.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#if defined(__linux__) && !defined(__ANDROID__)
#include <dlfcn.h>
#include <pthread.h>

typedef struct
{
    unsigned int domain;
    int code;
    char *message;
} GError;

typedef struct
{
    const char *name;
    int type;
} SecretSchemaAttribute;

typedef struct
{
    const char *name;
    int flags;
    SecretSchemaAttribute attributes[32];
    int reserved;
    void *reserved1;
    void *reserved2;
    void *reserved3;
    void *reserved4;
    void *reserved5;
    void *reserved6;
    void *reserved7;
} SecretSchema;

typedef unsigned int (*GHashFunc)(const void *);
typedef int (*GEqualFunc)(const void *, const void *);

static struct
{
    void *(*g_hash_table_new)(GHashFunc, GEqualFunc);
    int (*g_hash_table_insert)(void *, void *, void *);
    void (*g_hash_table_unref)(void *);
    GHashFunc g_str_hash;
    GEqualFunc g_str_equal;
    void (*g_error_free)(GError *);
    void *(*secret_value_new)(const char *, long, const char *);
    const char *(*secret_value_get)(void *, unsigned long *);
    void (*secret_value_unref)(void *);
    int (*secret_service_store_sync)(void *, const SecretSchema *, void *, const char *, const char *, void *, void *, GError **);
    void *(*secret_service_lookup_sync)(void *, const SecretSchema *, void *, void *, GError **);
    int (*secret_service_clear_sync)(void *, const SecretSchema *, void *, void *, GError **);
} library;

static int library_loaded = 0;
static int supported = 0;
static pthread_once_t once = PTHREAD_ONCE_INIT;

/* SECRET_SCHEMA_ATTRIBUTE_STRING is 0 */
static const SecretSchema schema = {
    "org.openfl.lime.SecureStorage", 0, { { "application", 0 }, { "key", 0 }, { NULL, 0 } }, 0, NULL, NULL, NULL, NULL, NULL, NULL, NULL
};

static void *create_attributes(const char *id, const char *key)
{
    void *attributes = library.g_hash_table_new(library.g_str_hash, library.g_str_equal);
    library.g_hash_table_insert(attributes, (void *)"application", (void *)id);
    if (key) library.g_hash_table_insert(attributes, (void *)"key", (void *)key);
    return attributes;
}

/* Whether the call failed, rather than finding nothing */
static int failed(GError *error)
{
    if (!error) return 0;
    library.g_error_free(error);
    return 1;
}

static void open_library(void)
{
    void *handle = dlopen("libsecret-1.so.0", RTLD_NOW | RTLD_LOCAL);
    if (!handle) return;

    int found = 1;
    /* GLib's functions are found through libsecret, which needs it */
#define FLIGHTHOST_SECRET_SYMBOL(name) found = found && (*(void **)(&library.name) = dlsym(handle, #name)) != NULL
    FLIGHTHOST_SECRET_SYMBOL(g_hash_table_new);
    FLIGHTHOST_SECRET_SYMBOL(g_hash_table_insert);
    FLIGHTHOST_SECRET_SYMBOL(g_hash_table_unref);
    FLIGHTHOST_SECRET_SYMBOL(g_str_hash);
    FLIGHTHOST_SECRET_SYMBOL(g_str_equal);
    FLIGHTHOST_SECRET_SYMBOL(g_error_free);
    FLIGHTHOST_SECRET_SYMBOL(secret_value_new);
    FLIGHTHOST_SECRET_SYMBOL(secret_value_get);
    FLIGHTHOST_SECRET_SYMBOL(secret_value_unref);
    FLIGHTHOST_SECRET_SYMBOL(secret_service_store_sync);
    FLIGHTHOST_SECRET_SYMBOL(secret_service_lookup_sync);
    FLIGHTHOST_SECRET_SYMBOL(secret_service_clear_sync);
#undef FLIGHTHOST_SECRET_SYMBOL

    if (!found)
    {
        dlclose(handle);
        return;
    }
    library_loaded = 1;

    /* A search for what was never kept needs no keyring unlocked, and fails where no Secret Service answers on
       the session bus */
    void *attributes = create_attributes("", "");
    GError *error = NULL;
    void *value = library.secret_service_lookup_sync(NULL, &schema, attributes, NULL, &error);
    library.g_hash_table_unref(attributes);
    if (value) library.secret_value_unref(value);
    supported = !failed(error);
}

static int ready(void)
{
    pthread_once(&once, open_library);
    return library_loaded;
}

static int clear_items(const char *id, const char *key)
{
    if (!ready() || !id) return 0;
    void *attributes = create_attributes(id, key);
    GError *error = NULL;
    library.secret_service_clear_sync(NULL, &schema, attributes, NULL, &error);
    library.g_hash_table_unref(attributes);
    /* False without an error is no item to delete */
    return !failed(error);
}

int flighthost_secure_storage_is_supported(void)
{
    pthread_once(&once, open_library);
    return supported;
}

int flighthost_secure_storage_clear(const unsigned char *id)
{
    return clear_items((const char *)id, NULL);
}

int flighthost_secure_storage_get(const unsigned char *id, const unsigned char *key, unsigned char *buffer, int capacity)
{
    if (!ready() || !id || !key) return -1;

    void *attributes = create_attributes((const char *)id, (const char *)key);
    GError *error = NULL;
    void *secret = library.secret_service_lookup_sync(NULL, &schema, attributes, NULL, &error);
    library.g_hash_table_unref(attributes);

    if (failed(error) || !secret)
    {
        if (secret) library.secret_value_unref(secret);
        return -1;
    }

    unsigned long length = 0;
    const char *data = library.secret_value_get(secret, &length);
    if (!data) length = 0;
    if (length > 0 && buffer && capacity > 0) memcpy(buffer, data, length < (unsigned long)capacity ? length : (unsigned long)capacity);
    library.secret_value_unref(secret);
    return (int)length;
}

int flighthost_secure_storage_remove(const unsigned char *id, const unsigned char *key)
{
    return key && clear_items((const char *)id, (const char *)key);
}

int flighthost_secure_storage_set(const unsigned char *id, const unsigned char *key, const unsigned char *data, int length)
{
    if (!ready() || !id || !key || length < 0 || (length > 0 && !data)) return 0;

    /* libsecret copies the value into memory that isn't swapped out */
    void *secret = library.secret_value_new(length > 0 ? (const char *)data : "", length, "application/octet-stream");
    if (!secret) return 0;

    size_t label_size = strlen((const char *)id) + strlen((const char *)key) + 3;
    char *label = malloc(label_size);
    if (!label)
    {
        library.secret_value_unref(secret);
        return 0;
    }
    snprintf(label, label_size, "%s: %s", (const char *)id, (const char *)key);

    void *attributes = create_attributes((const char *)id, (const char *)key);
    GError *error = NULL;
    /* An item with the same attributes is replaced, in the default collection */
    int stored = library.secret_service_store_sync(NULL, &schema, attributes, NULL, label, secret, NULL, &error);

    library.g_hash_table_unref(attributes);
    library.secret_value_unref(secret);
    free(label);
    return !failed(error) && stored;
}

#else

/* No store */
int flighthost_secure_storage_is_supported(void) { return 0; }
int flighthost_secure_storage_clear(const unsigned char *id) { (void)id; return 0; }
int flighthost_secure_storage_get(const unsigned char *id, const unsigned char *key, unsigned char *buffer, int capacity)
{
    (void)id; (void)key; (void)buffer; (void)capacity;
    return -1;
}
int flighthost_secure_storage_remove(const unsigned char *id, const unsigned char *key) { (void)id; (void)key; return 0; }
int flighthost_secure_storage_set(const unsigned char *id, const unsigned char *key, const unsigned char *data, int length)
{
    (void)id; (void)key; (void)data; (void)length;
    return 0;
}

#endif

#ifdef OPENFL_HASHLINK
#define HL_NAME(name) flighthost_secure_storage_##name
#include <hl.h>

/* Each waits for the system's store, which may prompt the user, during which the collector may run */
HL_PRIM bool HL_NAME(is_supported_hl)(void)
{
    hl_blocking(true);
    int result = flighthost_secure_storage_is_supported();
    hl_blocking(false);
    return result != 0;
}
DEFINE_PRIM_WITH_NAME(_BOOL, is_supported_hl, _NO_ARG, is_supported);
HL_PRIM bool HL_NAME(clear_hl)(vbyte *id)
{
    hl_blocking(true);
    int result = flighthost_secure_storage_clear(id);
    hl_blocking(false);
    return result != 0;
}
DEFINE_PRIM_WITH_NAME(_BOOL, clear_hl, _BYTES, clear);
HL_PRIM int HL_NAME(get_hl)(vbyte *id, vbyte *key, vbyte *buffer, int capacity)
{
    hl_blocking(true);
    int result = flighthost_secure_storage_get(id, key, buffer, capacity);
    hl_blocking(false);
    return result;
}
DEFINE_PRIM_WITH_NAME(_I32, get_hl, _BYTES _BYTES _BYTES _I32, get);
HL_PRIM bool HL_NAME(remove_hl)(vbyte *id, vbyte *key)
{
    hl_blocking(true);
    int result = flighthost_secure_storage_remove(id, key);
    hl_blocking(false);
    return result != 0;
}
DEFINE_PRIM_WITH_NAME(_BOOL, remove_hl, _BYTES _BYTES, remove);
HL_PRIM bool HL_NAME(set_hl)(vbyte *id, vbyte *key, vbyte *data, int length)
{
    hl_blocking(true);
    int result = flighthost_secure_storage_set(id, key, data, length);
    hl_blocking(false);
    return result != 0;
}
DEFINE_PRIM_WITH_NAME(_BOOL, set_hl, _BYTES _BYTES _BYTES _I32, set);
#endif
