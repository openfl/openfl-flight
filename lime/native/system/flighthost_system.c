/*
 * Files, the trash and the process's memory, for lime.system.System. Carried from Lime 8.4.0-rc.1 (MIT):
 * project/src/system/SystemFiles.cpp (free space, hidden and link checks) and SDLSystem.cpp (private memory and
 * X11's idle time), and from native-desktop 1.2.2 (MIT): project/src/Trash.cpp (Linux's trash, through GIO or the
 * freedesktop.org trash specification) and project/src/StorageVolumes.cpp (Linux's mounted block devices, from
 * /proc/self/mountinfo). Recorded in agents/flight-gaps.md.
 */
#ifndef _GNU_SOURCE
#define _GNU_SOURCE
#endif

#include "flighthost_system.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#ifdef _WIN32
#include <windows.h>
#include <bcrypt.h>
#ifdef _MSC_VER
#pragma comment(lib, "bcrypt")
#endif
#else
#include <dlfcn.h>
#include <errno.h>
#include <fcntl.h>
#include <limits.h>
#include <sys/stat.h>
#include <sys/statvfs.h>
#include <time.h>
#include <unistd.h>
#if defined(__linux__)
#include <sys/syscall.h>
#endif
#endif

#ifdef _WIN32
static wchar_t *to_wide(const char *text)
{
    int length = MultiByteToWideChar(CP_UTF8, 0, text, -1, NULL, 0);
    if (length <= 0) return NULL;
    wchar_t *result = (wchar_t *)malloc(sizeof(wchar_t) * (size_t)length);
    if (result) MultiByteToWideChar(CP_UTF8, 0, text, -1, result, length);
    return result;
}
#endif

double flighthost_system_free_space(const unsigned char *path)
{
    const char *text = (const char *)path;
    if (!text || !text[0]) return -1;
#ifdef _WIN32
    /* GetDiskFreeSpaceEx takes a folder, so a file's folder, or the nearest one that exists, is asked */
    wchar_t *folder = to_wide(text);
    if (!folder) return -1;
    double result = -1;
    for (;;) {
        ULARGE_INTEGER available;
        if (GetDiskFreeSpaceExW(folder, &available, NULL, NULL)) {
            result = (double)available.QuadPart;
            break;
        }
        /* Up to the folder holding it, keeping the separator of a drive or root folder */
        wchar_t *separator = NULL;
        for (wchar_t *at = folder; *at; at++) if (*at == L'\\' || *at == L'/') separator = at;
        if (!separator) break;
        size_t index = (size_t)(separator - folder);
        size_t keep = (index == 0 || folder[index - 1] == L':') ? index + 1 : index;
        if (keep >= wcslen(folder)) break;
        folder[keep] = 0;
    }
    free(folder);
    return result;
#else
    /* The space this user can use, which leaves out what is kept for the system */
    struct statvfs info;
    if (statvfs(text, &info) != 0) return -1;
    return (double)info.f_bavail * (double)info.f_frsize;
#endif
}

int flighthost_system_is_hidden(const unsigned char *path)
{
    const char *text = (const char *)path;
    if (!text || !text[0]) return 0;
#ifdef _WIN32
    /* What Explorer hides. A name that starts with a dot is shown there */
    wchar_t *wide = to_wide(text);
    if (!wide) return 0;
    /* A volume's root has the hidden attribute on NTFS, but Explorer shows every drive, so a root, or a folder a
       volume is mounted at, is not hidden (#2614) */
    wchar_t full[MAX_PATH + 2];
    wchar_t root[MAX_PATH + 1];
    DWORD length = GetFullPathNameW(wide, MAX_PATH, full, NULL);
    if (length > 0 && length < MAX_PATH && GetVolumePathNameW(full, root, MAX_PATH)) {
        if (full[length - 1] != L'\\') {
            full[length] = L'\\';
            full[length + 1] = 0;
        }
        if (_wcsicmp(full, root) == 0) {
            free(wide);
            return 0;
        }
    }
    DWORD attributes = GetFileAttributesW(wide);
    free(wide);
    return attributes != INVALID_FILE_ATTRIBUTES && (attributes & FILE_ATTRIBUTE_HIDDEN) != 0;
#else
    struct stat info;
    if (lstat(text, &info) != 0) return 0;
#ifdef __APPLE__
    /* The Finder also hides what has the hidden flag */
    if (info.st_flags & UF_HIDDEN) return 1;
#endif
    /* A name that starts with a dot, other than . and .., as ls and file managers leave out */
    size_t end = strlen(text);
    while (end > 1 && text[end - 1] == '/') end--;
    size_t start = end;
    while (start > 0 && text[start - 1] != '/') start--;
    size_t size = end - start;
    if (size == 0 || text[start] != '.') return 0;
    if (size == 1 || (size == 2 && text[start + 1] == '.')) return 0;
    return 1;
#endif
}

int flighthost_system_is_symbolic_link(const unsigned char *path)
{
    const char *text = (const char *)path;
    if (!text || !text[0]) return 0;
#ifdef _WIN32
    /* Junctions and other reparse points are links to Windows, as they are to AIR */
    wchar_t *wide = to_wide(text);
    if (!wide) return 0;
    DWORD attributes = GetFileAttributesW(wide);
    free(wide);
    return attributes != INVALID_FILE_ATTRIBUTES && (attributes & FILE_ATTRIBUTE_REPARSE_POINT) != 0;
#else
    struct stat info;
    return lstat(text, &info) == 0 && S_ISLNK(info.st_mode);
#endif
}

#if defined(__linux__) && !defined(__ANDROID__)
typedef struct {
    int loaded;
    int available;
    void *(*file_new_for_path)(const char *);
    int (*file_trash)(void *, void *, void **);
    void (*object_unref)(void *);
    void (*error_free)(void *);
} GioLibrary;

static GioLibrary gio;

static int load_gio(void)
{
    if (gio.loaded) return gio.available;
    gio.loaded = 1;
    void *library = dlopen("libgio-2.0.so.0", RTLD_NOW | RTLD_LOCAL);
    if (!library) return 0;
    gio.file_new_for_path = (void *(*)(const char *))dlsym(library, "g_file_new_for_path");
    gio.file_trash = (int (*)(void *, void *, void **))dlsym(library, "g_file_trash");
    gio.object_unref = (void (*)(void *))dlsym(library, "g_object_unref");
    gio.error_free = (void (*)(void *))dlsym(library, "g_error_free");
    gio.available = gio.file_new_for_path && gio.file_trash && gio.object_unref && gio.error_free;
    return gio.available;
}

static char *join(const char *a, const char *b)
{
    size_t length = strlen(a) + strlen(b) + 1;
    char *result = (char *)malloc(length);
    if (result) snprintf(result, length, "%s%s", a, b);
    return result;
}

static char *percent_encode(const char *path)
{
    static const char *hex = "0123456789ABCDEF";
    char *result = (char *)malloc(strlen(path) * 3 + 1);
    if (!result) return NULL;
    char *out = result;
    for (const unsigned char *at = (const unsigned char *)path; *at; at++) {
        unsigned char c = *at;
        if ((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9') || strchr("/-_.~", c)) {
            *out++ = (char)c;
        } else {
            *out++ = '%';
            *out++ = hex[c >> 4];
            *out++ = hex[c & 15];
        }
    }
    *out = 0;
    return result;
}

/* The user's home trash of the freedesktop.org trash specification, for files on the same file system */
static int move_to_home_trash(const char *path)
{
    const char *data_home = getenv("XDG_DATA_HOME");
    const char *home = getenv("HOME");
    char *trash = (data_home && data_home[0]) ? join(data_home, "/Trash") : (home ? join(home, "/.local/share/Trash") : NULL);
    if (!trash) return 0;
    int result = 0;
    char *files = join(trash, "/files");
    char *infos = join(trash, "/info");
    char *encoded = percent_encode(path);
    char *parent = strdup(trash);
    if (!files || !infos || !encoded || !parent) goto done;
    char *slash = strrchr(parent, '/');
    if (slash && slash != parent) *slash = 0;
    mkdir(parent, 0700);
    mkdir(trash, 0700);
    mkdir(files, 0700);
    mkdir(infos, 0700);

    /* Another file system's files go to its own trash, which this does not make */
    struct stat item, trash_info;
    if (lstat(path, &item) != 0 || stat(files, &trash_info) != 0 || item.st_dev != trash_info.st_dev) goto done;

    const char *name = strrchr(path, '/');
    name = name ? name + 1 : path;
    time_t now = time(NULL);
    struct tm local;
    localtime_r(&now, &local);
    char date[32];
    strftime(date, sizeof(date), "%Y-%m-%dT%H:%M:%S", &local);

    for (int attempt = 1; attempt < 1000; attempt++) {
        char candidate[PATH_MAX];
        if (attempt == 1) snprintf(candidate, sizeof(candidate), "%s", name);
        else snprintf(candidate, sizeof(candidate), "%s.%d", name, attempt);
        char info[PATH_MAX];
        char target[PATH_MAX];
        snprintf(info, sizeof(info), "%s/%s.trashinfo", infos, candidate);
        snprintf(target, sizeof(target), "%s/%s", files, candidate);

        /* The info file is made first, and only where none exists, which claims the name */
        int file = open(info, O_WRONLY | O_CREAT | O_EXCL, 0600);
        if (file < 0) {
            if (errno == EEXIST) continue;
            goto done;
        }
        size_t length = strlen(encoded) + strlen(date) + 64;
        char *content = (char *)malloc(length);
        int written = 0;
        if (content) {
            snprintf(content, length, "[Trash Info]\nPath=%s\nDeletionDate=%s\n", encoded, date);
            written = write(file, content, strlen(content)) == (ssize_t)strlen(content);
            free(content);
        }
        close(file);

        if (written && access(target, F_OK) != 0 && rename(path, target) == 0) {
            result = 1;
            goto done;
        }
        unlink(info);
        if (!written || access(target, F_OK) != 0) goto done;
    }

done:
    free(trash);
    free(files);
    free(infos);
    free(encoded);
    free(parent);
    return result;
}
#endif

int flighthost_system_move_to_trash(const unsigned char *path)
{
    const char *text = (const char *)path;
    if (!text || !text[0]) return 0;
#if defined(__linux__) && !defined(__ANDROID__)
    /* The item itself, not what a link points to, in an absolute path for its trash info */
    char *absolute = strdup(text);
    if (!absolute) return 0;
    size_t end = strlen(absolute);
    while (end > 1 && absolute[end - 1] == '/') absolute[--end] = 0;
    char *slash = strrchr(absolute, '/');
    const char *folder = slash == NULL ? "." : (slash == absolute ? "/" : NULL);
    const char *name = slash == NULL ? absolute : slash + 1;
    if (slash && slash != absolute) *slash = 0;
    char resolved[PATH_MAX];
    int ok = realpath(folder ? folder : absolute, resolved) != NULL;
    char full[PATH_MAX * 2];
    if (ok) snprintf(full, sizeof(full), "%s%s%s", resolved, strcmp(resolved, "/") == 0 ? "" : "/", name);
    free(absolute);
    if (!ok) return 0;

    struct stat item;
    if (lstat(full, &item) != 0) return 0;

    if (load_gio()) {
        void *file = gio.file_new_for_path(full);
        void *error = NULL;
        int result = gio.file_trash(file, NULL, &error) != 0;
        if (error) gio.error_free(error);
        gio.object_unref(file);
        if (result) return 1;
    }
    return move_to_home_trash(full);
#else
    /* The Recycle Bin and the macOS Trash are not carried yet: lime-flight's native builds are Linux ones */
    return 0;
#endif
}

double flighthost_system_private_memory(void)
{
#if defined(__linux__)
    /* The resident memory that isn't a mapped file or shared, or all resident memory on kernels before 4.5, which
       don't separate it */
    FILE *stream = fopen("/proc/self/status", "r");
    if (!stream) return -1;
    char line[256];
    double resident = -1;
    double result = -1;
    while (fgets(line, sizeof(line), stream)) {
        if (strncmp(line, "RssAnon:", 8) == 0) {
            result = atof(line + 8) * 1024.0;
            break;
        } else if (strncmp(line, "VmRSS:", 6) == 0) {
            resident = atof(line + 6) * 1024.0;
        }
    }
    fclose(stream);
    return result >= 0 ? result : resident;
#else
    return -1;
#endif
}

#if defined(__linux__) && !defined(__ANDROID__)
/* XScreenSaver's idle time, through libXss loaded as SDL loads its X11 libraries, so neither is linked */
typedef struct {
    unsigned long window;
    int state;
    int kind;
    unsigned long til_or_since;
    unsigned long idle;
    unsigned long event_mask;
} ScreenSaverInfo;
#endif

double flighthost_system_x11_idle_time(void)
{
#if defined(__linux__) && !defined(__ANDROID__)
    static int loaded = 0;
    static void *display = NULL;
    static unsigned long root = 0;
    static ScreenSaverInfo *info = NULL;
    static int (*query_info)(void *, unsigned long, ScreenSaverInfo *) = NULL;
    if (!loaded) {
        loaded = 1;
        /* Under Wayland, XWayland only sees input that goes to X11 clients */
        const char *wayland = getenv("WAYLAND_DISPLAY");
        if (wayland && wayland[0]) return -1;
        void *x11 = dlopen("libX11.so.6", RTLD_NOW | RTLD_LOCAL);
        void *xss = x11 ? dlopen("libXss.so.1", RTLD_NOW | RTLD_LOCAL) : NULL;
        if (xss) {
            void *(*open_display)(const char *) = (void *(*)(const char *))dlsym(x11, "XOpenDisplay");
            unsigned long (*default_root)(void *) = (unsigned long (*)(void *))dlsym(x11, "XDefaultRootWindow");
            ScreenSaverInfo *(*alloc_info)(void) = (ScreenSaverInfo *(*)(void))dlsym(xss, "XScreenSaverAllocInfo");
            int (*query_extension)(void *, int *, int *) = (int (*)(void *, int *, int *))dlsym(xss, "XScreenSaverQueryExtension");
            query_info = (int (*)(void *, unsigned long, ScreenSaverInfo *))dlsym(xss, "XScreenSaverQueryInfo");
            /* The connection and the libraries stay open for later reads */
            display = (open_display && default_root && alloc_info && query_extension && query_info) ? open_display(NULL) : NULL;
            int event_base, error_base;
            if (display && query_extension(display, &event_base, &error_base)) {
                root = default_root(display);
                info = alloc_info();
            }
        }
    }
    if (info && query_info(display, root, info)) return (double)info->idle;
#endif
    return -1;
}

#if defined(__linux__) && !defined(__ANDROID__)
/* mountinfo escapes spaces and other characters as \ooo; unescapes text in place */
static void unescape_mount(char *text)
{
    char *out = text;
    for (char *in = text; *in; in++)
    {
        if (in[0] == '\\' && in[1] >= '0' && in[1] <= '7' && in[2] >= '0' && in[2] <= '7' && in[3] >= '0' && in[3] <= '7')
        {
            *out++ = (char)((in[1] - '0') * 64 + (in[2] - '0') * 8 + (in[3] - '0'));
            in += 3;
            continue;
        }
        *out++ = *in;
    }
    *out = 0;
}

/* The kernel's removable flag of the whole disk, as /sys/block/sdb for /dev/sdb1 */
static int is_removable_device(const char *source)
{
    if (strncmp(source, "/dev/", 5) != 0) return 0;

    char link[4200], real[4096], path[8300];
    snprintf(link, sizeof(link), "/sys/class/block/%s", source + 5);
    ssize_t length = readlink(link, real, sizeof(real) - 1);
    if (length <= 0) return 0;
    real[length] = 0;

    /* A partition's folder is inside its disk's, and the disk has the removable file */
    snprintf(path, sizeof(path), "/sys/class/block/%s", real);
    for (int depth = 0; depth < 2; depth++)
    {
        size_t end = strlen(path);
        if (end + 11 < sizeof(path))
        {
            memcpy(path + end, "/removable", 11);
            FILE *file = fopen(path, "r");
            path[end] = 0;
            if (file)
            {
                int value = fgetc(file);
                fclose(file);
                return value == '1';
            }
        }
        char *slash = strrchr(path, '/');
        if (!slash) break;
        *slash = 0;
    }
    return 0;
}

static void append(unsigned char *buffer, int capacity, int *length, const char *text)
{
    size_t size = strlen(text);
    if (*length + (int)size < capacity) memcpy(buffer + *length, text, size);
    *length += (int)size;
}
#endif

int flighthost_system_storage_volumes(unsigned char *buffer, int capacity)
{
#if defined(__linux__) && !defined(__ANDROID__)
    FILE *file = fopen("/proc/self/mountinfo", "r");
    if (!file) return -1;

    char line[8192];
    int length = 0;

    while (fgets(line, sizeof(line), file))
    {
        /* id parent major:minor root mountPoint options [optional fields] - fileSystem source superOptions */
        char *separator = strstr(line, " - ");
        if (!separator) continue;

        char root[4096], mount_point[4096], options[1024];
        if (sscanf(line, "%*s %*s %*s %4095s %4095s %1023s", root, mount_point, options) != 3) continue;

        char file_system[256], source[4096];
        if (sscanf(separator + 3, "%255s %4095s", file_system, source) != 2) continue;

        /* Block devices, which leaves out /proc, tmpfs and the like, but not their bind mounts of folders */
        if (strncmp(source, "/dev/", 5) != 0 || strcmp(root, "/") != 0) continue;

        unescape_mount(mount_point);
        const char *base = strrchr(mount_point, '/');
        base = base ? base + 1 : mount_point;
        int writable = strncmp(options, "rw", 2) == 0 && (options[2] == ',' || options[2] == 0);

        /* rootDirectory, name, fileSystemType, drive, isRemovable, isWritable, as Lime's System::GetStorageVolumes */
        append(buffer, capacity, &length, mount_point);
        append(buffer, capacity, &length, "\x1F");
        append(buffer, capacity, &length, *base ? base : mount_point);
        append(buffer, capacity, &length, "\x1F");
        append(buffer, capacity, &length, file_system);
        append(buffer, capacity, &length, "\x1F\x1F");
        append(buffer, capacity, &length, is_removable_device(source) ? "1\x1F" : "0\x1F");
        append(buffer, capacity, &length, writable ? "1\x1E" : "0\x1E");
    }

    fclose(file);
    if (length < capacity) buffer[length] = 0;
    return length;
#else
    (void)buffer;
    (void)capacity;
    return -1;
#endif
}

/*
	length bytes from the platform's cryptographically secure source, as Lime 8.4's System::GetSecureRandomBytes
	(project/src/system/SecureRandom.cpp, MIT) takes them for a WebSocket client's masks and key: BCryptGenRandom on
	Windows, arc4random_buf on Apple and the BSDs, and getrandom, then /dev/urandom, on Linux. Whether all came.
*/
int flighthost_system_secure_random(unsigned char *data, int length)
{
    if (length <= 0) return 1;
    if (!data) return 0;
#if defined(_WIN32)
    return BCryptGenRandom(NULL, data, (ULONG)length, BCRYPT_USE_SYSTEM_PREFERRED_RNG) >= 0;
#elif defined(__APPLE__) || defined(__FreeBSD__) || defined(__OpenBSD__) || defined(__NetBSD__)
    arc4random_buf(data, (size_t)length);
    return 1;
#else
    int filled = 0;
#if defined(__linux__) && defined(SYS_getrandom)
    /* getrandom where the kernel has it, which needs no descriptor and waits only until the pool is first seeded */
    while (filled < length) {
        long result = syscall(SYS_getrandom, data + filled, (size_t)(length - filled), 0);
        if (result > 0) filled += (int)result;
        else if (result < 0 && errno == EINTR) continue;
        else break;
    }
    if (filled == length) return 1;
#endif
    int file = open("/dev/urandom", O_RDONLY);
    if (file < 0) return 0;
    while (filled < length) {
        ssize_t result = read(file, data + filled, (size_t)(length - filled));
        if (result > 0) filled += (int)result;
        else if (result < 0 && errno == EINTR) continue;
        else break;
    }
    close(file);
    return filled == length;
#endif
}

#ifdef OPENFL_HASHLINK
#define HL_NAME(name) flighthost_system_##name
#include <hl.h>

HL_PRIM double HL_NAME(free_space_hl)(vbyte *path) { return flighthost_system_free_space(path); }
DEFINE_PRIM_WITH_NAME(_F64, free_space_hl, _BYTES, free_space);
HL_PRIM bool HL_NAME(is_hidden_hl)(vbyte *path) { return flighthost_system_is_hidden(path) != 0; }
DEFINE_PRIM_WITH_NAME(_BOOL, is_hidden_hl, _BYTES, is_hidden);
HL_PRIM bool HL_NAME(is_symbolic_link_hl)(vbyte *path) { return flighthost_system_is_symbolic_link(path) != 0; }
DEFINE_PRIM_WITH_NAME(_BOOL, is_symbolic_link_hl, _BYTES, is_symbolic_link);
HL_PRIM bool HL_NAME(move_to_trash_hl)(vbyte *path)
{
    /* Moving a large folder takes a while, during which the collector may run */
    hl_blocking(true);
    int result = flighthost_system_move_to_trash(path);
    hl_blocking(false);
    return result != 0;
}
DEFINE_PRIM_WITH_NAME(_BOOL, move_to_trash_hl, _BYTES, move_to_trash);
HL_PRIM double HL_NAME(private_memory_hl)(void) { return flighthost_system_private_memory(); }
DEFINE_PRIM_WITH_NAME(_F64, private_memory_hl, _NO_ARG, private_memory);
HL_PRIM double HL_NAME(x11_idle_time_hl)(void) { return flighthost_system_x11_idle_time(); }
DEFINE_PRIM_WITH_NAME(_F64, x11_idle_time_hl, _NO_ARG, x11_idle_time);
HL_PRIM int HL_NAME(storage_volumes_hl)(vbyte *buffer, int capacity)
{
    /* A network mount can take a moment to answer, during which the collector may run */
    hl_blocking(true);
    int result = flighthost_system_storage_volumes(buffer, capacity);
    hl_blocking(false);
    return result;
}
DEFINE_PRIM_WITH_NAME(_I32, storage_volumes_hl, _BYTES _I32, storage_volumes);
HL_PRIM bool HL_NAME(secure_random_hl)(vbyte *data, int length) { return flighthost_system_secure_random(data, length) != 0; }
DEFINE_PRIM_WITH_NAME(_BOOL, secure_random_hl, _BYTES _I32, secure_random);
#endif
