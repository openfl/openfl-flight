#ifndef OPENFL_STAGE3D_GL_H
#define OPENFL_STAGE3D_GL_H

#include <stdbool.h>

#ifdef __cplusplus
extern "C" {
#endif

bool openfl_stage3d_load(void);
int openfl_stage3d_createTransformFeedback(void);
void openfl_stage3d_deleteTransformFeedback(int id);
bool openfl_stage3d_isTransformFeedback(int id);
bool openfl_stage3d_bindTransformFeedback(int target, int id);
bool openfl_stage3d_pauseTransformFeedback(void);
bool openfl_stage3d_resumeTransformFeedback(void);
bool openfl_stage3d_transformFeedbackVaryings(int program, int count, const unsigned char *data, int length, int bufferMode);
int openfl_stage3d_getTransformFeedbackVarying(int program, int index, unsigned char *typeAndSize, unsigned char *name, int capacity);
bool openfl_stage3d_compressedTexImage2DRange(int target, int level, int internalformat, int width, int height, int border, int imageSize, const unsigned char *pixels, int offset, int length);
bool openfl_stage3d_compressedTexImage3DRange(int target, int level, int internalformat, int width, int height, int depth, int border, int imageSize, const unsigned char *pixels, int offset, int length);
bool openfl_stage3d_compressedTexSubImage2DRange(int target, int level, int xoffset, int yoffset, int width, int height, int format, int imageSize, const unsigned char *pixels, int offset, int length);
bool openfl_stage3d_compressedTexSubImage3DRange(int target, int level, int xoffset, int yoffset, int zoffset, int width, int height, int depth, int format, int imageSize, const unsigned char *pixels, int offset, int length);
void openfl_stage3d_getTexParameterVector(int target, int pname, bool asFloat, unsigned char *out);
int openfl_stage3d_getContextCapabilities(void);
void openfl_stage3d_invalidateFramebuffer(int target, int count, const unsigned char *attachments);
void openfl_stage3d_invalidateSubFramebuffer(int target, int count, const unsigned char *attachments, int x, int y, int width, int height);
bool openfl_stage3d_getInternalformativ(int target, int internalformat, int pname, int count, unsigned char *out);
int openfl_stage3d_getStringi(int parameter, int index, unsigned char *out, int capacity);
bool openfl_stage3d_getUniformIndices(int program, int count, const unsigned char *data, int length, unsigned char *out);
bool openfl_stage3d_getActiveUniformsiv(int program, int count, const unsigned char *ids, int pname, unsigned char *out);
int openfl_stage3d_getUniformType(int program, int location);
void openfl_stage3d_readUniform(int program, int location, int kind, int count, unsigned char *out);
int openfl_stage3d_getProgramBinary(int program, int format, unsigned char *out, int capacity);
bool openfl_stage3d_programBinary(int program, int format, const unsigned char *binary, int length);
bool openfl_stage3d_programParameteri(int program, int pname, int value);
bool openfl_stage3d_shaderBinary(int count, const unsigned char *shaders, int format, const unsigned char *binary, int length);
int openfl_stage3d_getUniformBlockCount(int program, int block, int pname);
bool openfl_stage3d_readUniformBlock(int program, int block, int pname, unsigned char *out, int capacity);
int openfl_stage3d_getActiveUniformBlockName(int program, int block, unsigned char *out, int capacity);
int openfl_stage3d_getSyncParameteri(void *sync, int pname, int value);
void openfl_stage3d_getShaderiv(int shader, int pname, unsigned char *out);
void openfl_stage3d_getProgramiv(int program, int pname, unsigned char *out);
bool openfl_stage3d_getShaderPrecisionFormat(int shadertype, int precisiontype, unsigned char *out);
void openfl_stage3d_releaseShaderCompiler(void);
void openfl_stage3d_texImage2DRange(int target, int level, int internalformat, int width, int height, int border,
    int format, int type, const unsigned char *pixels, int offset);
void openfl_stage3d_readPixelsRange(int x, int y, int width, int height, int format, int type, unsigned char *pixels, int offset);
bool openfl_stage3d_texStorage2D(int target, int levels, int format, int width, int height);
bool openfl_stage3d_texStorage3D(int target, int levels, int format, int width, int height, int depth);
int openfl_stage3d_getFramebufferAttachmentParameteri(int target, int attachment, int pname, int value);
int openfl_stage3d_getRenderbufferParameteri(int target, int pname, int value);
bool openfl_stage3d_vertexAttribDivisor(int index, int divisor);
bool openfl_stage3d_polygonMode(int face, int mode);
bool openfl_stage3d_bindVertexBuffer(int bindingindex, int buffer, double offset, int stride);
bool openfl_stage3d_vertexAttribFormat(int attribindex, int size, int type, bool normalized, int relativeoffset);
bool openfl_stage3d_vertexAttribIFormat(int attribindex, int size, int type, int relativeoffset);
bool openfl_stage3d_vertexAttribLFormat(int attribindex, int size, int type, int relativeoffset);
bool openfl_stage3d_vertexAttribBinding(int attribindex, int bindingindex);
bool openfl_stage3d_vertexBindingDivisor(int bindingindex, int divisor);
bool openfl_stage3d_pointSize(double size);
bool openfl_stage3d_copyImageSubData(const unsigned char *packed);
void openfl_stage3d_getVertexAttribValues(int index, int pname, int kind, unsigned char *out);
int openfl_stage3d_getVertexAttribOffset(int index, int pname);
int openfl_stage3d_getStateCount(int parameter, bool indexed);
bool openfl_stage3d_readState(int parameter, int index, int kind, unsigned char *out, int capacity);
int openfl_stage3d_getInteger(int parameter);
void openfl_stage3d_getViewport(unsigned char *out);
void openfl_stage3d_getBlendColor(unsigned char *out);
double openfl_stage3d_getDepthClearValue(void);
void openfl_stage3d_getDepthRange(unsigned char *out);
void openfl_stage3d_getSamplerParameterfv(int sampler, int pname, unsigned char *out);
void openfl_stage3d_getSamplerParameteriv(int sampler, int pname, unsigned char *out);
int openfl_stage3d_getQueryi(int target, int pname, int value);
int openfl_stage3d_getQueryObjectui(int query, int pname, int value, bool query_buffer_supported);
void openfl_stage3d_getMaxViewportDimensions(unsigned char *out);
int openfl_stage3d_getString(int parameter, unsigned char *out, int capacity);
int openfl_stage3d_getExtensionName(int index, unsigned char *out, int capacity);
int openfl_stage3d_bufferBinding(int target);
unsigned char * openfl_stage3d_mapBufferRange(int target, int offset, int length, int access);
bool openfl_stage3d_unmapBuffer(int target);
unsigned char * openfl_stage3d_getBufferPointerv(int target, int pname);
void openfl_stage3d_getBufferParameteriv(int target, int pname, unsigned char *out);
void openfl_stage3d_getBufferParameteri64v(int target, int pname, unsigned char *out);
void openfl_stage3d_getBufferSubData(int target, int offset, int length, unsigned char *out);
int openfl_stage3d_getAttachedShaders(int program, int capacity, unsigned char *out);
bool openfl_stage3d_hasExtension(const unsigned char *name);
int openfl_stage3d_getActiveInfo(bool uniform, int program, int index, unsigned char *typeAndSize, unsigned char *name, int capacity);
void openfl_stage3d_clearDepth(double depth);
void openfl_stage3d_depthRange(double zNear, double zFar);
void openfl_stage3d_shaderSource(int shader, const unsigned char *source, int length);

#define GL_VALUE(result, name, glResult, gl, parameters, types, arguments, hlResult, hlArgs) \
    result openfl_stage3d_##name parameters;
#define GL_VOID(name, gl, parameters, types, arguments, hlArgs) \
    void openfl_stage3d_##name parameters;
#define GL_OBJECT(name, create, destroy) \
    int openfl_stage3d_create_##name(void); \
    void openfl_stage3d_delete_##name(int object);
#define GL_LOOKUP_TEXTURE_PARAMETER(name, gl, result, scalar, hlResult) result openfl_stage3d_##name(int target, int parameter);
#define GL_PARAMETER(name, gl) int openfl_stage3d_get_##name##_parameter(int object, int parameter);
#define GL_LOG(name, gl) int openfl_stage3d_get_##name##_log(int object, unsigned char *buffer, int capacity);
#include "commands.h"
#undef GL_VALUE
#undef GL_VOID
#undef GL_OBJECT
#undef GL_LOOKUP_TEXTURE_PARAMETER
#undef GL_PARAMETER
#undef GL_LOG

#ifdef __cplusplus
}
#endif
#endif
