#include "flighthost_curl.h"

#include <limits.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

#ifdef OPENFL_HASHLINK
#define HL_NAME(name) flighthost_curl_##name
#include <hl.h>
#endif


/* The handful of libcurl ABI records used by the Lime API. libcurl is the vendored one (native/thirdparty, at
   the commit Lime 8.4 pins), linked statically; its own header is not included, so that these names stay local. */
typedef struct CurlList {
    char *data;
    struct CurlList *next;
} CurlList;

typedef struct {
    const char *name;
    int id;
    int type;
    unsigned int flags;
} CurlOption;

typedef struct {
    int message;
    void *easy;
    union { void *data; int result; } detail;
} CurlMessage;

/* The leading fields of curl_version_info_data, which every age has. */
typedef struct {
    int age;
    const char *version;
    unsigned int version_num;
    const char *host;
    int features;
} CurlVersionInfo;

#define CURL_SYMBOLS(X) \
    X(void *, easy_init, (void)) \
    X(void *, easy_duphandle, (void *)) \
    X(void, easy_cleanup, (void *)) \
    X(void, easy_reset, (void *)) \
    X(int, easy_perform, (void *)) \
    X(int, easy_pause, (void *, int)) \
    X(int, easy_setopt, (void *, int, ...)) \
    X(int, easy_getinfo, (void *, int, ...)) \
    X(const CurlOption *, easy_option_by_id, (int)) \
    X(char *, easy_escape, (void *, const char *, int)) \
    X(char *, easy_unescape, (void *, const char *, int, int *)) \
    X(const char *, easy_strerror, (int)) \
    X(CurlList *, slist_append, (CurlList *, const char *)) \
    X(void, slist_free_all, (CurlList *)) \
    X(time_t, getdate, (const char *, const time_t *)) \
    X(int, global_init, (long)) \
    X(void, global_cleanup, (void)) \
    X(const char *, version, (void)) \
    X(CurlVersionInfo *, version_info, (int)) \
    X(void, free, (void *)) \
    X(void *, multi_init, (void)) \
    X(int, multi_cleanup, (void *)) \
    X(int, multi_add_handle, (void *, void *)) \
    X(int, multi_remove_handle, (void *, void *)) \
    X(int, multi_perform, (void *, int *)) \
    X(int, multi_wait, (void *, void *, unsigned int, int, int *)) \
    X(int, multi_poll, (void *, void *, unsigned int, int, int *)) \
    X(int, multi_wakeup, (void *)) \
    X(int, multi_setopt, (void *, int, ...)) \
    X(CurlMessage *, multi_info_read, (void *, int *))

#define CURL_DECLARE(result, name, args) extern result curl_##name args;
CURL_SYMBOLS(CURL_DECLARE)
#undef CURL_DECLARE

#define CURL_FIELD(result, name, args) result (*name) args;
static const struct { CURL_SYMBOLS(CURL_FIELD) } curl_api = {
#undef CURL_FIELD
#define CURL_ENTRY(result, name, args) curl_##name,
    CURL_SYMBOLS(CURL_ENTRY)
#undef CURL_ENTRY
};

/* Lime's certificate handling (native/thirdparty/lime/net/curl): every easy handle trusts the platform's roots
   and Lime's bundled ones, until the application names its own. */
extern void lime_curl_set_certificates(void *curl);
extern void lime_curl_use_own_certificates(void *curl, int option);
extern int lime_curl_copy_certificates(unsigned char *result, int capacity);

static int has_curl(void)
{
    return 1;
}

enum {
    CURL_OK = 0, CURL_FAILED_INIT = 2, CURL_OUT_OF_MEMORY = 27,
    CURL_BAD_ARGUMENT = 43, CURL_UNKNOWN_OPTION = 48,
    CURL_MULTI_BAD_HANDLE = 1, CURL_MULTI_BAD_EASY_HANDLE = 2,
    CURL_MULTI_ADDED_ALREADY = 7, CURL_MESSAGE_DONE = 1,
    OPTION_LONG = 0, OPTION_VALUES = 1, OPTION_OFFSET = 2, OPTION_STRING = 4, OPTION_LIST = 5,
    OPT_NO_PROGRESS = 43, OPT_POST_SIZE = 60, OPT_SEEK_DATA = 10168,
    OPT_WRITE_DATA = 10001, OPT_READ_DATA = 10009, OPT_POST_FIELDS = 10015,
    OPT_PROGRESS_DATA = 10057, OPT_HEADER_DATA = 10029, OPT_ENCODING = 10102,
    OPT_COPY_POST = 10165, OPT_WRITE = 20011, OPT_READ = 20012,
    OPT_PROGRESS = 20056, OPT_HEADER = 20079, OPT_SEEK = 20167, OPT_TRANSFER = 20219,
    OPT_POST_SIZE_LARGE = 30120, OPT_ERROR_BUFFER = 10010, CURL_ERROR_SIZE = 256, OPT_CA_INFO = 10065, OPT_CA_PATH = 10097,
    OPT_PROXY_CA_INFO = 10246, OPT_PROXY_CA_PATH = 10247, INFO_COOKIES = 0x40001C,
    CALLBACK_BODY = 1, CALLBACK_HEADER = 2, CALLBACK_PROGRESS = 4, CALLBACK_TRANSFER = 8
};

typedef struct {
    unsigned char *bytes;
    size_t length;
    size_t capacity;
} CurlBuffer;

typedef struct OwnedList {
    CurlList *value;
    int option;
    struct OwnedList *next;
} OwnedList;

struct FlighthostCurl {
#ifdef OPENFL_HASHLINK
    void (*finalize)(struct FlighthostCurl *);
#endif
    void *easy;
    CurlBuffer body;
    CurlBuffer headers;
    unsigned char *upload;
    size_t upload_length;
    size_t upload_offset;
    int upload_enabled;
    int posted_length;
    unsigned int callbacks;
    double progress[4];
    double transfer[4];
    OwnedList *lists;
    /* libcurl's error buffer (CURLOPT_ERRORBUFFER), CURL_ERROR_SIZE bytes, while it is on */
    char *error_buffer;
    FlighthostCurlMulti *owner;
    struct FlighthostCurl *next;
};

struct FlighthostCurlMulti {
#ifdef OPENFL_HASHLINK
    void (*finalize)(struct FlighthostCurlMulti *);
#endif
    void *multi;
    int running;
    FlighthostCurl *members;
};

static size_t append_bytes(CurlBuffer *buffer, const char *source, size_t size, size_t count)
{
    if (count == 0 || size == 0) return 0;
    if (size > (size_t)INT_MAX / count) return 0;
    size_t length = size * count;
    if (length > (size_t)INT_MAX - buffer->length) return 0;
    size_t needed = length + buffer->length;
    if (needed > buffer->capacity) {
        size_t capacity = buffer->capacity ? buffer->capacity : 256;
        while (capacity < needed && capacity <= (size_t)INT_MAX / 2)
            capacity *= 2;
        if (capacity < needed) capacity = needed;
        unsigned char *bytes = (unsigned char *)realloc(buffer->bytes, capacity);
        if (!bytes) return 0;
        buffer->bytes = bytes;
        buffer->capacity = capacity;
    }
    memcpy(buffer->bytes + buffer->length, source, length);
    buffer->length = needed;
    return length;
}

static size_t on_body(char *source, size_t size, size_t count, void *context)
{
    /* The Lime callbacks run after libcurl returns, outside the native call. */
    return append_bytes(&((FlighthostCurl *)context)->body, source, size, count);
}

static size_t on_header(char *source, size_t size, size_t count, void *context)
{
    return append_bytes(&((FlighthostCurl *)context)->headers, source, size, count);
}

static size_t on_read(char *target, size_t size, size_t count, void *context)
{
    FlighthostCurl *curl = (FlighthostCurl *)context;
    if (size == 0 || count == 0 || size > SIZE_MAX / count) return 0;
    size_t available = curl->upload_length - curl->upload_offset;
    size_t length = size * count < available ? size * count : available;
    if (length == 0) return 0;
    memcpy(target, curl->upload + curl->upload_offset, length);
    curl->upload_offset += length;
    return length;
}

static int on_seek(void *context, int64_t offset, int origin)
{
    FlighthostCurl *curl = (FlighthostCurl *)context;
    int64_t base = origin == SEEK_SET ? 0 : origin == SEEK_CUR ? (int64_t)curl->upload_offset
        : origin == SEEK_END ? (int64_t)curl->upload_length : -1;
    if (base < 0 || offset < -base || offset > (int64_t)curl->upload_length - base)
        return 2; /* CURL_SEEKFUNC_CANTSEEK */
    curl->upload_offset = (size_t)(base + offset);
    return 0;
}

static int on_progress(void *context, double total, double received, double send_total, double sent)
{
    FlighthostCurl *curl = (FlighthostCurl *)context;
    curl->progress[0] = total;
    curl->progress[1] = received;
    curl->progress[2] = send_total;
    curl->progress[3] = sent;
    return 0;
}

static int on_transfer(void *context, int64_t total, int64_t received, int64_t send_total, int64_t sent)
{
    FlighthostCurl *curl = (FlighthostCurl *)context;
    curl->transfer[0] = (double)total;
    curl->transfer[1] = (double)received;
    curl->transfer[2] = (double)send_total;
    curl->transfer[3] = (double)sent;
    return 0;
}

static void clear_options(FlighthostCurl *curl)
{
    while (curl->lists) {
        OwnedList *next = curl->lists->next;
        curl_api.slist_free_all(curl->lists->value);
        free(curl->lists);
        curl->lists = next;
    }
    free(curl->upload);
    curl->upload = NULL;
    free(curl->error_buffer);
    curl->error_buffer = NULL;
    curl->upload_length = 0;
    curl->upload_offset = 0;
    curl->upload_enabled = 0;
    curl->posted_length = -1;
    curl->callbacks = 0;
    curl->body.length = 0;
    curl->headers.length = 0;
    memset(curl->progress, 0, sizeof(curl->progress));
    memset(curl->transfer, 0, sizeof(curl->transfer));
}

static FlighthostCurl *wrap_easy(void *easy)
{
    if (!easy) return NULL;
#ifdef OPENFL_HASHLINK
    FlighthostCurl *curl = (FlighthostCurl *)hl_gc_alloc_finalizer(sizeof(FlighthostCurl));
    if (curl) {
        memset(curl, 0, sizeof(*curl));
        curl->finalize = flighthost_curl_close;
    }
#else
    FlighthostCurl *curl = (FlighthostCurl *)calloc(1, sizeof(FlighthostCurl));
#endif
    if (!curl) {
        curl_api.easy_cleanup(easy);
        return NULL;
    }
    curl->easy = easy;
    curl->posted_length = -1;
    return curl;
}

FlighthostCurl *flighthost_curl_create(void)
{
    if (!has_curl()) return NULL;
    FlighthostCurl *curl = wrap_easy(curl_api.easy_init());
    if (curl) {
        lime_curl_set_certificates(curl->easy);
        curl_api.easy_setopt(curl->easy, OPT_ENCODING, "");
    }
    return curl;
}

void flighthost_curl_close(FlighthostCurl *curl)
{
    if (!curl || !curl->easy) return;
    if (curl->owner) flighthost_curl_multi_remove(curl->owner, curl);
    curl_api.easy_cleanup(curl->easy);
    curl->easy = NULL;
    clear_options(curl);
    free(curl->body.bytes);
    free(curl->headers.bytes);
#ifndef OPENFL_HASHLINK
    free(curl);
#endif
}

void flighthost_curl_reset(FlighthostCurl *curl)
{
    if (!curl || !curl->easy) return;
    curl_api.easy_reset(curl->easy);
    lime_curl_set_certificates(curl->easy);
    clear_options(curl);
}

int flighthost_curl_perform(FlighthostCurl *curl)
{
    if (!curl || !curl->easy || curl->owner) return CURL_FAILED_INIT;
    curl->upload_offset = 0;
    return curl_api.easy_perform(curl->easy);
}

int flighthost_curl_pause(FlighthostCurl *curl, int mask)
{
    return curl && curl->easy ? curl_api.easy_pause(curl->easy, mask) : CURL_FAILED_INIT;
}

int flighthost_curl_global_init(int flags)
{
    return has_curl() ? curl_api.global_init((long)flags) : CURL_FAILED_INIT;
}

void flighthost_curl_global_cleanup(void)
{
    if (has_curl()) curl_api.global_cleanup();
}

double flighthost_curl_get_date(const unsigned char *text, int now)
{
    time_t current = (time_t)now;
    return has_curl() && text ? (double)curl_api.getdate((const char *)text, &current) : -1.0;
}

int flighthost_curl_option_kind(int option)
{
    if (!has_curl()) return -1;
    if (curl_api.easy_option_by_id) {
        const CurlOption *metadata = curl_api.easy_option_by_id(option);
        return metadata ? metadata->type : -1;
    }
    if (option >= 0 && option < 10000) return OPTION_LONG;
    if (option >= 30000 && option < 40000) return OPTION_OFFSET;
    switch (option) {
        case 10002: case 10004: case 10005: case 10006: case 10007: case 10016: case 10017:
        case 10018: case 10022: case 10025: case 10026: case 10031: case 10036: case 10062:
        case 10063: case 10065: case 10076: case 10077: case 10082: case 10083: case 10086:
        case 10087: case 10088: case 10089: case 10097: case 10102: case 10118: case 10134:
        case 10135: case 10147: case 10152: case 10153: case 10162: case 10169: case 10170:
        case 10173: case 10174: case 10175: case 10176: case 10177: case 10179: case 10183:
        case 10186: case 10190: case 10191: case 10192: case 10204: case 10205: case 10217:
        case 10220: case 10221: case 10222: case 10223: case 10224: case 10230: case 10231:
        case 10235: case 10236: case 10238: case 10246: case 10247: case 10251: case 10252:
        case 10253: case 10254: case 10255: case 10256: case 10257: case 10258: case 10259:
        case 10260: case 10262: case 10263: case 10264: case 10266: return OPTION_STRING;
        case 10023: case 10028: case 10039: case 10093: case 10187: case 10228: return OPTION_LIST;
        default: return -1;
    }
}

int flighthost_curl_set_number(FlighthostCurl *curl, int option, double value)
{
    if (!curl || !curl->easy) return CURL_FAILED_INIT;
    if ((option == OPT_POST_SIZE || option == OPT_POST_SIZE_LARGE) && curl->posted_length >= 0
        && (value < 0 || value > curl->posted_length)) return CURL_BAD_ARGUMENT;
    switch (flighthost_curl_option_kind(option)) {
        case OPTION_LONG: case OPTION_VALUES:
            if (!(value >= LONG_MIN && value < -(double)LONG_MIN)) return CURL_BAD_ARGUMENT;
            return curl_api.easy_setopt(curl->easy, option, (long)value);
        case OPTION_OFFSET:
            if (!(value >= INT64_MIN && value < -(double)INT64_MIN)) return CURL_BAD_ARGUMENT;
            return curl_api.easy_setopt(curl->easy, option, (int64_t)value);
        default: return CURL_UNKNOWN_OPTION;
    }
}

int flighthost_curl_set_string(FlighthostCurl *curl, int option, const unsigned char *value)
{
    if (!curl || !curl->easy) return CURL_FAILED_INIT;
    if (flighthost_curl_option_kind(option) != OPTION_STRING) return CURL_UNKNOWN_OPTION;
    if (option == OPT_CA_INFO || option == OPT_CA_PATH || option == OPT_PROXY_CA_INFO || option == OPT_PROXY_CA_PATH)
        lime_curl_use_own_certificates(curl->easy, option);
    return curl_api.easy_setopt(curl->easy, option, (const char *)value);
}

static int set_list(FlighthostCurl *curl, int option, CurlList *list)
{
    OwnedList **position = &curl->lists;
    while (*position && (*position)->option != option) position = &(*position)->next;
    OwnedList *owned = *position;
    int fresh = !owned;
    if (!owned) {
        owned = (OwnedList *)calloc(1, sizeof(OwnedList));
        if (!owned) {
            curl_api.slist_free_all(list);
            return CURL_OUT_OF_MEMORY;
        }
    }
    int code = curl_api.easy_setopt(curl->easy, option, list);
    if (code != CURL_OK) {
        curl_api.slist_free_all(list);
        if (fresh) free(owned);
        return code;
    }
    curl_api.slist_free_all(owned->value);
    owned->option = option;
    owned->value = list;
    *position = owned;
    return CURL_OK;
}

int flighthost_curl_set_list(FlighthostCurl *curl, int option, const unsigned char *encoded, int length)
{
    if (!curl || !curl->easy) return CURL_FAILED_INIT;
    if (flighthost_curl_option_kind(option) != OPTION_LIST) return CURL_UNKNOWN_OPTION;
    if (length < 0 || (length > 0 && !encoded)) return CURL_BAD_ARGUMENT;
    CurlList *list = NULL;
    for (int offset = 0; offset < length;) {
        const unsigned char *end = (const unsigned char *)memchr(encoded + offset, 0, (size_t)(length - offset));
        if (!end) {
            curl_api.slist_free_all(list);
            return CURL_BAD_ARGUMENT;
        }
        CurlList *next = curl_api.slist_append(list, (const char *)(encoded + offset));
        if (!next) {
            curl_api.slist_free_all(list);
            return CURL_OUT_OF_MEMORY;
        }
        list = next;
        offset = (int)(end - encoded) + 1;
    }
    return set_list(curl, option, list);
}

int flighthost_curl_set_bytes(FlighthostCurl *curl, int option, const unsigned char *bytes, int length)
{
    if (!curl || !curl->easy) return CURL_FAILED_INIT;
    if (length < 0 || (length > 0 && !bytes)) return CURL_BAD_ARGUMENT;
    if (option == OPT_POST_FIELDS || option == OPT_COPY_POST) {
        if (!bytes) {
            int result = curl_api.easy_setopt(curl->easy, OPT_POST_FIELDS, (const char *)NULL);
            if (result == CURL_OK) curl->posted_length = -1;
            return result;
        }
        int result = curl_api.easy_setopt(curl->easy, OPT_POST_SIZE_LARGE, (int64_t)length);
        if (result != CURL_OK) return result;
        result = curl_api.easy_setopt(curl->easy, OPT_COPY_POST, bytes);
        if (result == CURL_OK) curl->posted_length = length;
        else curl_api.easy_setopt(curl->easy, OPT_POST_SIZE_LARGE, (int64_t)curl->posted_length);
        return result;
    }
    if (option != OPT_READ_DATA) return CURL_UNKNOWN_OPTION;
    unsigned char *upload = length > 0 ? (unsigned char *)malloc((size_t)length) : NULL;
    if (length > 0 && !upload) return CURL_OUT_OF_MEMORY;
    if (length > 0) memcpy(upload, bytes, (size_t)length);
    int code = curl_api.easy_setopt(curl->easy, OPT_READ, on_read);
    if (code != CURL_OK) {
        free(upload);
        return code;
    }
    curl_api.easy_setopt(curl->easy, OPT_READ_DATA, curl);
    curl_api.easy_setopt(curl->easy, OPT_SEEK, on_seek);
    curl_api.easy_setopt(curl->easy, OPT_SEEK_DATA, curl);
    free(curl->upload);
    curl->upload = upload;
    curl->upload_length = (size_t)length;
    curl->upload_offset = 0;
    curl->upload_enabled = 1;
    return CURL_OK;
}

int flighthost_curl_set_callback(FlighthostCurl *curl, int option, int enabled)
{
    if (!curl || !curl->easy) return CURL_FAILED_INIT;
    int code;
    unsigned int flag;
    switch (option) {
        case OPT_WRITE:
            flag = CALLBACK_BODY;
            code = curl_api.easy_setopt(curl->easy, OPT_WRITE, enabled ? on_body : NULL);
            if (code == CURL_OK)
                code = curl_api.easy_setopt(curl->easy, OPT_WRITE_DATA, enabled ? (void *)curl : (void *)stdout);
            break;
        case OPT_HEADER:
            flag = CALLBACK_HEADER;
            code = curl_api.easy_setopt(curl->easy, OPT_HEADER, enabled ? on_header : NULL);
            if (code == CURL_OK)
                code = curl_api.easy_setopt(curl->easy, OPT_HEADER_DATA, enabled ? (void *)curl : NULL);
            break;
        case OPT_PROGRESS: case OPT_TRANSFER:
            flag = option == OPT_PROGRESS ? CALLBACK_PROGRESS : CALLBACK_TRANSFER;
            code = option == OPT_PROGRESS
                ? curl_api.easy_setopt(curl->easy, OPT_PROGRESS, enabled ? on_progress : NULL)
                : curl_api.easy_setopt(curl->easy, OPT_TRANSFER, enabled ? on_transfer : NULL);
            if (code == CURL_OK && enabled) {
                curl_api.easy_setopt(curl->easy, OPT_PROGRESS_DATA, curl);
                code = curl_api.easy_setopt(curl->easy, OPT_NO_PROGRESS, 0L);
            }
            break;
        default: return CURL_UNKNOWN_OPTION;
    }
    if (code == CURL_OK) {
        if (enabled) curl->callbacks |= flag;
        else curl->callbacks &= ~flag;
    }
    return code;
}

FlighthostCurl *flighthost_curl_clone(FlighthostCurl *source)
{
    if (!source || !source->easy) return NULL;
    FlighthostCurl *copy = wrap_easy(curl_api.easy_duphandle(source->easy));
    if (!copy) return NULL;
    /* The copy would write to the source's error buffer, so it is given one of its own, as Lime 8.4 gives it */
    if (source->error_buffer && flighthost_curl_set_error_buffer(copy, 1) != CURL_OK) goto fail;
    copy->posted_length = source->posted_length;
    copy->callbacks = source->callbacks;
    if ((copy->callbacks & CALLBACK_BODY) && curl_api.easy_setopt(copy->easy, OPT_WRITE_DATA, copy) != CURL_OK) goto fail;
    if ((copy->callbacks & CALLBACK_HEADER) && curl_api.easy_setopt(copy->easy, OPT_HEADER_DATA, copy) != CURL_OK) goto fail;
    if ((copy->callbacks & (CALLBACK_PROGRESS | CALLBACK_TRANSFER))
        && curl_api.easy_setopt(copy->easy, OPT_PROGRESS_DATA, copy) != CURL_OK) goto fail;
    if (source->upload_enabled && flighthost_curl_set_bytes(copy, OPT_READ_DATA, source->upload, (int)source->upload_length) != CURL_OK)
        goto fail;
    for (OwnedList *entry = source->lists; entry; entry = entry->next) {
        CurlList *list = NULL;
        for (CurlList *item = entry->value; item; item = item->next) {
            CurlList *next = curl_api.slist_append(list, item->data);
            if (!next) {
                curl_api.slist_free_all(list);
                goto fail;
            }
            list = next;
        }
        if (set_list(copy, entry->option, list) != CURL_OK) goto fail;
    }
    return copy;

fail:
    flighthost_curl_close(copy);
    return NULL;
}

double flighthost_curl_info_number(FlighthostCurl *curl, int info)
{
    if (!curl || !curl->easy) return 0.0;
    switch (info & 0xF00000) {
        case 0x200000: {
            long value = 0;
            return curl_api.easy_getinfo(curl->easy, info, &value) == CURL_OK ? (double)value : 0.0;
        }
        case 0x300000: {
            double value = 0;
            return curl_api.easy_getinfo(curl->easy, info, &value) == CURL_OK ? value : 0.0;
        }
        case 0x600000: {
            int64_t value = 0;
            return curl_api.easy_getinfo(curl->easy, info, &value) == CURL_OK ? (double)value : 0.0;
        }
        default: return 0.0;
    }
}

static int copy_text(const char *text, unsigned char *result, int capacity)
{
    if (!text) return -1;
    size_t length = strlen(text);
    if (length > (size_t)INT_MAX) return -1;
    if (result && capacity >= (int)length) memcpy(result, text, length);
    return (int)length;
}

/* Turns libcurl's error buffer on, empty, or off, as Lime's ERRORBUFFER option does */
int flighthost_curl_set_error_buffer(FlighthostCurl *curl, int enabled)
{
    if (!curl || !curl->easy) return CURL_FAILED_INIT;
    if (enabled) {
        if (!curl->error_buffer) {
            curl->error_buffer = (char *)calloc(CURL_ERROR_SIZE, 1);
            if (!curl->error_buffer) return CURL_OUT_OF_MEMORY;
        }
        curl->error_buffer[0] = 0;
        return curl_api.easy_setopt(curl->easy, OPT_ERROR_BUFFER, curl->error_buffer);
    }
    int code = curl_api.easy_setopt(curl->easy, OPT_ERROR_BUFFER, (char *)NULL);
    free(curl->error_buffer);
    curl->error_buffer = NULL;
    return code;
}

/* What libcurl wrote to the error buffer, or -1 while it is off */
int flighthost_curl_error_buffer(FlighthostCurl *curl, unsigned char *result, int capacity)
{
    if (!curl || !curl->easy || !curl->error_buffer) return -1;
    curl->error_buffer[CURL_ERROR_SIZE - 1] = 0;
    return copy_text(curl->error_buffer, result, capacity);
}

int flighthost_curl_info_string(FlighthostCurl *curl, int info, unsigned char *result, int capacity)
{
    if (!curl || !curl->easy || (info & 0xF00000) != 0x100000) return -1;
    char *text = NULL;
    if (curl_api.easy_getinfo(curl->easy, info, &text) != CURL_OK) return -1;
    return copy_text(text, result, capacity);
}

int flighthost_curl_info_list(FlighthostCurl *curl, int info, unsigned char *result, int capacity)
{
    if (!curl || !curl->easy || info != INFO_COOKIES) return -1;
    CurlList *list = NULL;
    if (curl_api.easy_getinfo(curl->easy, info, &list) != CURL_OK) return -1;
    size_t total = 0;
    for (CurlList *entry = list; entry; entry = entry->next) {
        size_t length = strlen(entry->data) + 1;
        if (length > (size_t)INT_MAX - total) {
            total = (size_t)INT_MAX + 1;
            break;
        }
        if (result && capacity >= 0 && total + length <= (size_t)capacity)
            memcpy(result + total, entry->data, length);
        total += length;
    }
    curl_api.slist_free_all(list);
    return total <= (size_t)INT_MAX ? (int)total : -1;
}

int flighthost_curl_version(unsigned char *result, int capacity)
{
    return has_curl() ? copy_text(curl_api.version(), result, capacity) : -1;
}

/* The authorities HTTPRequest trusts, as PEM, as Lime's lime_curl_get_certificates gives them to WebSockets: their
   length, or 0 where there are none */
int flighthost_curl_certificates(unsigned char *result, int capacity)
{
    return lime_curl_copy_certificates(result, capacity);
}

/* Lime 8.4's versionInfo record: age, features and versionNum, as three little-endian 32-bit integers. */
int flighthost_curl_version_info(int type, unsigned char *result)
{
    if (!has_curl() || !result) return 0;
    const CurlVersionInfo *data = curl_api.version_info(type);
    if (!data) return 0;
    const int values[3] = { data->age, data->features, (int)data->version_num };
    for (int index = 0; index < 3; index++) {
        unsigned int value = (unsigned int)values[index];
        for (int shift = 0; shift < 4; shift++) result[index * 4 + shift] = (unsigned char)(value >> (shift * 8));
    }
    return 1;
}

int flighthost_curl_error(int code, unsigned char *result, int capacity)
{
    return has_curl() ? copy_text(curl_api.easy_strerror(code), result, capacity) : -1;
}

int flighthost_curl_escape(FlighthostCurl *curl, int decode, const unsigned char *source,
    int length, unsigned char *result, int capacity)
{
    if (!curl || !curl->easy || !source || length < 0) return -1;
    int decoded = 0;
    char *text = decode ? curl_api.easy_unescape(curl->easy, (const char *)source, length, &decoded)
        : curl_api.easy_escape(curl->easy, (const char *)source, length);
    if (!text) return -1;
    /* An unescaped %00 is a zero byte the result keeps, so its length is libcurl's, not the text's */
    int copied = decode ? decoded : copy_text(text, NULL, 0);
    if (copied >= 0 && result && capacity >= copied) memcpy(result, text, (size_t)copied);
    curl_api.free(text);
    return copied;
}

int flighthost_curl_read(FlighthostCurl *curl, int headers, unsigned char *result, int capacity)
{
    if (!curl || !curl->easy) return 0;
    CurlBuffer *buffer = headers ? &curl->headers : &curl->body;
    int length = (int)buffer->length;
    if (result && capacity >= length && length > 0) {
        memcpy(result, buffer->bytes, buffer->length);
        buffer->length = 0;
    }
    return length;
}

double flighthost_curl_progress(FlighthostCurl *curl, int transfer, int index)
{
    if (!curl || !curl->easy || index < 0 || index >= 4) return 0.0;
    return transfer ? curl->transfer[index] : curl->progress[index];
}

FlighthostCurlMulti *flighthost_curl_multi_create(void)
{
    if (!has_curl()) return NULL;
    void *handle = curl_api.multi_init();
    if (!handle) return NULL;
#ifdef OPENFL_HASHLINK
    FlighthostCurlMulti *multi = (FlighthostCurlMulti *)hl_gc_alloc_finalizer(sizeof(FlighthostCurlMulti));
    if (multi) {
        memset(multi, 0, sizeof(*multi));
        multi->finalize = flighthost_curl_multi_close;
    }
#else
    FlighthostCurlMulti *multi = (FlighthostCurlMulti *)calloc(1, sizeof(FlighthostCurlMulti));
#endif
    if (!multi) {
        curl_api.multi_cleanup(handle);
        return NULL;
    }
    multi->multi = handle;
    return multi;
}

void flighthost_curl_multi_close(FlighthostCurlMulti *multi)
{
    if (!multi || !multi->multi) return;
    while (multi->members) {
        FlighthostCurl *curl = multi->members;
        curl_api.multi_remove_handle(multi->multi, curl->easy);
        multi->members = curl->next;
        curl->owner = NULL;
        curl->next = NULL;
    }
    curl_api.multi_cleanup(multi->multi);
    multi->multi = NULL;
#ifndef OPENFL_HASHLINK
    free(multi);
#endif
}

int flighthost_curl_multi_add(FlighthostCurlMulti *multi, FlighthostCurl *curl)
{
    if (!multi || !multi->multi) return CURL_MULTI_BAD_HANDLE;
    if (!curl || !curl->easy) return CURL_MULTI_BAD_EASY_HANDLE;
    if (curl->owner) return CURL_MULTI_ADDED_ALREADY;
    int result = curl_api.multi_add_handle(multi->multi, curl->easy);
    if (result == CURL_OK) {
        curl->upload_offset = 0;
        curl->owner = multi;
        curl->next = multi->members;
        multi->members = curl;
    }
    return result;
}

int flighthost_curl_multi_remove(FlighthostCurlMulti *multi, FlighthostCurl *curl)
{
    if (!multi || !multi->multi) return CURL_MULTI_BAD_HANDLE;
    if (!curl || !curl->easy || curl->owner != multi) return CURL_MULTI_BAD_EASY_HANDLE;
    int result = curl_api.multi_remove_handle(multi->multi, curl->easy);
    if (result != CURL_OK) return result;
    FlighthostCurl **entry = &multi->members;
    while (*entry && *entry != curl) entry = &(*entry)->next;
    if (*entry) *entry = curl->next;
    curl->owner = NULL;
    curl->next = NULL;
    return CURL_OK;
}

int flighthost_curl_multi_perform(FlighthostCurlMulti *multi)
{
    if (!multi || !multi->multi) return CURL_MULTI_BAD_HANDLE;
    return curl_api.multi_perform(multi->multi, &multi->running);
}

int flighthost_curl_multi_wait(FlighthostCurlMulti *multi, int timeout)
{
    if (!multi || !multi->multi) return CURL_MULTI_BAD_HANDLE;
    int descriptors = 0;
    return curl_api.multi_wait(multi->multi, NULL, 0, timeout, &descriptors);
}

/* As curl_multi_wait, but waits the whole timeout with no transfers, and ends early on curl_multi_wakeup */
int flighthost_curl_multi_poll(FlighthostCurlMulti *multi, int timeout)
{
    if (!multi || !multi->multi) return CURL_MULTI_BAD_HANDLE;
    int descriptors = 0;
    return curl_api.multi_poll(multi->multi, NULL, 0, timeout, &descriptors);
}

/* Ends a curl_multi_poll in progress, or the next one; libcurl allows it from any thread */
int flighthost_curl_multi_wakeup(FlighthostCurlMulti *multi)
{
    if (!multi || !multi->multi) return CURL_MULTI_BAD_HANDLE;
    return curl_api.multi_wakeup(multi->multi);
}

int flighthost_curl_multi_running(FlighthostCurlMulti *multi)
{
    return multi && multi->multi ? multi->running : 0;
}

int flighthost_curl_multi_set_number(FlighthostCurlMulti *multi, int option, double value)
{
    if (!multi || !multi->multi) return CURL_MULTI_BAD_HANDLE;
    if (option >= 0 && option < 10000 && value >= LONG_MIN && value < -(double)LONG_MIN)
        return curl_api.multi_setopt(multi->multi, option, (long)value);
    if (option >= 30000 && option < 40000 && value >= INT64_MIN && value < -(double)INT64_MIN)
        return curl_api.multi_setopt(multi->multi, option, (int64_t)value);
    return 6; /* CURLM_UNKNOWN_OPTION */
}

FlighthostCurl *flighthost_curl_multi_read(FlighthostCurlMulti *multi, unsigned char *result)
{
    if (!multi || !multi->multi || !result) return NULL;
    int remaining = 0;
    CurlMessage *message;
    while ((message = curl_api.multi_info_read(multi->multi, &remaining))) {
        if (message->message != CURL_MESSAGE_DONE) continue;
        for (FlighthostCurl *curl = multi->members; curl; curl = curl->next) {
            if (curl->easy != message->easy) continue;
            uint32_t status = (uint32_t)message->detail.result;
            for (int byte = 0; byte < 4; ++byte)
                result[byte] = (unsigned char)(status >> (byte * 8));
            return curl;
        }
    }
    return NULL;
}

#ifdef OPENFL_HASHLINK
#define EASY _ABSTRACT(flighthost_curl_easy)
#define MULTI _ABSTRACT(flighthost_curl_multi)
DEFINE_PRIM(EASY, create, _NO_ARG);
DEFINE_PRIM(EASY, clone, EASY);
DEFINE_PRIM(_VOID, close, EASY);
DEFINE_PRIM(_VOID, reset, EASY);
DEFINE_PRIM(_I32, perform, EASY);
DEFINE_PRIM(_I32, pause, EASY _I32);
DEFINE_PRIM(_I32, global_init, _I32);
DEFINE_PRIM(_VOID, global_cleanup, _NO_ARG);
DEFINE_PRIM(_F64, get_date, _BYTES _I32);
DEFINE_PRIM(_I32, option_kind, _I32);
DEFINE_PRIM(_I32, set_number, EASY _I32 _F64);
DEFINE_PRIM(_I32, set_string, EASY _I32 _BYTES);
DEFINE_PRIM(_I32, set_list, EASY _I32 _BYTES _I32);
DEFINE_PRIM(_I32, set_bytes, EASY _I32 _BYTES _I32);
DEFINE_PRIM(_I32, set_callback, EASY _I32 _I32);
DEFINE_PRIM(_F64, info_number, EASY _I32);
DEFINE_PRIM(_I32, info_string, EASY _I32 _BYTES _I32);
DEFINE_PRIM(_I32, info_list, EASY _I32 _BYTES _I32);
DEFINE_PRIM(_I32, version, _BYTES _I32);
DEFINE_PRIM(_I32, certificates, _BYTES _I32);
DEFINE_PRIM(_I32, set_error_buffer, EASY _I32);
DEFINE_PRIM(_I32, error_buffer, EASY _BYTES _I32);
DEFINE_PRIM(_I32, version_info, _I32 _BYTES);
DEFINE_PRIM(_I32, error, _I32 _BYTES _I32);
DEFINE_PRIM(_I32, escape, EASY _I32 _BYTES _I32 _BYTES _I32);
DEFINE_PRIM(_I32, read, EASY _I32 _BYTES _I32);
DEFINE_PRIM(_F64, progress, EASY _I32 _I32);
DEFINE_PRIM(MULTI, multi_create, _NO_ARG);
DEFINE_PRIM(_VOID, multi_close, MULTI);
DEFINE_PRIM(_I32, multi_add, MULTI EASY);
DEFINE_PRIM(_I32, multi_remove, MULTI EASY);
DEFINE_PRIM(_I32, multi_perform, MULTI);
DEFINE_PRIM(_I32, multi_wait, MULTI _I32);
DEFINE_PRIM(_I32, multi_poll, MULTI _I32);
DEFINE_PRIM(_I32, multi_wakeup, MULTI);
DEFINE_PRIM(_I32, multi_running, MULTI);
DEFINE_PRIM(_I32, multi_set_number, MULTI _I32 _F64);
DEFINE_PRIM(EASY, multi_read, MULTI _BYTES);
#endif
