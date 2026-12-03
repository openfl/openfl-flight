#include "openfl_stage3d.h"

#include <stddef.h>
#include <stdint.h>
#include <string.h>

#ifdef OPENFL_HASHLINK
#define HL_NAME(name) openfl_stage3d_##name
#include <hl.h>
#endif

#ifdef _WIN32
#include <windows.h>
#define GL_CALL WINAPI
#else
#include <dlfcn.h>
#define GL_CALL
#endif

typedef void (GL_CALL *GlProc)(void);

#ifdef _WIN32
static GlProc find_gl(const char *name)
{
    static HMODULE library;
    if (!library)
        library = LoadLibraryW(L"opengl32.dll");
    if (!library)
        return NULL;

    typedef PROC (WINAPI *GetProc)(LPCSTR);
    GetProc get_proc = (GetProc)GetProcAddress(library, "wglGetProcAddress");
    PROC address = get_proc ? get_proc(name) : NULL;
    if (!address || (intptr_t)address == 1 || (intptr_t)address == 2 || (intptr_t)address == 3 || (intptr_t)address == -1)
        address = GetProcAddress(library, name);
    return (GlProc)address;
}
#else
static GlProc find_gl(const char *name)
{
    static void *library;
#ifdef __APPLE__
    if (!library)
        library = dlopen("/System/Library/Frameworks/OpenGL.framework/OpenGL", RTLD_LAZY | RTLD_LOCAL);
#else
    if (!library)
        library = dlopen("libGL.so.1", RTLD_LAZY | RTLD_LOCAL);
#endif
    if (!library)
        return NULL;

#ifndef __APPLE__
    typedef GlProc (*GetProc)(const unsigned char *);
    GetProc get_proc = (GetProc)dlsym(library, "glXGetProcAddressARB");
    GlProc address = get_proc ? get_proc((const unsigned char *)name) : NULL;
    if (address)
        return address;
#endif
    return (GlProc)dlsym(library, name);
}
#endif

#define GL_VALUE(result, name, glResult, gl, parameters, types, arguments, hlResult, hlArgs) \
    static glResult (GL_CALL *gl) types;
#define GL_VOID(name, gl, parameters, types, arguments, hlArgs) static void (GL_CALL *gl) types;
#define GL_OBJECT(name, create, destroy) \
    static void (GL_CALL *create)(int, unsigned int *); \
    static void (GL_CALL *destroy)(int, const unsigned int *);
#define GL_PARAMETER(name, gl) static void (GL_CALL *gl)(unsigned int, unsigned int, int *);
#define GL_LOG(name, gl) static void (GL_CALL *gl)(unsigned int, int, int *, char *);
#include "commands.h"
#undef GL_VALUE
#undef GL_VOID
#undef GL_OBJECT
#undef GL_PARAMETER
#undef GL_LOG

static void (GL_CALL *glGetIntegerv)(unsigned int, int *);
static void (GL_CALL *glShaderSource)(unsigned int, int, const char *const *, const int *);

bool openfl_stage3d_load(void)
{
#define LOAD_GL(gl) if (!(gl = (void *)find_gl(#gl))) return false;
#define GL_VALUE(result, name, glResult, gl, parameters, types, arguments, hlResult, hlArgs) LOAD_GL(gl)
#define GL_VOID(name, gl, parameters, types, arguments, hlArgs) LOAD_GL(gl)
#define GL_OBJECT(name, create, destroy) LOAD_GL(create) LOAD_GL(destroy)
#define GL_PARAMETER(name, gl) LOAD_GL(gl)
#define GL_LOG(name, gl) LOAD_GL(gl)
#include "commands.h"
    LOAD_GL(glShaderSource)
    LOAD_GL(glGetIntegerv)
#undef GL_VALUE
#undef GL_VOID
#undef GL_OBJECT
#undef GL_PARAMETER
#undef GL_LOG
#undef LOAD_GL
    return true;
}

int openfl_stage3d_getInteger(int parameter)
{
    /* glGetIntegerv can also write vectors or variable-length arrays. */
    switch (parameter) {
    case 0x8894: /* ARRAY_BUFFER_BINDING */
    case 0x85B5: /* VERTEX_ARRAY_BINDING */
    case 0x8CA6: /* DRAW_FRAMEBUFFER_BINDING */
    case 0x8CA7: /* RENDERBUFFER_BINDING */
    case 0x8CAA: /* READ_FRAMEBUFFER_BINDING */
    case 0x8D57: /* MAX_SAMPLES */
        break;
    default:
        return 0;
    }
    int value = 0;
    glGetIntegerv(parameter, &value);
    return value;
}

void openfl_stage3d_getViewport(unsigned char *out)
{
    int viewport[4] = {0};
    glGetIntegerv(0x0BA2, viewport);
    memcpy(out, viewport, sizeof viewport);
}

void openfl_stage3d_shaderSource(int shader, const unsigned char *source, int length)
{
    const char *text = (const char *)source;
    glShaderSource(shader, 1, &text, &length);
}

#define GL_VALUE(result, name, glResult, gl, parameters, types, arguments, hlResult, hlArgs) \
    result openfl_stage3d_##name parameters { return (result)gl arguments; }
#define GL_VOID(name, gl, parameters, types, arguments, hlArgs) \
    void openfl_stage3d_##name parameters { gl arguments; }
#define GL_OBJECT(name, create, destroy) \
    int openfl_stage3d_create_##name(void) { unsigned int object = 0; create(1, &object); return (int)object; } \
    void openfl_stage3d_delete_##name(int object) { unsigned int id = (unsigned int)object; destroy(1, &id); }
#define GL_PARAMETER(name, gl) \
    int openfl_stage3d_get_##name##_parameter(int object, int parameter) { int value = 0; gl(object, parameter, &value); return value; }
#define GL_LOG(name, gl) \
    int openfl_stage3d_get_##name##_log(int object, unsigned char *buffer, int capacity) \
    { int length = 0; gl(object, capacity, &length, (char *)buffer); return length; }
#include "commands.h"
#undef GL_VALUE
#undef GL_VOID
#undef GL_OBJECT
#undef GL_PARAMETER
#undef GL_LOG

#ifdef OPENFL_HASHLINK
DEFINE_PRIM(_BOOL, load, _NO_ARG);
DEFINE_PRIM(_I32, getInteger, _I32);
DEFINE_PRIM(_VOID, getViewport, _BYTES);
DEFINE_PRIM(_VOID, shaderSource, _I32 _BYTES _I32);
#define GL_VALUE(result, name, glResult, gl, parameters, types, arguments, hlResult, hlArgs) \
    DEFINE_PRIM(hlResult, name, hlArgs);
#define GL_VOID(name, gl, parameters, types, arguments, hlArgs) DEFINE_PRIM(_VOID, name, hlArgs);
#define GL_OBJECT(name, create, destroy) \
    DEFINE_PRIM(_I32, create_##name, _NO_ARG); \
    DEFINE_PRIM(_VOID, delete_##name, _I32);
#define GL_PARAMETER(name, gl) DEFINE_PRIM(_I32, get_##name##_parameter, _I32 _I32);
#define GL_LOG(name, gl) DEFINE_PRIM(_I32, get_##name##_log, _I32 _BYTES _I32);
#include "commands.h"
#undef GL_VALUE
#undef GL_VOID
#undef GL_OBJECT
#undef GL_PARAMETER
#undef GL_LOG
#endif
