#ifndef _GNU_SOURCE
#define _GNU_SOURCE
#endif

#include "flighthost_process.h"

#include <stdint.h>
#include <stdlib.h>
#include <string.h>

#ifndef _WIN32
#include <pthread.h>
#include <signal.h>

static int child_write(FlighthostChild *child, const unsigned char *bytes, int length);

// Rust's native shell can be loaded by a process with the default SIGPIPE handler.
int flighthost_child_write(FlighthostChild *child, const unsigned char *bytes, int offset, int length)
{
    sigset_t signal_set, previous, pending;
    sigemptyset(&signal_set);
    sigaddset(&signal_set, SIGPIPE);
    if (pthread_sigmask(SIG_BLOCK, &signal_set, &previous) != 0)
        return -1;
    int had_signal = sigpending(&pending) == 0 && sigismember(&pending, SIGPIPE);
    int count = child_write(child, bytes + offset, length);
    if (count < 0 && !had_signal && !sigismember(&previous, SIGPIPE)
        && sigpending(&pending) == 0 && sigismember(&pending, SIGPIPE)) {
        int caught;
        sigwait(&signal_set, &caught);
    }
    pthread_sigmask(SIG_SETMASK, &previous, NULL);
    return count;
}
#endif

#ifdef OPENFL_FLIGHT_PROCESS
#ifndef FLIGHT_HOST_SHELL
#define FLIGHT_HOST_SHELL
#endif
#include "flight_ffi.h"

FlighthostChild *flighthost_child_spawn(const unsigned char *executable, const unsigned char *directory,
    const unsigned char *arguments, int count)
{
    if (count < 0)
        return NULL;
    const char **argv = count == 0 ? NULL : (const char **)calloc((size_t)count, sizeof(*argv));
    if (count > 0 && !argv)
        return NULL;
    for (int i = 0; i < count; ++i) {
        argv[i] = (const char *)arguments;
        arguments += strlen(argv[i]) + 1;
    }
    FlightNativeShellHost *host = flight_create_native_shell_host();
    const FlightNativeShellProcessCapability *capability = host ? flight_get_native_shell_host_process_capability(host) : NULL;
    char *reason = NULL;
    FlightNativeShellProcess *child = capability ? flight_spawn_native_shell_process(capability,
        (const char *)executable, argv, (size_t)count, (const char *)directory, NULL, NULL, 0, &reason) : NULL;
    if (reason)
        flight_free_string(reason);
    flight_destroy_native_shell_host(host);
    free(argv);
    return (FlighthostChild *)child;
}

int flighthost_child_read(FlighthostChild *child, int output, unsigned char *bytes, int length)
{
    const FlightNativeShellProcess *process = (const FlightNativeShellProcess *)child;
    return (int)(output ? flight_read_native_shell_process_stdout(process, bytes, (size_t)length)
        : flight_read_native_shell_process_stderr(process, bytes, (size_t)length));
}

static int child_write(FlighthostChild *child, const unsigned char *bytes, int length)
{
    size_t count = flight_write_native_shell_process_stdin((const FlightNativeShellProcess *)child, (void *)bytes, (size_t)length);
    return count == 0 && length != 0 ? -1 : (int)count;
}

void flighthost_child_close_input(FlighthostChild *child)
{
    flight_close_native_shell_process_stdin((const FlightNativeShellProcess *)child);
}

int flighthost_child_wait(FlighthostChild *child, unsigned char *code)
{
    int32_t status;
    bool has_code;
    char *signal = NULL;
    if (!flight_wait_native_shell_process_exit((const FlightNativeShellProcess *)child, &status, &has_code, &signal))
        return -1;
    if (signal)
        flight_free_string(signal);
    if (!has_code)
        status = -1;
    memcpy(code, &status, sizeof(status));
    return 1;
}

int flighthost_child_kill(FlighthostChild *child)
{
    return flight_terminate_native_shell_process((const FlightNativeShellProcess *)child);
}

void flighthost_child_free(FlighthostChild *child)
{
    flight_free_native_shell_process((FlightNativeShellProcess *)child);
}

#elif defined(_WIN32)

#ifndef _WIN32_WINNT
#define _WIN32_WINNT 0x0600
#endif
#include <windows.h>

struct FlighthostChild {
    HANDLE process;
    HANDLE input;
    HANDLE output;
    HANDLE error;
};

static wchar_t *wide_string(const char *text)
{
    int length = MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, text, -1, NULL, 0);
    if (length == 0)
        return NULL;
    wchar_t *wide = (wchar_t *)malloc((size_t)length * sizeof(*wide));
    if (wide && !MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, text, -1, wide, length)) {
        free(wide);
        return NULL;
    }
    return wide;
}

static char *quote_argument(char *destination, const char *argument)
{
    *destination++ = '"';
    while (*argument) {
        size_t slashes = 0;
        while (*argument == '\\') {
            ++slashes;
            ++argument;
        }
        if (*argument == '"' || *argument == '\0')
            slashes *= 2;
        while (slashes > 0) {
            *destination++ = '\\';
            --slashes;
        }
        if (*argument == '"')
            *destination++ = '\\';
        if (*argument)
            *destination++ = *argument++;
    }
    *destination++ = '"';
    return destination;
}

static wchar_t *command_line(const char *executable, const char *arguments, int count)
{
    size_t length = 2 * strlen(executable) + 3;
    const char *argument = arguments;
    for (int i = 0; i < count; ++i) {
        size_t size = strlen(argument);
        if (size > (SIZE_MAX - length - 4) / 2)
            return NULL;
        length += 2 * size + 4;
        argument += size + 1;
    }
    char *encoded = (char *)malloc(length);
    if (!encoded)
        return NULL;
    char *end = quote_argument(encoded, executable);
    for (int i = 0; i < count; ++i) {
        *end++ = ' ';
        end = quote_argument(end, arguments);
        arguments += strlen(arguments) + 1;
    }
    *end = '\0';
    wchar_t *wide = wide_string(encoded);
    free(encoded);
    return wide;
}

static void close_handle(HANDLE handle)
{
    if (handle)
        CloseHandle(handle);
}

FlighthostChild *flighthost_child_spawn(const unsigned char *executable, const unsigned char *directory,
    const unsigned char *arguments, int count)
{
    FlighthostChild *child = (FlighthostChild *)calloc(1, sizeof(*child));
    wchar_t *command = command_line((const char *)executable, (const char *)arguments, count);
    wchar_t *program = wide_string((const char *)executable);
    wchar_t *cwd = directory ? wide_string((const char *)directory) : NULL;

    HANDLE ends[3][2] = {{NULL, NULL}, {NULL, NULL}, {NULL, NULL}};
    HANDLE child_ends[3];
    SECURITY_ATTRIBUTES security = {sizeof(security), NULL, TRUE};
    STARTUPINFOEXW startup;
    PROCESS_INFORMATION process;
    ZeroMemory(&startup, sizeof(startup));
    startup.StartupInfo.cb = sizeof(startup);
    SIZE_T attributes_size = 0;
    LPPROC_THREAD_ATTRIBUTE_LIST attributes = NULL;
    int initialized = 0;
    int launched = 0;

    if (child && command && program && (!directory || cwd)) {
        // Only these three pipe ends may be inherited by this child.
        for (int i = 0; i < 3; ++i) {
            int parent = i == 0 ? 1 : 0;
            if (!CreatePipe(&ends[i][0], &ends[i][1], &security, 0)
                || !SetHandleInformation(ends[i][parent], HANDLE_FLAG_INHERIT, 0))
                goto cleanup;
            child_ends[i] = ends[i][1 - parent];
        }
        InitializeProcThreadAttributeList(NULL, 1, 0, &attributes_size);
        attributes = (LPPROC_THREAD_ATTRIBUTE_LIST)malloc(attributes_size);
        if (!attributes || !InitializeProcThreadAttributeList(attributes, 1, 0, &attributes_size))
            goto cleanup;
        initialized = 1;
        if (!UpdateProcThreadAttribute(attributes, 0, PROC_THREAD_ATTRIBUTE_HANDLE_LIST,
                child_ends, sizeof(child_ends), NULL, NULL))
            goto cleanup;
        startup.lpAttributeList = attributes;
        startup.StartupInfo.dwFlags = STARTF_USESTDHANDLES;
        startup.StartupInfo.hStdInput = child_ends[0];
        startup.StartupInfo.hStdOutput = child_ends[1];
        startup.StartupInfo.hStdError = child_ends[2];
        launched = CreateProcessW(program, command, NULL, NULL, TRUE,
            EXTENDED_STARTUPINFO_PRESENT | CREATE_NO_WINDOW, NULL, cwd, &startup.StartupInfo, &process);
    }

cleanup:
    if (initialized)
        DeleteProcThreadAttributeList(attributes);
    free(attributes);
    free(cwd);
    free(program);
    free(command);
    if (launched) {
        close_handle(process.hThread);
        child->process = process.hProcess;
        child->input = ends[0][1];
        child->output = ends[1][0];
        child->error = ends[2][0];
        close_handle(ends[0][0]);
        close_handle(ends[1][1]);
        close_handle(ends[2][1]);
        return child;
    }
    for (int i = 0; i < 3; ++i) {
        close_handle(ends[i][0]);
        close_handle(ends[i][1]);
    }
    free(child);
    return NULL;
}

int flighthost_child_read(FlighthostChild *child, int output, unsigned char *bytes, int length)
{
    DWORD size = 0;
    return ReadFile(output ? child->output : child->error, bytes, (DWORD)length, &size, NULL) ? (int)size : -1;
}

int flighthost_child_write(FlighthostChild *child, const unsigned char *bytes, int offset, int length)
{
    DWORD size = 0;
    return WriteFile(child->input, bytes + offset, (DWORD)length, &size, NULL) ? (int)size : -1;
}

void flighthost_child_close_input(FlighthostChild *child)
{
    close_handle(child->input);
    child->input = NULL;
}

int flighthost_child_wait(FlighthostChild *child, int block, unsigned char *code)
{
    DWORD result = WaitForSingleObject(child->process, block ? INFINITE : 0);
    if (result == WAIT_TIMEOUT)
        return 0;
    DWORD status = 0;
    if (result != WAIT_OBJECT_0 || !GetExitCodeProcess(child->process, &status))
        return -1;
    uint32_t value = (uint32_t)status;
    memcpy(code, &value, sizeof(value));
    return 1;
}

int flighthost_child_kill(FlighthostChild *child)
{
    return TerminateProcess(child->process, 1) || WaitForSingleObject(child->process, 0) == WAIT_OBJECT_0;
}

void flighthost_child_free(FlighthostChild *child)
{
    flighthost_child_close_input(child);
    close_handle(child->output);
    close_handle(child->error);
    close_handle(child->process);
    free(child);
}

#else

#include <errno.h>
#include <fcntl.h>
#include <sys/types.h>
#include <sys/wait.h>
#include <unistd.h>

struct FlighthostChild {
    pid_t pid;
    int input;
    int output;
    int error;
};

enum Pipe { CHILD_STDIN, CHILD_STDOUT, CHILD_STDERR, CHILD_LAUNCH_ERROR, CHILD_PIPE_COUNT };

static void close_end(int *fd)
{
    if (*fd >= 0) {
        close(*fd);
        *fd = -1;
    }
}

static int open_pipe(int ends[2])
{
#ifdef __linux__
    if (pipe2(ends, O_CLOEXEC) != 0)
        return 0;
#else
    if (pipe(ends) != 0)
        return 0;
    if (fcntl(ends[0], F_SETFD, FD_CLOEXEC) < 0 || fcntl(ends[1], F_SETFD, FD_CLOEXEC) < 0)
        return 0;
#endif
    // dup2 below must not overwrite a pipe if one of the parent's stdio FDs was closed.
    for (int i = 0; i < 2; ++i) {
        if (ends[i] >= 3)
            continue;
        int duplicate = fcntl(ends[i], F_DUPFD_CLOEXEC, 3);
        if (duplicate < 0)
            return 0;
        close(ends[i]);
        ends[i] = duplicate;
    }
    return 1;
}

static int read_pipe(int fd, unsigned char *data, int size)
{
    ssize_t count;
    do {
        count = read(fd, data, (size_t)size);
    } while (count < 0 && errno == EINTR);
    return (int)count;
}

static pid_t wait_child(pid_t pid, int *status, int options)
{
    pid_t result;
    do {
        result = waitpid(pid, status, options);
    } while (result < 0 && errno == EINTR);
    return result;
}

static void exec_child(int ends[][2], const char *directory, char **argv)
{
    close_end(&ends[CHILD_LAUNCH_ERROR][0]);
    // Use only async-signal-safe operations after fork in the multithreaded parent.
    if (dup2(ends[CHILD_STDIN][0], STDIN_FILENO) >= 0
        && dup2(ends[CHILD_STDOUT][1], STDOUT_FILENO) >= 0
        && dup2(ends[CHILD_STDERR][1], STDERR_FILENO) >= 0) {
        for (int i = 0; i < CHILD_LAUNCH_ERROR; ++i) {
            close_end(&ends[i][0]);
            close_end(&ends[i][1]);
        }
        if (!directory || chdir(directory) == 0)
            execv(argv[0], argv);
    }
    unsigned char failed = 1;
    ssize_t written;
    do {
        written = write(ends[CHILD_LAUNCH_ERROR][1], &failed, 1);
    } while (written < 0 && errno == EINTR);
    _exit(127);
}

FlighthostChild *flighthost_child_spawn(const unsigned char *executable, const unsigned char *directory,
    const unsigned char *arguments, int count)
{
    FlighthostChild *child = (FlighthostChild *)malloc(sizeof(*child));
    char **argv = (char **)calloc((size_t)count + 2, sizeof(*argv));
    int ends[CHILD_PIPE_COUNT][2] = {{-1, -1}, {-1, -1}, {-1, -1}, {-1, -1}};
    if (!child || !argv)
        goto cleanup;
    argv[0] = (char *)executable;
    for (int i = 0; i < count; ++i) {
        argv[i + 1] = (char *)arguments;
        arguments += strlen((const char *)arguments) + 1;
    }
    for (int i = 0; i < CHILD_PIPE_COUNT; ++i) {
        if (!open_pipe(ends[i]))
            goto cleanup;
    }
    child->pid = fork();
    if (child->pid == 0)
        exec_child(ends, (const char *)directory, argv);
    if (child->pid < 0)
        goto cleanup;

    close_end(&ends[CHILD_STDIN][0]);
    close_end(&ends[CHILD_STDOUT][1]);
    close_end(&ends[CHILD_STDERR][1]);
    close_end(&ends[CHILD_LAUNCH_ERROR][1]);
    unsigned char failed;
    if (read_pipe(ends[CHILD_LAUNCH_ERROR][0], &failed, 1) != 0) {
        kill(child->pid, SIGKILL);
        wait_child(child->pid, NULL, 0);
        goto cleanup;
    }
    close_end(&ends[CHILD_LAUNCH_ERROR][0]);
    child->input = ends[CHILD_STDIN][1];
    child->output = ends[CHILD_STDOUT][0];
    child->error = ends[CHILD_STDERR][0];
    free(argv);
    return child;

cleanup:
    for (int i = 0; i < CHILD_PIPE_COUNT; ++i) {
        close_end(&ends[i][0]);
        close_end(&ends[i][1]);
    }
    free(argv);
    free(child);
    return NULL;
}

int flighthost_child_read(FlighthostChild *child, int output, unsigned char *bytes, int length)
{
    return read_pipe(output ? child->output : child->error, bytes, length);
}

static int child_write(FlighthostChild *child, const unsigned char *bytes, int length)
{
    ssize_t count;
    do {
        count = write(child->input, bytes, (size_t)length);
    } while (count < 0 && errno == EINTR);
    return (int)count;
}

void flighthost_child_close_input(FlighthostChild *child)
{
    close_end(&child->input);
}

int flighthost_child_wait(FlighthostChild *child, int block, unsigned char *code)
{
    int status;
    pid_t result = wait_child(child->pid, &status, block ? 0 : WNOHANG);
    if (result <= 0)
        return (int)result;
    int32_t value = WIFEXITED(status) ? WEXITSTATUS(status) : -1;
    memcpy(code, &value, sizeof(value));
    return 1;
}

int flighthost_child_kill(FlighthostChild *child)
{
    return kill(child->pid, SIGKILL) == 0 || errno == ESRCH;
}

void flighthost_child_free(FlighthostChild *child)
{
    flighthost_child_close_input(child);
    close_end(&child->output);
    close_end(&child->error);
    free(child);
}

#endif

#ifdef OPENFL_HASHLINK
#define HL_NAME(name) flighthost_process_##name
#include <hl.h>

#define CHILD _ABSTRACT(flighthost_child)

HL_PRIM FlighthostChild *HL_NAME(spawn)(vbyte *executable, vbyte *directory, vbyte *arguments, int count)
{
    return flighthost_child_spawn(executable, directory, arguments, count);
}
DEFINE_PRIM(CHILD, spawn, _BYTES _BYTES _BYTES _I32);

HL_PRIM int HL_NAME(read)(FlighthostChild *child, int output, vbyte *bytes, int length)
{
    return flighthost_child_read(child, output, bytes, length);
}
DEFINE_PRIM(_I32, read, CHILD _I32 _BYTES _I32);

HL_PRIM int HL_NAME(write)(FlighthostChild *child, vbyte *bytes, int offset, int length)
{
    return flighthost_child_write(child, bytes, offset, length);
}
DEFINE_PRIM(_I32, write, CHILD _BYTES _I32 _I32);

HL_PRIM void HL_NAME(close_input)(FlighthostChild *child) { flighthost_child_close_input(child); }
DEFINE_PRIM(_VOID, close_input, CHILD);

#ifdef OPENFL_FLIGHT_PROCESS
HL_PRIM int HL_NAME(wait)(FlighthostChild *child, vbyte *code) { return flighthost_child_wait(child, code); }
DEFINE_PRIM(_I32, wait, CHILD _BYTES);
#else
HL_PRIM int HL_NAME(wait)(FlighthostChild *child, int block, vbyte *code) { return flighthost_child_wait(child, block, code); }
DEFINE_PRIM(_I32, wait, CHILD _I32 _BYTES);
#endif

HL_PRIM int HL_NAME(kill)(FlighthostChild *child) { return flighthost_child_kill(child); }
DEFINE_PRIM(_I32, kill, CHILD);

HL_PRIM void HL_NAME(free)(FlighthostChild *child) { flighthost_child_free(child); }
DEFINE_PRIM(_VOID, free, CHILD);
#endif
