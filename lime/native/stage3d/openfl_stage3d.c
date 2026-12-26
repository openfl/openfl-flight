#include "openfl_stage3d.h"

#include <limits.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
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
typedef GlProc (*SdlGetProc)(const char *);
typedef void *(*SdlGetCurrentContext)(void);

#ifdef _WIN32
typedef GlProc (WINAPI *EglGetProc)(const char *);
typedef void *(WINAPI *EglGetCurrentContext)(void);

static SdlGetProc current_sdl_resolver(void)
{
    HMODULE module = GetModuleHandleW(L"SDL3.dll");
    if (!module)
        module = GetModuleHandleW(NULL);
    if (!module)
        return NULL;

    SdlGetProc get_proc = (SdlGetProc)GetProcAddress(module, "SDL_GL_GetProcAddress");
    SdlGetCurrentContext get_context = (SdlGetCurrentContext)GetProcAddress(module, "SDL_GL_GetCurrentContext");
    return get_proc && get_context && get_context() ? get_proc : NULL;
}

static GlProc find_platform_gl(const char *name)
{
    HMODULE egl = GetModuleHandleW(L"libEGL.dll");
    if (egl) {
        EglGetCurrentContext current = (EglGetCurrentContext)GetProcAddress(egl, "eglGetCurrentContext");
        if (current && current()) {
            EglGetProc get_proc = (EglGetProc)GetProcAddress(egl, "eglGetProcAddress");
            return get_proc ? get_proc(name) : NULL;
        }
    }

    static HMODULE library;
    if (!library)
        library = LoadLibraryW(L"opengl32.dll");
    if (!library)
        return NULL;

    typedef PROC (WINAPI *WglGetProc)(LPCSTR);
    WglGetProc get_proc = (WglGetProc)GetProcAddress(library, "wglGetProcAddress");
    PROC address = get_proc ? get_proc(name) : NULL;
    if (!address || (intptr_t)address == 1 || (intptr_t)address == 2 || (intptr_t)address == 3 || (intptr_t)address == -1)
        address = GetProcAddress(library, name);
    return (GlProc)address;
}
#else
static SdlGetProc sdl_resolver_from(void *module)
{
    SdlGetProc get_proc = (SdlGetProc)dlsym(module, "SDL_GL_GetProcAddress");
    SdlGetCurrentContext get_context = (SdlGetCurrentContext)dlsym(module, "SDL_GL_GetCurrentContext");
    return get_proc && get_context && get_context() ? get_proc : NULL;
}

static SdlGetProc current_sdl_resolver(void)
{
    /* Try the loaded SDL too, in case the host imported it with local scope. */
    SdlGetProc get_proc = sdl_resolver_from(RTLD_DEFAULT);
    if (get_proc)
        return get_proc;

#ifdef __APPLE__
    const char *library = "libSDL3.0.dylib";
#else
    const char *library = "libSDL3.so.0";
#endif
    void *module = dlopen(library, RTLD_LAZY | RTLD_LOCAL | RTLD_NOLOAD);
    if (!module)
        return NULL;

    get_proc = sdl_resolver_from(module);
    dlclose(module);
    return get_proc;
}

#ifndef __APPLE__
typedef GlProc (*EglGetProc)(const char *);
typedef void *(*EglGetCurrentContext)(void);
typedef GlProc (*GlxGetProc)(const unsigned char *);

static EglGetProc current_egl_resolver(void)
{
    static void *library;
    if (!library)
        library = dlopen("libEGL.so.1", RTLD_LAZY | RTLD_LOCAL);
    if (!library)
        return NULL;

    EglGetCurrentContext current = (EglGetCurrentContext)dlsym(library, "eglGetCurrentContext");
    return current && current() ? (EglGetProc)dlsym(library, "eglGetProcAddress") : NULL;
}
#endif

static GlProc find_platform_gl(const char *name)
{
    static void *library;
#ifdef __APPLE__
    if (!library)
        library = dlopen("/System/Library/Frameworks/OpenGL.framework/OpenGL", RTLD_LAZY | RTLD_LOCAL);
#else
    EglGetProc egl = current_egl_resolver();
    if (egl)
        return egl(name);

    if (!library)
        library = dlopen("libGL.so.1", RTLD_LAZY | RTLD_LOCAL);
#endif
    if (!library)
        return NULL;

#ifndef __APPLE__
    GlxGetProc get_proc = (GlxGetProc)dlsym(library, "glXGetProcAddressARB");
    GlProc address = get_proc ? get_proc((const unsigned char *)name) : NULL;
    if (address)
        return address;
#endif
    return (GlProc)dlsym(library, name);
}
#endif

static GlProc find_gl(SdlGetProc sdl, const char *name)
{
    /* The pinned desktop package can link SDL with hidden visibility. Only
       use a platform loader when that SDL instance has no public resolver. */
    return sdl ? sdl(name) : find_platform_gl(name);
}

#define GL_VALUE(result, name, glResult, gl, parameters, types, arguments, hlResult, hlArgs) \
    static glResult (GL_CALL *gl) types;
#define GL_VOID(name, gl, parameters, types, arguments, hlArgs) static void (GL_CALL *gl) types;
#define GL_OBJECT(name, create, destroy) \
    static void (GL_CALL *create)(int, unsigned int *); \
    static void (GL_CALL *destroy)(int, const unsigned int *);
#define GL_LOOKUP_TEXTURE_PARAMETER(name, gl, result, scalar, hlResult) static void (GL_CALL *gl)(unsigned int, unsigned int, scalar *);
#define GL_PARAMETER(name, gl) static void (GL_CALL *gl)(unsigned int, unsigned int, int *);
#define GL_LOG(name, gl) static void (GL_CALL *gl)(unsigned int, int, int *, char *);
#include "commands.h"
#undef GL_VALUE
#undef GL_VOID
#undef GL_OBJECT
#undef GL_LOOKUP_TEXTURE_PARAMETER
#undef GL_PARAMETER
#undef GL_LOG

static void (GL_CALL *glGetIntegerv)(unsigned int, int *);
static void (GL_CALL *glGetBooleanv)(unsigned int, unsigned char *);
static void (GL_CALL *glGetInteger64v)(unsigned int, int64_t *);
static void (GL_CALL *glGetIntegeri_v)(unsigned int, unsigned int, int *);
static void (GL_CALL *glGetInteger64i_v)(unsigned int, unsigned int, int64_t *);
static void (GL_CALL *glGetFloatv)(unsigned int, float *);
static const unsigned char *(GL_CALL *glGetString)(unsigned int);
static const unsigned char *(GL_CALL *glGetStringi)(unsigned int, unsigned int);
static void (GL_CALL *glGetActiveUniform)(unsigned int, unsigned int, int, int *, int *, unsigned int *, char *);
static void (GL_CALL *glGetActiveAttrib)(unsigned int, unsigned int, int, int *, int *, unsigned int *, char *);
static void (GL_CALL *glGetAttachedShaders)(unsigned int, int, int *, unsigned int *);
static void (GL_CALL *glGetQueryiv)(unsigned int, unsigned int, int *);
static void (GL_CALL *glGetQueryObjectuiv)(unsigned int, unsigned int, unsigned int *);
static void (GL_CALL *glGetFramebufferAttachmentParameteriv)(unsigned int, unsigned int, unsigned int, int *);
static void (GL_CALL *glGetRenderbufferParameteriv)(unsigned int, unsigned int, int *);
static void (GL_CALL *glTexStorage2D)(unsigned int, int, unsigned int, int, int);
static void (GL_CALL *glTexStorage3D)(unsigned int, int, unsigned int, int, int, int);
static void (GL_CALL *glClearDepth)(double);
static void (GL_CALL *glClearDepthf)(float);
static void (GL_CALL *glDepthRange)(double, double);
static void (GL_CALL *glDepthRangef)(float, float);
static void (GL_CALL *glGenTransformFeedbacks)(int, unsigned int *);
static void (GL_CALL *glDeleteTransformFeedbacks)(int, const unsigned int *);
static unsigned char (GL_CALL *glIsTransformFeedback)(unsigned int);
static void (GL_CALL *glBindTransformFeedback)(unsigned int, unsigned int);
static void (GL_CALL *glPauseTransformFeedback)(void);
static void (GL_CALL *glResumeTransformFeedback)(void);
static void (GL_CALL *glTransformFeedbackVaryings)(unsigned int, int, const char *const *, unsigned int);
static void (GL_CALL *glGetTransformFeedbackVarying)(unsigned int, unsigned int, int, int *, int *, unsigned int *, char *);
static void (GL_CALL *glGetProgramBinary)(unsigned int, int, int *, unsigned int *, void *);
static void (GL_CALL *glProgramBinary)(unsigned int, unsigned int, const void *, int);
static void (GL_CALL *glProgramParameteri)(unsigned int, unsigned int, int);
static void (GL_CALL *glShaderBinary)(int, const unsigned int *, unsigned int, const void *, int);
static void (GL_CALL *glGetUniformfv)(unsigned int, int, float *);
static void (GL_CALL *glGetUniformiv)(unsigned int, int, int *);
static void (GL_CALL *glGetUniformuiv)(unsigned int, int, unsigned int *);
static void (GL_CALL *glGetUniformIndices)(unsigned int, int, const char *const *, unsigned int *);
static void (GL_CALL *glGetActiveUniformsiv)(unsigned int, int, const unsigned int *, unsigned int, int *);
static void (GL_CALL *glGetActiveUniformBlockiv)(unsigned int, unsigned int, unsigned int, int *);
static void (GL_CALL *glGetActiveUniformBlockName)(unsigned int, unsigned int, int, int *, char *);
static void (GL_CALL *glInvalidateFramebuffer)(unsigned int, int, const unsigned int *);
static void (GL_CALL *glInvalidateSubFramebuffer)(unsigned int, int, const unsigned int *, int, int, int, int);
static void (GL_CALL *glCompressedTexImage3D)(unsigned int, int, unsigned int, int, int, int, int, int, const void *);
static void (GL_CALL *glCompressedTexSubImage2D)(unsigned int, int, int, int, int, int, unsigned int, int, const void *);
static void (GL_CALL *glCompressedTexSubImage3D)(unsigned int, int, int, int, int, int, int, int, unsigned int, int, const void *);
static void (GL_CALL *glGetInternalformativ)(unsigned int, unsigned int, unsigned int, int, int *);
static void (GL_CALL *glGetSynciv)(void *, unsigned int, int, int *, int *);
static void (GL_CALL *glGetShaderPrecisionFormat)(unsigned int, unsigned int, int *, int *);
static void (GL_CALL *glReleaseShaderCompiler)(void);
static void (GL_CALL *glShaderSource)(unsigned int, int, const char *const *, const int *);
static void (GL_CALL *glGetBufferParameteri64v)(unsigned int, unsigned int, int64_t *);
static void (GL_CALL *glGetBufferPointerv)(unsigned int, unsigned int, void **);
static void *(GL_CALL *glMapBufferRange)(unsigned int, ptrdiff_t, ptrdiff_t, unsigned int);
static unsigned char (GL_CALL *glUnmapBuffer)(unsigned int);
static void (GL_CALL *glGetVertexAttribfv)(unsigned int, unsigned int, float *);
static void (GL_CALL *glGetVertexAttribiv)(unsigned int, unsigned int, int *);
static void (GL_CALL *glGetVertexAttribIiv)(unsigned int, unsigned int, int *);
static void (GL_CALL *glGetVertexAttribIuiv)(unsigned int, unsigned int, unsigned int *);
static void (GL_CALL *glGetVertexAttribPointerv)(unsigned int, unsigned int, void **);
static void (GL_CALL *glVertexAttribDivisor)(unsigned int, unsigned int);
/* OpenGL 4.3 vertex attribute binding and desktop polygon mode, which Lime 8.4's context exposes */
static void (GL_CALL *glPolygonMode)(unsigned int, unsigned int);
static void (GL_CALL *glBindVertexBuffer)(unsigned int, unsigned int, intptr_t, int);
static void (GL_CALL *glVertexAttribFormat)(unsigned int, int, unsigned int, unsigned char, unsigned int);
static void (GL_CALL *glVertexAttribIFormat)(unsigned int, int, unsigned int, unsigned int);
static void (GL_CALL *glVertexAttribLFormat)(unsigned int, int, unsigned int, unsigned int);
static void (GL_CALL *glVertexAttribBinding)(unsigned int, unsigned int);
static void (GL_CALL *glVertexBindingDivisor)(unsigned int, unsigned int);
static void (GL_CALL *glPointSize)(float);
static void (GL_CALL *glCopyImageSubData)(unsigned int, unsigned int, int, int, int, int, unsigned int, unsigned int, int, int, int, int, int, int, int);

bool openfl_stage3d_load(void)
{
    SdlGetProc sdl = current_sdl_resolver();
#define LOAD_GL(gl) if (!(gl = (void *)find_gl(sdl, #gl))) return false;
#define GL_VALUE(result, name, glResult, gl, parameters, types, arguments, hlResult, hlArgs) LOAD_GL(gl)
#define GL_VOID(name, gl, parameters, types, arguments, hlArgs) LOAD_GL(gl)
#define GL_OBJECT(name, create, destroy) LOAD_GL(create) LOAD_GL(destroy)
#define GL_LOOKUP_TEXTURE_PARAMETER(name, gl, result, scalar, hlResult) LOAD_GL(gl)
#define GL_PARAMETER(name, gl) LOAD_GL(gl)
#define GL_LOG(name, gl) LOAD_GL(gl)
#include "commands.h"
    glGetShaderPrecisionFormat = (void *)find_gl(sdl, "glGetShaderPrecisionFormat");
    glReleaseShaderCompiler = (void *)find_gl(sdl, "glReleaseShaderCompiler");
    LOAD_GL(glShaderSource)
    LOAD_GL(glGetIntegerv)
    LOAD_GL(glGetVertexAttribfv)
    LOAD_GL(glGetVertexAttribiv)
    LOAD_GL(glGetVertexAttribIiv)
    LOAD_GL(glGetVertexAttribIuiv)
    LOAD_GL(glGetVertexAttribPointerv)
    LOAD_GL(glGetBooleanv)
    LOAD_GL(glGetInteger64v)
    LOAD_GL(glGetIntegeri_v)
    LOAD_GL(glGetInteger64i_v)
    LOAD_GL(glGetFloatv)
    LOAD_GL(glGetString)
    LOAD_GL(glGetStringi)
    LOAD_GL(glGetActiveUniform)
    LOAD_GL(glGetActiveAttrib)
    glGenTransformFeedbacks = (void *)find_gl(sdl, "glGenTransformFeedbacks");
    glDeleteTransformFeedbacks = (void *)find_gl(sdl, "glDeleteTransformFeedbacks");
    glIsTransformFeedback = (void *)find_gl(sdl, "glIsTransformFeedback");
    glBindTransformFeedback = (void *)find_gl(sdl, "glBindTransformFeedback");
    glPauseTransformFeedback = (void *)find_gl(sdl, "glPauseTransformFeedback");
    glResumeTransformFeedback = (void *)find_gl(sdl, "glResumeTransformFeedback");
    LOAD_GL(glTransformFeedbackVaryings)
    LOAD_GL(glGetTransformFeedbackVarying)
    glInvalidateFramebuffer = (void *)find_gl(sdl, "glInvalidateFramebuffer");
    glInvalidateSubFramebuffer = (void *)find_gl(sdl, "glInvalidateSubFramebuffer");
    glGetInternalformativ = (void *)find_gl(sdl, "glGetInternalformativ");
    LOAD_GL(glGetUniformfv)
    LOAD_GL(glGetUniformiv)
    LOAD_GL(glGetUniformuiv)
    LOAD_GL(glCompressedTexImage3D)
    LOAD_GL(glCompressedTexSubImage2D)
    LOAD_GL(glCompressedTexSubImage3D)
    glGetProgramBinary = (void *)find_gl(sdl, "glGetProgramBinary");
    glProgramBinary = (void *)find_gl(sdl, "glProgramBinary");
    glProgramParameteri = (void *)find_gl(sdl, "glProgramParameteri");
    glShaderBinary = (void *)find_gl(sdl, "glShaderBinary");
    LOAD_GL(glGetUniformIndices)
    LOAD_GL(glGetActiveUniformsiv)
    LOAD_GL(glGetActiveUniformBlockiv)
    LOAD_GL(glGetActiveUniformBlockName)
    LOAD_GL(glGetSynciv)
    LOAD_GL(glGetAttachedShaders)
    LOAD_GL(glGetQueryiv)
    LOAD_GL(glGetQueryObjectuiv)
    LOAD_GL(glGetFramebufferAttachmentParameteriv)
    LOAD_GL(glGetRenderbufferParameteriv)
    glTexStorage2D = (void *)find_gl(sdl, "glTexStorage2D");
    if (!glTexStorage2D)
        glTexStorage2D = (void *)find_gl(sdl, "glTexStorage2DEXT");
    glTexStorage3D = (void *)find_gl(sdl, "glTexStorage3D");
    if (!glTexStorage3D)
        glTexStorage3D = (void *)find_gl(sdl, "glTexStorage3DEXT");
    LOAD_GL(glGetBufferParameteri64v)
    LOAD_GL(glGetBufferPointerv)
    LOAD_GL(glMapBufferRange)
    LOAD_GL(glUnmapBuffer)
    glVertexAttribDivisor = (void *)find_gl(sdl, "glVertexAttribDivisor");
    if (!glVertexAttribDivisor)
        glVertexAttribDivisor = (void *)find_gl(sdl, "glVertexAttribDivisorARB");
    glPolygonMode = (void *)find_gl(sdl, "glPolygonMode");
    glBindVertexBuffer = (void *)find_gl(sdl, "glBindVertexBuffer");
    glVertexAttribFormat = (void *)find_gl(sdl, "glVertexAttribFormat");
    glVertexAttribIFormat = (void *)find_gl(sdl, "glVertexAttribIFormat");
    glVertexAttribLFormat = (void *)find_gl(sdl, "glVertexAttribLFormat");
    glVertexAttribBinding = (void *)find_gl(sdl, "glVertexAttribBinding");
    glVertexBindingDivisor = (void *)find_gl(sdl, "glVertexBindingDivisor");
    glPointSize = (void *)find_gl(sdl, "glPointSize");
    glCopyImageSubData = (void *)find_gl(sdl, "glCopyImageSubData");
    const unsigned char *version = glGetString(0x1F02);
    if (!version)
        return false;
    glClearDepth = NULL;
    glClearDepthf = NULL;
    glDepthRange = NULL;
    glDepthRangef = NULL;
    if (strncmp((const char *)version, "OpenGL ES", 9) == 0) {
        LOAD_GL(glClearDepthf)
        LOAD_GL(glDepthRangef)
    } else {
        LOAD_GL(glClearDepth)
        LOAD_GL(glDepthRange)
    }
#undef GL_VALUE
#undef GL_VOID
#undef GL_OBJECT
#undef GL_LOOKUP_TEXTURE_PARAMETER
#undef GL_PARAMETER
#undef GL_LOG
#undef LOAD_GL
    return true;
}

void openfl_stage3d_getBlendColor(unsigned char *out)
{
    float color[4] = {0};
    glGetFloatv(0x8005, color); /* BLEND_COLOR */
    memcpy(out, color, sizeof(color));
}

double openfl_stage3d_getDepthClearValue(void)
{
    float value = 0;
    glGetFloatv(0x0B73, &value); /* DEPTH_CLEAR_VALUE */
    return value;
}

void openfl_stage3d_getDepthRange(unsigned char *out)
{
    float range[2] = {0};
    glGetFloatv(0x0B70, range); /* DEPTH_RANGE */
    memcpy(out, range, sizeof(range));
}

void openfl_stage3d_texImage2DRange(int target, int level, int internalformat, int width, int height, int border,
    int format, int type, const unsigned char *pixels, int offset)
{
    glTexImage2D(target, level, internalformat, width, height, border, format, type, pixels ? pixels : (const void *)(intptr_t)offset);
}

void openfl_stage3d_readPixelsRange(int x, int y, int width, int height, int format, int type, unsigned char *pixels, int offset)
{
    glReadPixels(x, y, width, height, format, type, pixels ? pixels : (void *)(intptr_t)offset);
}

bool openfl_stage3d_texStorage2D(int target, int levels, int format, int width, int height)
{
    if (!glTexStorage2D) return false;
    glTexStorage2D(target, levels, format, width, height);
    return true;
}

bool openfl_stage3d_texStorage3D(int target, int levels, int format, int width, int height, int depth)
{
    if (!glTexStorage3D) return false;
    glTexStorage3D(target, levels, format, width, height, depth);
    return true;
}

int openfl_stage3d_getFramebufferAttachmentParameteri(int target, int attachment, int pname, int value)
{
    glGetFramebufferAttachmentParameteriv(target, attachment, pname, &value);
    return value;
}

int openfl_stage3d_getRenderbufferParameteri(int target, int pname, int value)
{
    glGetRenderbufferParameteriv(target, pname, &value);
    return value;
}

bool openfl_stage3d_vertexAttribDivisor(int index, int divisor)
{
    if (!glVertexAttribDivisor) return false;
    glVertexAttribDivisor(index, divisor);
    return true;
}

/* Each reports whether the context has the entry point; where it does not, the call does nothing, as in Lime */
bool openfl_stage3d_polygonMode(int face, int mode)
{
    if (!glPolygonMode) return false;
    glPolygonMode(face, mode);
    return true;
}

bool openfl_stage3d_bindVertexBuffer(int bindingindex, int buffer, double offset, int stride)
{
    if (!glBindVertexBuffer) return false;
    glBindVertexBuffer(bindingindex, buffer, (intptr_t)offset, stride);
    return true;
}

bool openfl_stage3d_vertexAttribFormat(int attribindex, int size, int type, bool normalized, int relativeoffset)
{
    if (!glVertexAttribFormat) return false;
    glVertexAttribFormat(attribindex, size, type, normalized ? 1 : 0, relativeoffset);
    return true;
}

bool openfl_stage3d_vertexAttribIFormat(int attribindex, int size, int type, int relativeoffset)
{
    if (!glVertexAttribIFormat) return false;
    glVertexAttribIFormat(attribindex, size, type, relativeoffset);
    return true;
}

bool openfl_stage3d_vertexAttribLFormat(int attribindex, int size, int type, int relativeoffset)
{
    if (!glVertexAttribLFormat) return false;
    glVertexAttribLFormat(attribindex, size, type, relativeoffset);
    return true;
}

bool openfl_stage3d_vertexAttribBinding(int attribindex, int bindingindex)
{
    if (!glVertexAttribBinding) return false;
    glVertexAttribBinding(attribindex, bindingindex);
    return true;
}

bool openfl_stage3d_vertexBindingDivisor(int bindingindex, int divisor)
{
    if (!glVertexBindingDivisor) return false;
    glVertexBindingDivisor(bindingindex, divisor);
    return true;
}

bool openfl_stage3d_pointSize(double size)
{
    if (!glPointSize) return false;
    glPointSize((float)size);
    return true;
}

/* The fifteen arguments of glCopyImageSubData, in its order, packed so each binding takes one buffer */
bool openfl_stage3d_copyImageSubData(const unsigned char *packed)
{
    int args[15];
    if (!glCopyImageSubData || !packed) return false;
    memcpy(args, packed, sizeof(args));
    glCopyImageSubData(args[0], args[1], args[2], args[3], args[4], args[5], args[6], args[7], args[8], args[9], args[10], args[11],
        args[12], args[13], args[14]);
    return true;
}

void openfl_stage3d_getVertexAttribValues(int index, int pname, int kind, unsigned char *out)
{
    union { float f32[4]; int i32[4]; unsigned int u32[4]; } values;
    const size_t width = pname == 0x8626 /* CURRENT_VERTEX_ATTRIB */ ? 16 : 4;
    memcpy(&values, out, width);
    switch (kind) {
    case 0: glGetVertexAttribfv((unsigned int)index, (unsigned int)pname, values.f32); break;
    case 1: glGetVertexAttribiv((unsigned int)index, (unsigned int)pname, values.i32); break;
    case 2: glGetVertexAttribIiv((unsigned int)index, (unsigned int)pname, values.i32); break;
    case 3: glGetVertexAttribIuiv((unsigned int)index, (unsigned int)pname, values.u32); break;
    }
    memcpy(out, &values, width);
}

int openfl_stage3d_getVertexAttribOffset(int index, int pname)
{
    void *value = NULL;
    glGetVertexAttribPointerv((unsigned int)index, (unsigned int)pname, &value);
    const uintptr_t offset = (uintptr_t)value;
    return offset <= INT_MAX ? (int)offset : -1;
}

int openfl_stage3d_getStateCount(int parameter, bool indexed)
{
    if (indexed) {
        switch (parameter) {
        case 0x0C23: /* COLOR_WRITEMASK */
        case 0x0BA2: /* VIEWPORT */
        case 0x0C10: /* SCISSOR_BOX */
            return 4;
        case 0x0B70: /* DEPTH_RANGE */
            return 2;
        case 0x8C8F: /* TRANSFORM_FEEDBACK_BUFFER_BINDING */
        case 0x8C84: /* TRANSFORM_FEEDBACK_BUFFER_START */
        case 0x8C85: /* TRANSFORM_FEEDBACK_BUFFER_SIZE */
        case 0x8A28: /* UNIFORM_BUFFER_BINDING */
        case 0x8A29: /* UNIFORM_BUFFER_START */
        case 0x8A2A: /* UNIFORM_BUFFER_SIZE */
        case 0x90D3: /* SHADER_STORAGE_BUFFER_BINDING */
        case 0x90D4: /* SHADER_STORAGE_BUFFER_START */
        case 0x90D5: /* SHADER_STORAGE_BUFFER_SIZE */
        case 0x91BE: /* MAX_COMPUTE_WORK_GROUP_COUNT */
        case 0x91BF: /* MAX_COMPUTE_WORK_GROUP_SIZE */
        case 0x8F4F: /* VERTEX_BINDING_BUFFER */
        case 0x82D6: /* VERTEX_BINDING_DIVISOR */
        case 0x82D7: /* VERTEX_BINDING_OFFSET */
        case 0x82D8: /* VERTEX_BINDING_STRIDE */
            return 1;
        default:
            return -1;
        }
    }

    /* The query can write more than one element for these selectors. */
    if (parameter >= 0x8825 && parameter <= 0x8834) /* DRAW_BUFFER0 .. DRAW_BUFFER15 */
        return 1;
    int count = 0;
    switch (parameter) {
    case 0x846E: /* ALIASED_LINE_WIDTH_RANGE */ return 2;
    case 0x846D: /* ALIASED_POINT_SIZE_RANGE */ return 2;
    case 0x0B12: /* POINT_SIZE_RANGE */ return 2;
    case 0x0B70: /* DEPTH_RANGE */ return 2;
    case 0x0D3A: /* MAX_VIEWPORT_DIMS */ return 2;
    case 0x8005: /* BLEND_COLOR */ return 4;
    case 0x0C22: /* COLOR_CLEAR_VALUE */ return 4;
    case 0x0C23: /* COLOR_WRITEMASK */ return 4;
    case 0x0C10: /* SCISSOR_BOX */ return 4;
    case 0x0BA2: /* VIEWPORT */ return 4;
    case 0x86A3: /* COMPRESSED_TEXTURE_FORMATS */
        glGetIntegerv(0x86A2, &count);
        return count;
    case 0x87FF: /* PROGRAM_BINARY_FORMATS */
        glGetIntegerv(0x87FE, &count);
        return count;
    case 0x8DF8: /* SHADER_BINARY_FORMATS */
        glGetIntegerv(0x8DF9, &count);
        return count;
    case 0x87FE: /* NUM_PROGRAM_BINARY_FORMATS */
    case 0x8DF9: /* NUM_SHADER_BINARY_FORMATS */
    case 0x0B21: /* LINE_WIDTH */
    case 0x0B92: /* STENCIL_FUNC */
    case 0x0B93: /* STENCIL_VALUE_MASK */
    case 0x0B94: /* STENCIL_FAIL */
    case 0x0B95: /* STENCIL_PASS_DEPTH_FAIL */
    case 0x0B96: /* STENCIL_PASS_DEPTH_PASS */
    case 0x0B97: /* STENCIL_REF */
    case 0x0B98: /* STENCIL_WRITEMASK */
    case 0x0D57: /* STENCIL_BITS */
    case 0x8800: /* STENCIL_BACK_FUNC */
    case 0x8801: /* STENCIL_BACK_FAIL */
    case 0x8802: /* STENCIL_BACK_PASS_DEPTH_FAIL */
    case 0x8803: /* STENCIL_BACK_PASS_DEPTH_PASS */
    case 0x8CA3: /* STENCIL_BACK_REF */
    case 0x8CA4: /* STENCIL_BACK_VALUE_MASK */
    case 0x8CA5: /* STENCIL_BACK_WRITEMASK */
    case 0x8009: /* BLEND_EQUATION_RGB */
    case 0x883D: /* BLEND_EQUATION_ALPHA */
    case 0x80C8: /* BLEND_DST_RGB */
    case 0x80C9: /* BLEND_SRC_RGB */
    case 0x80CA: /* BLEND_DST_ALPHA */
    case 0x80CB: /* BLEND_SRC_ALPHA */
    case 0x0CF2: /* UNPACK_ROW_LENGTH */
    case 0x0CF3: /* UNPACK_SKIP_ROWS */
    case 0x0CF4: /* UNPACK_SKIP_PIXELS */
    case 0x806D: /* UNPACK_SKIP_IMAGES */
    case 0x806E: /* UNPACK_IMAGE_HEIGHT */
    case 0x88EF: /* PIXEL_UNPACK_BUFFER_BINDING */
    case 0x0CF5: /* UNPACK_ALIGNMENT */
    case 0x8B8B: /* FRAGMENT_SHADER_DERIVATIVE_HINT */
    case 0x2A00: /* POLYGON_OFFSET_UNITS */
    case 0x8038: /* POLYGON_OFFSET_FACTOR */
    case 0x8E25: /* TRANSFORM_FEEDBACK_BINDING */
    case 0x8C8F: /* TRANSFORM_FEEDBACK_BUFFER_BINDING */
    case 0x8E23: /* TRANSFORM_FEEDBACK_PAUSED */
    case 0x8E24: /* TRANSFORM_FEEDBACK_ACTIVE */
    case 0x80AB: /* SAMPLE_COVERAGE_INVERT */
    case 0x821B: /* MAJOR_VERSION */
    case 0x821C: /* MINOR_VERSION */
    case 0x821E: /* CONTEXT_FLAGS */
    case 0x8256: /* RESET_NOTIFICATION_STRATEGY */
    case 0x0D33: /* MAX_TEXTURE_SIZE */
    case 0x84FF: /* MAX_TEXTURE_MAX_ANISOTROPY_EXT */
    case 0x8069: /* TEXTURE_BINDING_2D */
    case 0x84E0: /* ACTIVE_TEXTURE */
    case 0x8514: /* TEXTURE_BINDING_CUBE_MAP */
    case 0x8869: /* MAX_VERTEX_ATTRIBS */
    case 0x8B8D: /* CURRENT_PROGRAM */
    case 0x8895: /* ELEMENT_ARRAY_BUFFER_BINDING */
    case 0x8894: /* ARRAY_BUFFER_BINDING */
    case 0x0D02: /* PACK_ROW_LENGTH */
    case 0x0D03: /* PACK_SKIP_ROWS */
    case 0x0D04: /* PACK_SKIP_PIXELS */
    case 0x0D05: /* PACK_ALIGNMENT */
    case 0x88ED: /* PIXEL_PACK_BUFFER_BINDING */
    case 0x8919: /* SAMPLER_BINDING */
    case 0x9193: /* QUERY_BUFFER_BINDING */
    case 0x85B5: /* VERTEX_ARRAY_BINDING */
    case 0x8CA6: /* DRAW_FRAMEBUFFER_BINDING */
    case 0x8CA7: /* RENDERBUFFER_BINDING */
    case 0x8CAA: /* READ_FRAMEBUFFER_BINDING */
    case 0x8D57: /* MAX_SAMPLES */
    case 0x821D: /* NUM_EXTENSIONS */
    case 0x0BE2: /* BLEND */
    case 0x0B44: /* CULL_FACE */
    case 0x0B71: /* DEPTH_TEST */
    case 0x0B72: /* DEPTH_WRITEMASK */
    case 0x0BD0: /* DITHER */
    case 0x8037: /* POLYGON_OFFSET_FILL */
    case 0x0C11: /* SCISSOR_TEST */
    case 0x0B90: /* STENCIL_TEST */
    case 0x8C89: /* RASTERIZER_DISCARD */
    case 0x809E: /* SAMPLE_ALPHA_TO_COVERAGE */
    case 0x80A0: /* SAMPLE_COVERAGE */
    case 0x80AA: /* SAMPLE_COVERAGE_VALUE */
    case 0x0D55: /* ALPHA_BITS */
    case 0x0D54: /* BLUE_BITS */
    case 0x0B45: /* CULL_FACE_MODE */
    case 0x0D56: /* DEPTH_BITS */
    case 0x0B74: /* DEPTH_FUNC */
    case 0x0B46: /* FRONT_FACE */
    case 0x8192: /* GENERATE_MIPMAP_HINT */
    case 0x0D53: /* GREEN_BITS */
    case 0x8B9B: /* IMPLEMENTATION_COLOR_READ_FORMAT */
    case 0x8B9A: /* IMPLEMENTATION_COLOR_READ_TYPE */
    case 0x8B4D: /* MAX_COMBINED_TEXTURE_IMAGE_UNITS */
    case 0x851C: /* MAX_CUBE_MAP_TEXTURE_SIZE */
    case 0x8DFD: /* MAX_FRAGMENT_UNIFORM_VECTORS */
    case 0x84E8: /* MAX_RENDERBUFFER_SIZE */
    case 0x8872: /* MAX_TEXTURE_IMAGE_UNITS */
    case 0x8DFC: /* MAX_VARYING_VECTORS */
    case 0x8B4C: /* MAX_VERTEX_TEXTURE_IMAGE_UNITS */
    case 0x8DFB: /* MAX_VERTEX_UNIFORM_VECTORS */
    case 0x0D52: /* RED_BITS */
    case 0x80A8: /* SAMPLE_BUFFERS */
    case 0x80A9: /* SAMPLES */
    case 0x0B91: /* STENCIL_CLEAR_VALUE */
    case 0x0D50: /* SUBPIXEL_BITS */
    case 0x0B73: /* DEPTH_CLEAR_VALUE */
    case 0x86A2: /* NUM_COMPRESSED_TEXTURE_FORMATS */
    case 0x8073: /* MAX_3D_TEXTURE_SIZE */
    case 0x88FF: /* MAX_ARRAY_TEXTURE_LAYERS */
    case 0x8CDF: /* MAX_COLOR_ATTACHMENTS */
    case 0x8824: /* MAX_DRAW_BUFFERS */
    case 0x80E9: /* MAX_ELEMENTS_INDICES */
    case 0x80E8: /* MAX_ELEMENTS_VERTICES */
    case 0x8D6B: /* MAX_ELEMENT_INDEX */
    case 0x8B4A: /* MAX_VERTEX_UNIFORM_COMPONENTS */
    case 0x8B49: /* MAX_FRAGMENT_UNIFORM_COMPONENTS */
    case 0x9122: /* MAX_VERTEX_OUTPUT_COMPONENTS */
    case 0x9125: /* MAX_FRAGMENT_INPUT_COMPONENTS */
    case 0x8B4B: /* MAX_VARYING_COMPONENTS */
    case 0x8C8A: /* MAX_TRANSFORM_FEEDBACK_INTERLEAVED_COMPONENTS */
    case 0x8C8B: /* MAX_TRANSFORM_FEEDBACK_SEPARATE_ATTRIBS */
    case 0x8C80: /* MAX_TRANSFORM_FEEDBACK_SEPARATE_COMPONENTS */
    case 0x8A2E: /* MAX_COMBINED_UNIFORM_BLOCKS */
    case 0x8A31: /* MAX_COMBINED_VERTEX_UNIFORM_COMPONENTS */
    case 0x8A33: /* MAX_COMBINED_FRAGMENT_UNIFORM_COMPONENTS */
    case 0x8A2D: /* MAX_FRAGMENT_UNIFORM_BLOCKS */
    case 0x8A2B: /* MAX_VERTEX_UNIFORM_BLOCKS */
    case 0x8A2F: /* MAX_UNIFORM_BUFFER_BINDINGS */
    case 0x8A30: /* MAX_UNIFORM_BLOCK_SIZE */
    case 0x8A34: /* UNIFORM_BUFFER_OFFSET_ALIGNMENT */
    case 0x9111: /* MAX_SERVER_WAIT_TIMEOUT */
    case 0x8904: /* MIN_PROGRAM_TEXEL_OFFSET */
    case 0x8905: /* MAX_PROGRAM_TEXEL_OFFSET */
    case 0x806A: /* TEXTURE_BINDING_3D */
    case 0x8C1D: /* TEXTURE_BINDING_2D_ARRAY */
    case 0x8A28: /* UNIFORM_BUFFER_BINDING */
    case 0x8F36: /* COPY_READ_BUFFER_BINDING */
    case 0x8F37: /* COPY_WRITE_BUFFER_BINDING */
    case 0x0C02: /* READ_BUFFER */
    case 0x84FD: /* MAX_TEXTURE_LOD_BIAS */
    case 0x0B11: /* POINT_SIZE */
    case 0x0B13: /* POINT_SIZE_GRANULARITY */
    case 0x8D6A: /* MAX_VERTEX_ATTRIB_BINDINGS */
    case 0x82D9: /* MAX_VERTEX_ATTRIB_RELATIVE_OFFSET */
    case 0x82DA: /* MAX_VERTEX_ATTRIB_STRIDE */
        return 1;
    default:
        return -1;
    }
}

int openfl_stage3d_getInteger(int parameter)
{
    int value = 0;
    if (openfl_stage3d_getStateCount(parameter, false) == 1)
        glGetIntegerv((unsigned int)parameter, &value);
    return value;
}

enum StateKind {
    STATE_BOOLEAN, STATE_FLOAT, STATE_INTEGER, STATE_INTEGER64, STATE_INDEXED_INTEGER, STATE_INDEXED_INTEGER64
};

bool openfl_stage3d_readState(int parameter, int index, int kind, unsigned char *out, int capacity)
{
    if (kind < STATE_BOOLEAN || kind > STATE_INDEXED_INTEGER64 || capacity < 0)
        return false;
    const bool indexed = kind == STATE_INDEXED_INTEGER || kind == STATE_INDEXED_INTEGER64;
    const int count = openfl_stage3d_getStateCount(parameter, indexed);
    const size_t width = kind == STATE_BOOLEAN ? 1 : kind == STATE_INTEGER64 || kind == STATE_INDEXED_INTEGER64 ? 8 : 4;
    if (count < 0 || (size_t)count > (size_t)capacity / width || (count && !out))
        return false;
    if (!count)
        return true;

    union { unsigned char boolean[16]; float f32[16]; int i32[16]; int64_t i64[16]; } scratch;
    const size_t length = width * (size_t)count;
    void *values = length <= sizeof(scratch) ? &scratch : malloc(length);
    if (!values)
        return false;
    memcpy(values, out, length);
    switch (kind) {
    case STATE_BOOLEAN: glGetBooleanv((unsigned int)parameter, values); break;
    case STATE_FLOAT: glGetFloatv((unsigned int)parameter, values); break;
    case STATE_INTEGER: glGetIntegerv((unsigned int)parameter, values); break;
    case STATE_INTEGER64: glGetInteger64v((unsigned int)parameter, values); break;
    case STATE_INDEXED_INTEGER: glGetIntegeri_v((unsigned int)parameter, (unsigned int)index, values); break;
    case STATE_INDEXED_INTEGER64: glGetInteger64i_v((unsigned int)parameter, (unsigned int)index, values); break;
    }
    memcpy(out, values, length);
    if (values != &scratch)
        free(values);
    return true;
}

void openfl_stage3d_getViewport(unsigned char *out)
{
    int viewport[4] = {0};
    glGetIntegerv(0x0BA2, viewport);
    memcpy(out, viewport, sizeof viewport);
}

void openfl_stage3d_getMaxViewportDimensions(unsigned char *out)
{
    int dimensions[2] = {0};
    glGetIntegerv(0x0D3A, dimensions);
    memcpy(out, dimensions, sizeof dimensions);
}

static int copy_gl_string(const unsigned char *value, unsigned char *out, int capacity)
{
    if (!value)
        return out ? 0 : -1;
    size_t length = strlen((const char *)value);
    if (!out)
        return (int)length;
    if (capacity <= 0)
        return 0;
    if (length > (size_t)capacity)
        length = (size_t)capacity;
    memcpy(out, value, length);
    return (int)length;
}

int openfl_stage3d_getString(int parameter, unsigned char *out, int capacity)
{
    return copy_gl_string(glGetString(parameter), out, capacity);
}

int openfl_stage3d_getStringi(int parameter, int index, unsigned char *out, int capacity)
{
    return copy_gl_string(glGetStringi((unsigned int)parameter, (unsigned int)index), out, capacity);
}

int openfl_stage3d_getExtensionName(int index, unsigned char *out, int capacity)
{
    return copy_gl_string(glGetStringi(0x1F03, (unsigned int)index), out, capacity);
}

int openfl_stage3d_bufferBinding(int target)
{
    unsigned int pname;
    switch (target) {
    case 0x8892: pname = 0x8894; break; /* ARRAY_BUFFER */
    case 0x8893: pname = 0x8895; break; /* ELEMENT_ARRAY_BUFFER */
    case 0x88EB: pname = 0x88ED; break; /* PIXEL_PACK_BUFFER */
    case 0x88EC: pname = 0x88EF; break; /* PIXEL_UNPACK_BUFFER */
    case 0x8A11: pname = 0x8A28; break; /* UNIFORM_BUFFER */
    case 0x8C8E: pname = 0x8C8F; break; /* TRANSFORM_FEEDBACK_BUFFER */
    case 0x8C2A: pname = 0x8C2A; break; /* TEXTURE_BUFFER */
    case 0x8F36: pname = 0x8F36; break; /* COPY_READ_BUFFER */
    case 0x8F37: pname = 0x8F37; break; /* COPY_WRITE_BUFFER */
    case 0x8F3F: pname = 0x8F43; break; /* DRAW_INDIRECT_BUFFER */
    case 0x90EE: pname = 0x90EF; break; /* DISPATCH_INDIRECT_BUFFER */
    case 0x90D2: pname = 0x90D3; break; /* SHADER_STORAGE_BUFFER */
    case 0x9192: pname = 0x9193; break; /* QUERY_BUFFER */
    case 0x92C0: pname = 0x92C1; break; /* ATOMIC_COUNTER_BUFFER */
    case 0x80EE: pname = 0x80EF; break; /* PARAMETER_BUFFER */
    default: return 0;
    }
    int binding = 0;
    glGetIntegerv(pname, &binding);
    return binding;
}

unsigned char *openfl_stage3d_mapBufferRange(int target, int offset, int length, int access)
{
    return glMapBufferRange((unsigned int)target, offset, length, (unsigned int)access);
}

bool openfl_stage3d_unmapBuffer(int target)
{
    return glUnmapBuffer((unsigned int)target);
}

unsigned char *openfl_stage3d_getBufferPointerv(int target, int pname)
{
    void *address = NULL;
    glGetBufferPointerv((unsigned int)target, (unsigned int)pname, &address);
    return address;
}

void openfl_stage3d_getBufferParameteriv(int target, int pname, unsigned char *out)
{
    int value;
    memcpy(&value, out, sizeof(value));
    glGetBufferParameteriv((unsigned int)target, (unsigned int)pname, &value);
    memcpy(out, &value, sizeof(value));
}

void openfl_stage3d_getBufferParameteri64v(int target, int pname, unsigned char *out)
{
    int64_t value;
    memcpy(&value, out, sizeof(value));
    glGetBufferParameteri64v((unsigned int)target, (unsigned int)pname, &value);
    memcpy(out, &value, sizeof(value));
}

void openfl_stage3d_getBufferSubData(int target, int offset, int length, unsigned char *out)
{
    if (!out || offset < 0 || length <= 0) return;
    const void *data = glMapBufferRange(target, offset, length, 0x0001 /* GL_MAP_READ_BIT */);
    if (!data) return;
    memcpy(out, data, (size_t)length);
    glUnmapBuffer(target);
}

int openfl_stage3d_getAttachedShaders(int program, int capacity, unsigned char *out)
{
    int count = 0;
    glGetAttachedShaders((unsigned int)program, capacity, &count, (unsigned int *)out);
    return count;
}

bool openfl_stage3d_hasExtension(const unsigned char *name)
{
    int count = 0;
    glGetIntegerv(0x821D, &count);
    for (int i = 0; i < count; ++i) {
        const unsigned char *extension = glGetStringi(0x1F03, (unsigned int)i);
        if (extension && strcmp((const char *)extension, (const char *)name) == 0)
            return true;
    }
    return false;
}

int openfl_stage3d_getActiveInfo(bool uniform, int program, int index, unsigned char *typeAndSize, unsigned char *name, int capacity)
{
    int length = 0;
    int size = 0;
    unsigned int type = 0;
    if (uniform)
        glGetActiveUniform(program, index, capacity, &length, &size, &type, (char *)name);
    else
        glGetActiveAttrib(program, index, capacity, &length, &size, &type, (char *)name);
    const int info[] = {(int)type, size};
    memcpy(typeAndSize, info, sizeof info);
    return length;
}

void openfl_stage3d_clearDepth(double depth)
{
    if (glClearDepthf)
        glClearDepthf((float)depth);
    else
        glClearDepth(depth);
}

void openfl_stage3d_depthRange(double zNear, double zFar)
{
    if (glDepthRangef)
        glDepthRangef((float)zNear, (float)zFar);
    else
        glDepthRange(zNear, zFar);
}

void openfl_stage3d_getSamplerParameterfv(int sampler, int pname, unsigned char *out)
{
    float values[4] = {0};
    glGetSamplerParameterfv(sampler, pname, values);
    memcpy(out, values, (pname == 0x1004 /* TEXTURE_BORDER_COLOR */ ? 4 : 1) * sizeof(values[0]));
}

void openfl_stage3d_getSamplerParameteriv(int sampler, int pname, unsigned char *out)
{
    int values[4] = {0};
    glGetSamplerParameteriv(sampler, pname, values);
    memcpy(out, values, (pname == 0x1004 /* TEXTURE_BORDER_COLOR */ ? 4 : 1) * sizeof(values[0]));
}

int openfl_stage3d_getQueryi(int target, int pname, int value)
{
    glGetQueryiv(target, pname, &value);
    return value;
}

int openfl_stage3d_getQueryObjectui(int query, int pname, int value, bool query_buffer_supported)
{
    /* A bound GL_QUERY_BUFFER interprets the output pointer as a byte offset. */
    const unsigned int query_buffer = 0x9192;
    int binding = 0;
    if (query_buffer_supported)
        glGetIntegerv(0x9193, &binding); /* GL_QUERY_BUFFER_BINDING */
    if (binding)
        glBindBuffer(query_buffer, 0);
    unsigned int result = (unsigned int)value;
    glGetQueryObjectuiv(query, pname, &result);
    if (binding)
        glBindBuffer(query_buffer, (unsigned int)binding);
    return (int)result;
}

int openfl_stage3d_createTransformFeedback(void)
{
    unsigned int id = 0;
    if (glGenTransformFeedbacks)
        glGenTransformFeedbacks(1, &id);
    return (int)id;
}

void openfl_stage3d_deleteTransformFeedback(int id)
{
    const unsigned int name = (unsigned int)id;
    if (glDeleteTransformFeedbacks)
        glDeleteTransformFeedbacks(1, &name);
}

bool openfl_stage3d_isTransformFeedback(int id)
{
    return glIsTransformFeedback && glIsTransformFeedback((unsigned int)id);
}

bool openfl_stage3d_bindTransformFeedback(int target, int id)
{
    if (!glBindTransformFeedback)
        return false;
    glBindTransformFeedback((unsigned int)target, (unsigned int)id);
    return true;
}

bool openfl_stage3d_pauseTransformFeedback(void)
{
    if (!glPauseTransformFeedback)
        return false;
    glPauseTransformFeedback();
    return true;
}

bool openfl_stage3d_resumeTransformFeedback(void)
{
    if (!glResumeTransformFeedback)
        return false;
    glResumeTransformFeedback();
    return true;
}

static const char **parse_gl_names(int count, const unsigned char *data, int length)
{
    if (!data || count <= 0 || count > length || (size_t)count > SIZE_MAX / sizeof(char *))
        return NULL;
    const char **names = malloc((size_t)count * sizeof(*names));
    if (!names)
        return NULL;
    const unsigned char *end = data + length;
    for (int i = 0; i < count; ++i) {
        const unsigned char *separator = memchr(data, 0, (size_t)(end - data));
        if (!separator) {
            free(names);
            return NULL;
        }
        names[i] = (const char *)data;
        data = separator + 1;
    }
    return names;
}

bool openfl_stage3d_transformFeedbackVaryings(int program, int count, const unsigned char *data, int length, int bufferMode)
{
    const char **names = count ? parse_gl_names(count, data, length) : NULL;
    if (count && !names)
        return false;
    glTransformFeedbackVaryings((unsigned int)program, count, names, (unsigned int)bufferMode);
    free(names);
    return true;
}

bool openfl_stage3d_getUniformIndices(int program, int count, const unsigned char *data, int length, unsigned char *out)
{
    const char **names = parse_gl_names(count, data, length);
    if (!names || !out || (size_t)count > SIZE_MAX / sizeof(unsigned int)) {
        free(names);
        return false;
    }
    const size_t size = (size_t)count * sizeof(unsigned int);
    unsigned int *values = malloc(size);
    if (!values) {
        free(names);
        return false;
    }
    memcpy(values, out, size);
    glGetUniformIndices((unsigned int)program, count, names, values);
    memcpy(out, values, size);
    free(values);
    free(names);
    return true;
}

bool openfl_stage3d_getActiveUniformsiv(int program, int count, const unsigned char *ids, int pname, unsigned char *out)
{
    if (count <= 0 || (size_t)count > SIZE_MAX / sizeof(int) || !ids || !out)
        return false;
    const size_t size = (size_t)count * sizeof(int);
    unsigned int *indices = malloc(size);
    int *values = malloc(size);
    if (!indices || !values) {
        free(indices);
        free(values);
        return false;
    }
    memcpy(indices, ids, size);
    memcpy(values, out, size);
    glGetActiveUniformsiv((unsigned int)program, count, indices, (unsigned int)pname, values);
    memcpy(out, values, size);
    free(indices);
    free(values);
    return true;
}

static bool uniform_matches_location(unsigned int program, int location, const char *name, int size, char *element, size_t capacity)
{
    const int first = glGetUniformLocation(program, name);
    if (first == location)
        return true;
    if (first < 0 || size < 2)
        return false;

    /* Active names can contain array subscripts in nested structs. */
    const char *subscript = strstr(name, "[0]");
    do {
        const int prefix = subscript ? (int)(subscript - name) : (int)strlen(name);
        const char *suffix = subscript ? subscript + 3 : "";
        for (int index = 1; index < size; ++index) {
            const int written = snprintf(element, capacity, "%.*s[%d]%s", prefix, name, index, suffix);
            if (written > 0 && (size_t)written < capacity && glGetUniformLocation(program, element) == location)
                return true;
        }
        if (subscript)
            subscript = strstr(subscript + 3, "[0]");
    } while (subscript);
    return false;
}

int openfl_stage3d_getUniformType(int program, int location)
{
    if (location < 0)
        return 0;
    const unsigned int id = (unsigned int)program;
    int count = 0, capacity = 0;
    glGetProgramiv(id, 0x8B86 /* ACTIVE_UNIFORMS */, &count);
    glGetProgramiv(id, 0x8B87 /* ACTIVE_UNIFORM_MAX_LENGTH */, &capacity);
    if (count <= 0 || capacity <= 0)
        return 0;

    const size_t elementCapacity = (size_t)capacity + 16;
    char *name = malloc((size_t)capacity);
    char *element = malloc(elementCapacity);
    unsigned int result = 0;
    if (name && element) {
        for (int index = 0; index < count; ++index) {
            int length = 0, size = 0;
            unsigned int type = 0;
            glGetActiveUniform(id, (unsigned int)index, capacity, &length, &size, &type, name);
            if (length > 0 && uniform_matches_location(id, location, name, size, element, elementCapacity)) {
                result = type;
                break;
            }
        }
    }
    free(name);
    free(element);
    return (int)result;
}

void openfl_stage3d_readUniform(int program, int location, int kind, int count, unsigned char *out)
{
    if (count <= 0 || count > 16 || !out)
        return;
    union { float f32[16]; int i32[16]; unsigned int u32[16]; } values;
    const size_t length = (size_t)count * 4;
    memcpy(&values, out, length);
    if (kind == 0)
        glGetUniformfv((unsigned int)program, location, values.f32);
    else if (kind == 2)
        glGetUniformuiv((unsigned int)program, location, values.u32);
    else
        glGetUniformiv((unsigned int)program, location, values.i32);
    memcpy(out, &values, length);
}

int openfl_stage3d_getProgramBinary(int program, int format, unsigned char *out, int capacity)
{
    if (!glGetProgramBinary)
        return -1;
    unsigned int binaryFormat = (unsigned int)format;
    int length = 0;
    glGetProgramBinary((unsigned int)program, capacity, &length, &binaryFormat, out);
    return length;
}

bool openfl_stage3d_programBinary(int program, int format, const unsigned char *binary, int length)
{
    if (!glProgramBinary)
        return false;
    glProgramBinary((unsigned int)program, (unsigned int)format, binary, length);
    return true;
}

bool openfl_stage3d_programParameteri(int program, int pname, int value)
{
    if (!glProgramParameteri)
        return false;
    glProgramParameteri((unsigned int)program, (unsigned int)pname, value);
    return true;
}

bool openfl_stage3d_shaderBinary(int count, const unsigned char *shaders, int format, const unsigned char *binary, int length)
{
    if (!glShaderBinary)
        return false;
    glShaderBinary(count, (const unsigned int *)shaders, (unsigned int)format, binary, length);
    return true;
}

int openfl_stage3d_getUniformBlockCount(int program, int block, int pname)
{
    if (pname != 0x8A43) /* UNIFORM_BLOCK_ACTIVE_UNIFORM_INDICES */
        return 1;
    int count = 0;
    glGetActiveUniformBlockiv((unsigned int)program, (unsigned int)block, 0x8A42 /* UNIFORM_BLOCK_ACTIVE_UNIFORMS */, &count);
    return count;
}

bool openfl_stage3d_readUniformBlock(int program, int block, int pname, unsigned char *out, int capacity)
{
    const int count = openfl_stage3d_getUniformBlockCount(program, block, pname);
    if (count < 0 || count > capacity || (size_t)count > SIZE_MAX / sizeof(int) || (count && !out))
        return false;
    if (!count)
        return true;
    int single;
    const size_t size = (size_t)count * sizeof(int);
    int *values = count == 1 ? &single : malloc(size);
    if (!values)
        return false;
    memcpy(values, out, size);
    glGetActiveUniformBlockiv((unsigned int)program, (unsigned int)block, (unsigned int)pname, values);
    memcpy(out, values, size);
    if (values != &single)
        free(values);
    return true;
}

int openfl_stage3d_getActiveUniformBlockName(int program, int block, unsigned char *out, int capacity)
{
    int length = 0;
    glGetActiveUniformBlockName((unsigned int)program, (unsigned int)block, capacity, &length, (char *)out);
    return length;
}

int openfl_stage3d_getTransformFeedbackVarying(int program, int index, unsigned char *typeAndSize, unsigned char *name, int capacity)
{
    int length = 0, size = 0;
    unsigned int type = 0;
    glGetTransformFeedbackVarying((unsigned int)program, (unsigned int)index, capacity, &length, &size, &type, (char *)name);
    memcpy(typeAndSize, &type, sizeof(type));
    memcpy(typeAndSize + 4, &size, sizeof(size));
    return length;
}

/* A staging unpack buffer lets GL validate the compressed read range under the active unpack layout. */
static unsigned int stage_compressed_upload(const unsigned char *pixels, int length)
{
    unsigned int buffer = 0;
    glGenBuffers(1, &buffer);
    if (buffer) {
        glBindBuffer(0x88EC /* PIXEL_UNPACK_BUFFER */, buffer);
        glBufferData(0x88EC, length, pixels, 0x88E0 /* STREAM_DRAW */);
    }
    return buffer;
}

static void release_compressed_upload(unsigned int buffer)
{
    if (!buffer)
        return;
    glBindBuffer(0x88EC /* PIXEL_UNPACK_BUFFER */, 0);
    glDeleteBuffers(1, &buffer);
}

bool openfl_stage3d_compressedTexImage2DRange(int target, int level, int internalformat, int width, int height, int border, int imageSize, const unsigned char *pixels, int offset, int length)
{
    const unsigned int staging = pixels ? stage_compressed_upload(pixels, length) : 0;
    if (pixels && !staging)
        return false;
    glCompressedTexImage2D(target, level, internalformat, width, height, border, imageSize, staging ? NULL : (const void *)(intptr_t)offset);
    release_compressed_upload(staging);
    return true;
}

bool openfl_stage3d_compressedTexImage3DRange(int target, int level, int internalformat, int width, int height, int depth, int border, int imageSize, const unsigned char *pixels, int offset, int length)
{
    const unsigned int staging = pixels ? stage_compressed_upload(pixels, length) : 0;
    if (pixels && !staging)
        return false;
    glCompressedTexImage3D(target, level, internalformat, width, height, depth, border, imageSize, staging ? NULL : (const void *)(intptr_t)offset);
    release_compressed_upload(staging);
    return true;
}

bool openfl_stage3d_compressedTexSubImage2DRange(int target, int level, int xoffset, int yoffset, int width, int height, int format, int imageSize, const unsigned char *pixels, int offset, int length)
{
    const unsigned int staging = pixels ? stage_compressed_upload(pixels, length) : 0;
    if (pixels && !staging)
        return false;
    glCompressedTexSubImage2D(target, level, xoffset, yoffset, width, height, format, imageSize, staging ? NULL : (const void *)(intptr_t)offset);
    release_compressed_upload(staging);
    return true;
}

bool openfl_stage3d_compressedTexSubImage3DRange(int target, int level, int xoffset, int yoffset, int zoffset, int width, int height, int depth, int format, int imageSize, const unsigned char *pixels, int offset, int length)
{
    const unsigned int staging = pixels ? stage_compressed_upload(pixels, length) : 0;
    if (pixels && !staging)
        return false;
    glCompressedTexSubImage3D(target, level, xoffset, yoffset, zoffset, width, height, depth, format, imageSize, staging ? NULL : (const void *)(intptr_t)offset);
    release_compressed_upload(staging);
    return true;
}

void openfl_stage3d_getTexParameterVector(int target, int pname, bool asFloat, unsigned char *out)
{
    const bool vector = pname == 0x1004 || pname == 0x8E46 || pname == 0x8B9D; /* border, swizzle, crop rectangle */
    const size_t width = vector ? 16 : 4;
    union { float f32[4]; int i32[4]; } values;
    memcpy(&values, out, width);
    if (asFloat)
        glGetTexParameterfv((unsigned int)target, (unsigned int)pname, values.f32);
    else
        glGetTexParameteriv((unsigned int)target, (unsigned int)pname, values.i32);
    memcpy(out, &values, width);
}

void openfl_stage3d_invalidateFramebuffer(int target, int count, const unsigned char *attachments)
{
    if (glInvalidateFramebuffer)
        glInvalidateFramebuffer((unsigned int)target, count, (const unsigned int *)attachments);
}

void openfl_stage3d_invalidateSubFramebuffer(int target, int count, const unsigned char *attachments, int x, int y, int width, int height)
{
    if (glInvalidateSubFramebuffer)
        glInvalidateSubFramebuffer((unsigned int)target, count, (const unsigned int *)attachments, x, y, width, height);
}

static bool framebuffer_has_component(unsigned int attachment, unsigned int pname)
{
    const unsigned int target = 0x8CA9; /* DRAW_FRAMEBUFFER */
    int type = 0, size = 0;
    glGetFramebufferAttachmentParameteriv(target, attachment, 0x8CD0 /* OBJECT_TYPE */, &type);
    if (type)
        glGetFramebufferAttachmentParameteriv(target, attachment, pname, &size);
    return size > 0;
}

int openfl_stage3d_getContextCapabilities(void)
{
    const unsigned char *version = glGetString(0x1F02); /* VERSION */
    const bool embedded = version && strncmp((const char *)version, "OpenGL ES", 9) == 0;
    int framebuffer = 0;
    int sampleBuffers = 0;
    unsigned char doubleBuffered = 1;
    glGetIntegerv(0x8CA6 /* DRAW_FRAMEBUFFER_BINDING */, &framebuffer);
    glGetIntegerv(0x80A8 /* SAMPLE_BUFFERS */, &sampleBuffers);
    if (!embedded && !framebuffer)
        glGetBooleanv(0x0C32 /* DOUBLEBUFFER */, &doubleBuffered);

    const unsigned int color = framebuffer ? 0x8CE0 /* COLOR_ATTACHMENT0 */
        : embedded ? 0x0405 /* BACK */ : doubleBuffered ? 0x0402 /* BACK_LEFT */ : 0x0400 /* FRONT_LEFT */;
    return (framebuffer_has_component(color, 0x8215 /* ALPHA_SIZE */) ? 1 : 0)
        | (framebuffer_has_component(framebuffer ? 0x8D00 /* DEPTH_ATTACHMENT */ : 0x1801 /* DEPTH */, 0x8216 /* DEPTH_SIZE */) ? 2 : 0)
        | (framebuffer_has_component(framebuffer ? 0x8D20 /* STENCIL_ATTACHMENT */ : 0x1802 /* STENCIL */, 0x8217 /* STENCIL_SIZE */) ? 4 : 0)
        | (sampleBuffers > 0 ? 8 : 0);
}

bool openfl_stage3d_getInternalformativ(int target, int internalformat, int pname, int count, unsigned char *out)
{
    if (!glGetInternalformativ || count < 0 || (size_t)count > SIZE_MAX / sizeof(int) || (count && !out))
        return false;
    int local[8];
    const size_t size = (size_t)count * sizeof(int);
    int *values = count <= 8 ? local : malloc(size);
    if (!values)
        return false;
    if (count)
        memcpy(values, out, size);
    glGetInternalformativ((unsigned int)target, (unsigned int)internalformat, (unsigned int)pname, count, values);
    if (count)
        memcpy(out, values, size);
    if (values != local)
        free(values);
    return true;
}

int openfl_stage3d_getSyncParameteri(void *sync, int pname, int value)
{
    glGetSynciv(sync, (unsigned int)pname, 1, NULL, &value);
    return value;
}

void openfl_stage3d_getShaderiv(int shader, int pname, unsigned char *out)
{
    int value;
    memcpy(&value, out, sizeof(value));
    glGetShaderiv((unsigned int)shader, (unsigned int)pname, &value);
    memcpy(out, &value, sizeof(value));
}

void openfl_stage3d_getProgramiv(int program, int pname, unsigned char *out)
{
    int value;
    memcpy(&value, out, sizeof(value));
    glGetProgramiv((unsigned int)program, (unsigned int)pname, &value);
    memcpy(out, &value, sizeof(value));
}

bool openfl_stage3d_getShaderPrecisionFormat(int shadertype, int precisiontype, unsigned char *out)
{
    const unsigned char *version = glGetString(0x1F02); /* GL_VERSION */
    if (!glGetShaderPrecisionFormat || !version || strncmp((const char *)version, "OpenGL ES", 9) != 0)
        return false;
    int result[3] = {0};
    glGetShaderPrecisionFormat((unsigned int)shadertype, (unsigned int)precisiontype, result, result + 2);
    memcpy(out, result, sizeof(result));
    return true;
}

void openfl_stage3d_releaseShaderCompiler(void)
{
    if (glReleaseShaderCompiler)
        glReleaseShaderCompiler();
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
/* Vector-valued texture parameters (such as border color) write four values. */
#define GL_LOOKUP_TEXTURE_PARAMETER(name, gl, result, scalar, hlResult) \
    result openfl_stage3d_##name(int target, int parameter) \
    { \
        scalar values[4] = {0}; \
        gl(target, parameter, values); \
        return values[0]; \
    }
#define GL_PARAMETER(name, gl) \
    int openfl_stage3d_get_##name##_parameter(int object, int parameter) { int value = 0; gl(object, parameter, &value); return value; }
#define GL_LOG(name, gl) \
    int openfl_stage3d_get_##name##_log(int object, unsigned char *buffer, int capacity) \
    { int length = 0; gl(object, capacity, &length, (char *)buffer); return length; }
#include "commands.h"
#undef GL_VALUE
#undef GL_VOID
#undef GL_OBJECT
#undef GL_LOOKUP_TEXTURE_PARAMETER
#undef GL_PARAMETER
#undef GL_LOG

#ifdef OPENFL_HASHLINK
DEFINE_PRIM(_BOOL, load, _NO_ARG);
DEFINE_PRIM(_I32, createTransformFeedback, _NO_ARG);
DEFINE_PRIM(_VOID, deleteTransformFeedback, _I32);
DEFINE_PRIM(_BOOL, isTransformFeedback, _I32);
DEFINE_PRIM(_BOOL, bindTransformFeedback, _I32 _I32);
DEFINE_PRIM(_BOOL, pauseTransformFeedback, _NO_ARG);
DEFINE_PRIM(_BOOL, resumeTransformFeedback, _NO_ARG);
DEFINE_PRIM(_BOOL, transformFeedbackVaryings, _I32 _I32 _BYTES _I32 _I32);
DEFINE_PRIM(_I32, getTransformFeedbackVarying, _I32 _I32 _BYTES _BYTES _I32);
DEFINE_PRIM(_BOOL, compressedTexImage2DRange, _I32 _I32 _I32 _I32 _I32 _I32 _I32 _BYTES _I32 _I32);
DEFINE_PRIM(_BOOL, compressedTexImage3DRange, _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _BYTES _I32 _I32);
DEFINE_PRIM(_BOOL, compressedTexSubImage2DRange, _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _BYTES _I32 _I32);
DEFINE_PRIM(_BOOL, compressedTexSubImage3DRange, _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _BYTES _I32 _I32);
DEFINE_PRIM(_VOID, getTexParameterVector, _I32 _I32 _BOOL _BYTES);
DEFINE_PRIM(_I32, getContextCapabilities, _NO_ARG);
DEFINE_PRIM(_VOID, invalidateFramebuffer, _I32 _I32 _BYTES);
DEFINE_PRIM(_VOID, invalidateSubFramebuffer, _I32 _I32 _BYTES _I32 _I32 _I32 _I32);
DEFINE_PRIM(_BOOL, getInternalformativ, _I32 _I32 _I32 _I32 _BYTES);
DEFINE_PRIM(_I32, getStringi, _I32 _I32 _BYTES _I32);
DEFINE_PRIM(_BOOL, getUniformIndices, _I32 _I32 _BYTES _I32 _BYTES);
DEFINE_PRIM(_BOOL, getActiveUniformsiv, _I32 _I32 _BYTES _I32 _BYTES);
DEFINE_PRIM(_I32, getUniformType, _I32 _I32);
DEFINE_PRIM(_VOID, readUniform, _I32 _I32 _I32 _I32 _BYTES);
DEFINE_PRIM(_I32, getProgramBinary, _I32 _I32 _BYTES _I32);
DEFINE_PRIM(_BOOL, programBinary, _I32 _I32 _BYTES _I32);
DEFINE_PRIM(_BOOL, programParameteri, _I32 _I32 _I32);
DEFINE_PRIM(_BOOL, shaderBinary, _I32 _BYTES _I32 _BYTES _I32);
DEFINE_PRIM(_I32, getUniformBlockCount, _I32 _I32 _I32);
DEFINE_PRIM(_BOOL, readUniformBlock, _I32 _I32 _I32 _BYTES _I32);
DEFINE_PRIM(_I32, getActiveUniformBlockName, _I32 _I32 _BYTES _I32);
DEFINE_PRIM(_I32, getSyncParameteri, _ABSTRACT(openfl_gl_sync) _I32 _I32);
DEFINE_PRIM(_VOID, getShaderiv, _I32 _I32 _BYTES);
DEFINE_PRIM(_VOID, getProgramiv, _I32 _I32 _BYTES);
DEFINE_PRIM(_BOOL, getShaderPrecisionFormat, _I32 _I32 _BYTES);
DEFINE_PRIM(_VOID, releaseShaderCompiler, _NO_ARG);
DEFINE_PRIM(_VOID, texImage2DRange, _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _BYTES _I32);
DEFINE_PRIM(_VOID, readPixelsRange, _I32 _I32 _I32 _I32 _I32 _I32 _BYTES _I32);
DEFINE_PRIM(_BOOL, texStorage2D, _I32 _I32 _I32 _I32 _I32);
DEFINE_PRIM(_BOOL, texStorage3D, _I32 _I32 _I32 _I32 _I32 _I32);
DEFINE_PRIM(_I32, getFramebufferAttachmentParameteri, _I32 _I32 _I32 _I32);
DEFINE_PRIM(_I32, getRenderbufferParameteri, _I32 _I32 _I32);
DEFINE_PRIM(_BOOL, vertexAttribDivisor, _I32 _I32);
DEFINE_PRIM(_BOOL, polygonMode, _I32 _I32);
DEFINE_PRIM(_BOOL, bindVertexBuffer, _I32 _I32 _F64 _I32);
DEFINE_PRIM(_BOOL, vertexAttribFormat, _I32 _I32 _I32 _BOOL _I32);
DEFINE_PRIM(_BOOL, vertexAttribIFormat, _I32 _I32 _I32 _I32);
DEFINE_PRIM(_BOOL, vertexAttribLFormat, _I32 _I32 _I32 _I32);
DEFINE_PRIM(_BOOL, vertexAttribBinding, _I32 _I32);
DEFINE_PRIM(_BOOL, vertexBindingDivisor, _I32 _I32);
DEFINE_PRIM(_BOOL, pointSize, _F64);
DEFINE_PRIM(_BOOL, copyImageSubData, _BYTES);
DEFINE_PRIM(_VOID, getVertexAttribValues, _I32 _I32 _I32 _BYTES);
DEFINE_PRIM(_I32, getVertexAttribOffset, _I32 _I32);
DEFINE_PRIM(_I32, getStateCount, _I32 _BOOL);
DEFINE_PRIM(_BOOL, readState, _I32 _I32 _I32 _BYTES _I32);
DEFINE_PRIM(_I32, getInteger, _I32);
DEFINE_PRIM(_VOID, getViewport, _BYTES);
DEFINE_PRIM(_VOID, getBlendColor, _BYTES);
DEFINE_PRIM(_F64, getDepthClearValue, _NO_ARG);
DEFINE_PRIM(_VOID, getDepthRange, _BYTES);
DEFINE_PRIM(_VOID, getSamplerParameterfv, _I32 _I32 _BYTES);
DEFINE_PRIM(_VOID, getSamplerParameteriv, _I32 _I32 _BYTES);
DEFINE_PRIM(_I32, getQueryi, _I32 _I32 _I32);
DEFINE_PRIM(_I32, getQueryObjectui, _I32 _I32 _I32 _BOOL);
DEFINE_PRIM(_VOID, getMaxViewportDimensions, _BYTES);
DEFINE_PRIM(_I32, getString, _I32 _BYTES _I32);
DEFINE_PRIM(_I32, getExtensionName, _I32 _BYTES _I32);
DEFINE_PRIM(_I32, bufferBinding, _I32);
DEFINE_PRIM(_BYTES, mapBufferRange, _I32 _I32 _I32 _I32);
DEFINE_PRIM(_BOOL, unmapBuffer, _I32);
DEFINE_PRIM(_BYTES, getBufferPointerv, _I32 _I32);
DEFINE_PRIM(_VOID, getBufferParameteriv, _I32 _I32 _BYTES);
DEFINE_PRIM(_VOID, getBufferParameteri64v, _I32 _I32 _BYTES);
DEFINE_PRIM(_VOID, getBufferSubData, _I32 _I32 _I32 _BYTES);
DEFINE_PRIM(_I32, getAttachedShaders, _I32 _I32 _BYTES);
DEFINE_PRIM(_BOOL, hasExtension, _BYTES);
DEFINE_PRIM(_I32, getActiveInfo, _BOOL _I32 _I32 _BYTES _BYTES _I32);
DEFINE_PRIM(_VOID, clearDepth, _F64);
DEFINE_PRIM(_VOID, depthRange, _F64 _F64);
DEFINE_PRIM(_VOID, shaderSource, _I32 _BYTES _I32);
#define GL_VALUE(result, name, glResult, gl, parameters, types, arguments, hlResult, hlArgs) \
    DEFINE_PRIM(hlResult, name, hlArgs);
#define GL_VOID(name, gl, parameters, types, arguments, hlArgs) DEFINE_PRIM(_VOID, name, hlArgs);
#define GL_OBJECT(name, create, destroy) \
    DEFINE_PRIM(_I32, create_##name, _NO_ARG); \
    DEFINE_PRIM(_VOID, delete_##name, _I32);
#define GL_LOOKUP_TEXTURE_PARAMETER(name, gl, result, scalar, hlResult) DEFINE_PRIM(hlResult, name, _I32 _I32);
#define GL_PARAMETER(name, gl) DEFINE_PRIM(_I32, get_##name##_parameter, _I32 _I32);
#define GL_LOG(name, gl) DEFINE_PRIM(_I32, get_##name##_log, _I32 _BYTES _I32);
#include "commands.h"
#undef GL_VALUE
#undef GL_VOID
#undef GL_OBJECT
#undef GL_LOOKUP_TEXTURE_PARAMETER
#undef GL_PARAMETER
#undef GL_LOG
#endif
