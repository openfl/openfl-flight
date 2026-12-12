/* The GL arguments follow Khronos glcorearb.h. Function parameters use the
   Haxe ABI where it differs, notably Float, booleans, and byte pointers. */
GL_VALUE(int, getError, unsigned int, glGetError, (void), (void), (), _I32, _NO_ARG)
GL_VALUE(int, createShader, unsigned int, glCreateShader, (int type), (unsigned int), (type), _I32, _I32)
GL_VOID(compileShader, glCompileShader, (int shader), (unsigned int), (shader), _I32)
GL_VOID(deleteShader, glDeleteShader, (int shader), (unsigned int), (shader), _I32)
GL_VALUE(int, createProgram, unsigned int, glCreateProgram, (void), (void), (), _I32, _NO_ARG)
GL_VOID(attachShader, glAttachShader, (int program, int shader), (unsigned int, unsigned int), (program, shader), _I32 _I32)
GL_VOID(detachShader, glDetachShader, (int program, int shader), (unsigned int, unsigned int), (program, shader), _I32 _I32)
GL_VOID(linkProgram, glLinkProgram, (int program), (unsigned int), (program), _I32)
GL_VOID(useProgram, glUseProgram, (int program), (unsigned int), (program), _I32)
GL_VOID(deleteProgram, glDeleteProgram, (int program), (unsigned int), (program), _I32)
GL_VOID(bindAttribLocation, glBindAttribLocation, (int program, int index, const unsigned char *name),
    (unsigned int, unsigned int, const char *), (program, index, (const char *)name), _I32 _I32 _BYTES)
GL_VALUE(int, getUniformLocation, int, glGetUniformLocation, (int program, const unsigned char *name),
    (unsigned int, const char *), (program, (const char *)name), _I32, _I32 _BYTES)
GL_VOID(uniform1i, glUniform1i, (int location, int value), (int, int), (location, value), _I32 _I32)
GL_VOID(uniform4f, glUniform4f, (int location, double x, double y, double z, double w),
    (int, float, float, float, float), (location, (float)x, (float)y, (float)z, (float)w), _I32 _F64 _F64 _F64 _F64)
GL_VOID(uniform1f, glUniform1f, (int location, double v0),
    (int, float), (location, (float)v0), _I32 _F64)
GL_VOID(uniform2f, glUniform2f, (int location, double v0, double v1),
    (int, float, float), (location, (float)v0, (float)v1), _I32 _F64 _F64)
GL_VOID(uniform3f, glUniform3f, (int location, double v0, double v1, double v2),
    (int, float, float, float), (location, (float)v0, (float)v1, (float)v2), _I32 _F64 _F64 _F64)
GL_VOID(uniform2i, glUniform2i, (int location, int x, int y),
    (int, int, int), (location, x, y), _I32 _I32 _I32)
GL_VOID(uniform3i, glUniform3i, (int location, int v0, int v1, int v2),
    (int, int, int, int), (location, v0, v1, v2), _I32 _I32 _I32 _I32)
GL_VOID(uniform4i, glUniform4i, (int location, int v0, int v1, int v2, int v3),
    (int, int, int, int, int), (location, v0, v1, v2, v3), _I32 _I32 _I32 _I32 _I32)
GL_VOID(uniform1ui, glUniform1ui, (int location, int v0),
    (int, unsigned int), (location, (unsigned int)v0), _I32 _I32)
GL_VOID(uniform2ui, glUniform2ui, (int location, int x, int y),
    (int, unsigned int, unsigned int), (location, (unsigned int)x, (unsigned int)y), _I32 _I32 _I32)
GL_VOID(uniform3ui, glUniform3ui, (int location, int v0, int v1, int v2),
    (int, unsigned int, unsigned int, unsigned int), (location, (unsigned int)v0, (unsigned int)v1, (unsigned int)v2), _I32 _I32 _I32 _I32)
GL_VOID(uniform4ui, glUniform4ui, (int location, int v0, int v1, int v2, int v3),
    (int, unsigned int, unsigned int, unsigned int, unsigned int), (location, (unsigned int)v0, (unsigned int)v1, (unsigned int)v2, (unsigned int)v3), _I32 _I32 _I32 _I32 _I32)
GL_VOID(uniformMatrix4fv, glUniformMatrix4fv, (int location, int count, bool transpose, const unsigned char *values),
    (int, int, unsigned char, const float *), (location, count, transpose, (const float *)values), _I32 _I32 _BOOL _BYTES)
GL_VOID(uniform1fv, glUniform1fv, (int location, int count, const unsigned char *values),
    (int, int, const float *), (location, count, (const float *)values), _I32 _I32 _BYTES)
GL_VOID(uniform1iv, glUniform1iv, (int location, int count, const unsigned char *values),
    (int, int, const int *), (location, count, (const int *)values), _I32 _I32 _BYTES)
GL_VOID(uniform1uiv, glUniform1uiv, (int location, int count, const unsigned char *values),
    (int, int, const unsigned int *), (location, count, (const unsigned int *)values), _I32 _I32 _BYTES)
GL_VOID(uniform2fv, glUniform2fv, (int location, int count, const unsigned char *values),
    (int, int, const float *), (location, count, (const float *)values), _I32 _I32 _BYTES)
GL_VOID(uniform2iv, glUniform2iv, (int location, int count, const unsigned char *values),
    (int, int, const int *), (location, count, (const int *)values), _I32 _I32 _BYTES)
GL_VOID(uniform2uiv, glUniform2uiv, (int location, int count, const unsigned char *values),
    (int, int, const unsigned int *), (location, count, (const unsigned int *)values), _I32 _I32 _BYTES)
GL_VOID(uniform3fv, glUniform3fv, (int location, int count, const unsigned char *values),
    (int, int, const float *), (location, count, (const float *)values), _I32 _I32 _BYTES)
GL_VOID(uniform3iv, glUniform3iv, (int location, int count, const unsigned char *values),
    (int, int, const int *), (location, count, (const int *)values), _I32 _I32 _BYTES)
GL_VOID(uniform3uiv, glUniform3uiv, (int location, int count, const unsigned char *values),
    (int, int, const unsigned int *), (location, count, (const unsigned int *)values), _I32 _I32 _BYTES)
GL_VOID(uniform4iv, glUniform4iv, (int location, int count, const unsigned char *values),
    (int, int, const int *), (location, count, (const int *)values), _I32 _I32 _BYTES)
GL_VOID(uniform4uiv, glUniform4uiv, (int location, int count, const unsigned char *values),
    (int, int, const unsigned int *), (location, count, (const unsigned int *)values), _I32 _I32 _BYTES)
GL_VOID(uniformMatrix2fv, glUniformMatrix2fv, (int location, int count, bool transpose, const unsigned char *values),
    (int, int, unsigned char, const float *), (location, count, transpose, (const float *)values), _I32 _I32 _BOOL _BYTES)
GL_VOID(uniformMatrix2x3fv, glUniformMatrix2x3fv, (int location, int count, bool transpose, const unsigned char *values),
    (int, int, unsigned char, const float *), (location, count, transpose, (const float *)values), _I32 _I32 _BOOL _BYTES)
GL_VOID(uniformMatrix2x4fv, glUniformMatrix2x4fv, (int location, int count, bool transpose, const unsigned char *values),
    (int, int, unsigned char, const float *), (location, count, transpose, (const float *)values), _I32 _I32 _BOOL _BYTES)
GL_VOID(uniformMatrix3fv, glUniformMatrix3fv, (int location, int count, bool transpose, const unsigned char *values),
    (int, int, unsigned char, const float *), (location, count, transpose, (const float *)values), _I32 _I32 _BOOL _BYTES)
GL_VOID(uniformMatrix3x2fv, glUniformMatrix3x2fv, (int location, int count, bool transpose, const unsigned char *values),
    (int, int, unsigned char, const float *), (location, count, transpose, (const float *)values), _I32 _I32 _BOOL _BYTES)
GL_VOID(uniformMatrix3x4fv, glUniformMatrix3x4fv, (int location, int count, bool transpose, const unsigned char *values),
    (int, int, unsigned char, const float *), (location, count, transpose, (const float *)values), _I32 _I32 _BOOL _BYTES)
GL_VOID(uniformMatrix4x2fv, glUniformMatrix4x2fv, (int location, int count, bool transpose, const unsigned char *values),
    (int, int, unsigned char, const float *), (location, count, transpose, (const float *)values), _I32 _I32 _BOOL _BYTES)
GL_VOID(uniformMatrix4x3fv, glUniformMatrix4x3fv, (int location, int count, bool transpose, const unsigned char *values),
    (int, int, unsigned char, const float *), (location, count, transpose, (const float *)values), _I32 _I32 _BOOL _BYTES)
GL_VOID(bindBuffer, glBindBuffer, (int target, int buffer), (unsigned int, unsigned int), (target, buffer), _I32 _I32)
GL_VOID(bufferData, glBufferData, (int target, int size, const unsigned char *data, int usage),
    (unsigned int, ptrdiff_t, const void *, unsigned int), (target, size, data, usage), _I32 _I32 _BYTES _I32)
GL_VOID(bufferSubData, glBufferSubData, (int target, int offset, int size, const unsigned char *data),
    (unsigned int, ptrdiff_t, ptrdiff_t, const void *), (target, offset, size, data), _I32 _I32 _I32 _BYTES)
GL_VOID(bindVertexArray, glBindVertexArray, (int array), (unsigned int), (array), _I32)
GL_VOID(enableVertexAttribArray, glEnableVertexAttribArray, (int index), (unsigned int), (index), _I32)
GL_VOID(disableVertexAttribArray, glDisableVertexAttribArray, (int index), (unsigned int), (index), _I32)
GL_VOID(vertexAttrib1f, glVertexAttrib1f, (int index, double v0),
    (unsigned int, float), ((unsigned int)index, (float)v0), _I32 _F64)
GL_VOID(vertexAttrib2f, glVertexAttrib2f, (int index, double v0, double v1),
    (unsigned int, float, float), ((unsigned int)index, (float)v0, (float)v1), _I32 _F64 _F64)
GL_VOID(vertexAttrib3f, glVertexAttrib3f, (int index, double v0, double v1, double v2),
    (unsigned int, float, float, float), ((unsigned int)index, (float)v0, (float)v1, (float)v2), _I32 _F64 _F64 _F64)
GL_VOID(vertexAttrib4f, glVertexAttrib4f, (int index, double v0, double v1, double v2, double v3),
    (unsigned int, float, float, float, float), ((unsigned int)index, (float)v0, (float)v1, (float)v2, (float)v3), _I32 _F64 _F64 _F64 _F64)
GL_VOID(vertexAttribI4i, glVertexAttribI4i, (int index, int v0, int v1, int v2, int v3),
    (unsigned int, int, int, int, int), ((unsigned int)index, (int)v0, (int)v1, (int)v2, (int)v3), _I32 _I32 _I32 _I32 _I32)
GL_VOID(vertexAttribI4ui, glVertexAttribI4ui, (int index, int v0, int v1, int v2, int v3),
    (unsigned int, unsigned int, unsigned int, unsigned int, unsigned int), ((unsigned int)index, (unsigned int)v0, (unsigned int)v1, (unsigned int)v2, (unsigned int)v3), _I32 _I32 _I32 _I32 _I32)
GL_VOID(vertexAttribPointer, glVertexAttribPointer, (int index, int size, int type, bool normalized, int stride, int offset),
    (unsigned int, int, unsigned int, unsigned char, int, const void *),
    (index, size, type, normalized, stride, (const void *)(intptr_t)offset), _I32 _I32 _I32 _BOOL _I32 _I32)
GL_VOID(vertexAttribIPointer, glVertexAttribIPointer, (int index, int size, int type, int stride, int offset),
    (unsigned int, int, unsigned int, int, const void *),
    (index, size, type, stride, (const void *)(intptr_t)offset), _I32 _I32 _I32 _I32 _I32)
GL_VOID(drawArrays, glDrawArrays, (int mode, int first, int count),
    (unsigned int, int, int), (mode, first, count), _I32 _I32 _I32)
GL_VOID(drawArraysInstanced, glDrawArraysInstanced, (int mode, int first, int count, int instances),
    (unsigned int, int, int, int), (mode, first, count, instances), _I32 _I32 _I32 _I32)
GL_VOID(drawElements, glDrawElements, (int mode, int count, int type, int offset),
    (unsigned int, int, unsigned int, const void *), (mode, count, type, (const void *)(intptr_t)offset), _I32 _I32 _I32 _I32)
GL_VOID(drawElementsInstanced, glDrawElementsInstanced, (int mode, int count, int type, int offset, int instances),
    (unsigned int, int, unsigned int, const void *, int),
    (mode, count, type, (const void *)(intptr_t)offset, instances), _I32 _I32 _I32 _I32 _I32)
GL_VOID(drawRangeElements, glDrawRangeElements, (int mode, int start, int end, int count, int type, int offset),
    (unsigned int, unsigned int, unsigned int, int, unsigned int, const void *),
    (mode, start, end, count, type, (const void *)(intptr_t)offset), _I32 _I32 _I32 _I32 _I32 _I32)
GL_VOID(viewport, glViewport, (int x, int y, int width, int height), (int, int, int, int), (x, y, width, height), _I32 _I32 _I32 _I32)
GL_VOID(clearColor, glClearColor, (double red, double green, double blue, double alpha),
    (float, float, float, float), ((float)red, (float)green, (float)blue, (float)alpha), _F64 _F64 _F64 _F64)
GL_VOID(clear, glClear, (int mask), (unsigned int), (mask), _I32)
GL_VOID(enable, glEnable, (int capability), (unsigned int), (capability), _I32)
GL_VOID(disable, glDisable, (int capability), (unsigned int), (capability), _I32)
GL_VOID(activeTexture, glActiveTexture, (int texture), (unsigned int), (texture), _I32)
GL_VOID(bindTexture, glBindTexture, (int target, int texture), (unsigned int, unsigned int), (target, texture), _I32 _I32)
GL_VOID(texParameterf, glTexParameterf, (int target, int parameter, double value), (unsigned int, unsigned int, float),
    (target, parameter, (float)value), _I32 _I32 _F64)
GL_LOOKUP_TEXTURE_PARAMETER(getTexParameterf, glGetTexParameterfv, double, float, _F64)
GL_LOOKUP_TEXTURE_PARAMETER(getSamplerParameteri, glGetSamplerParameteriv, int, int, _I32)
GL_LOOKUP_TEXTURE_PARAMETER(getSamplerParameterf, glGetSamplerParameterfv, double, float, _F64)
GL_OBJECT(sampler, glGenSamplers, glDeleteSamplers)
GL_VALUE(bool, isSampler, unsigned char, glIsSampler, (int sampler), (unsigned int), (sampler), _BOOL, _I32)
GL_VOID(bindSampler, glBindSampler, (int unit, int sampler), (unsigned int, unsigned int), (unit, sampler), _I32 _I32)
GL_VOID(samplerParameterf, glSamplerParameterf, (int sampler, int pname, double param),
    (unsigned int, unsigned int, float), (sampler, pname, (float)param), _I32 _I32 _F64)
GL_VOID(samplerParameteri, glSamplerParameteri, (int sampler, int pname, int param),
    (unsigned int, unsigned int, int), (sampler, pname, param), _I32 _I32 _I32)
GL_LOOKUP_TEXTURE_PARAMETER(getTexParameteri, glGetTexParameteriv, int, int, _I32)
GL_VOID(texParameteri, glTexParameteri, (int target, int parameter, int value), (unsigned int, unsigned int, int),
    (target, parameter, value), _I32 _I32 _I32)
GL_VOID(texImage2D, glTexImage2D, (int target, int level, int internalFormat, int width, int height, int border, int format, int type,
    const unsigned char *pixels), (unsigned int, int, int, int, int, int, unsigned int, unsigned int, const void *),
    (target, level, internalFormat, width, height, border, format, type, pixels), _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _BYTES)
GL_VOID(texImage3D, glTexImage3D, (int target, int level, int internalformat, int width, int height, int depth, int border, int format, int type,
    const unsigned char *pixels, int offset), (unsigned int, int, int, int, int, int, int, unsigned int, unsigned int, const void *),
    (target, level, internalformat, width, height, depth, border, format, type, pixels ? pixels : (const void *)(intptr_t)offset),
    _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _BYTES _I32)
GL_VOID(texSubImage2D, glTexSubImage2D, (int target, int level, int xoffset, int yoffset, int width, int height, int format, int type,
    const unsigned char *pixels, int offset), (unsigned int, int, int, int, int, int, unsigned int, unsigned int, const void *),
    (target, level, xoffset, yoffset, width, height, format, type, pixels ? pixels : (const void *)(intptr_t)offset),
    _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _BYTES _I32)
GL_VOID(texSubImage3D, glTexSubImage3D, (int target, int level, int xoffset, int yoffset, int zoffset, int width, int height, int depth, int format, int type,
    const unsigned char *pixels, int offset), (unsigned int, int, int, int, int, int, int, int, unsigned int, unsigned int, const void *),
    (target, level, xoffset, yoffset, zoffset, width, height, depth, format, type, pixels ? pixels : (const void *)(intptr_t)offset),
    _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _BYTES _I32)
GL_VOID(copyTexImage2D, glCopyTexImage2D, (int target, int level, int internalFormat, int x, int y, int width, int height, int border),
    (unsigned int, int, unsigned int, int, int, int, int, int), (target, level, internalFormat, x, y, width, height, border),
    _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32)
GL_VOID(copyTexSubImage2D, glCopyTexSubImage2D, (int target, int level, int xoffset, int yoffset, int x, int y, int width, int height),
    (unsigned int, int, int, int, int, int, int, int), (target, level, xoffset, yoffset, x, y, width, height), _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32)
GL_VOID(copyTexSubImage3D, glCopyTexSubImage3D, (int target, int level, int xoffset, int yoffset, int zoffset, int x, int y, int width, int height),
    (unsigned int, int, int, int, int, int, int, int, int), (target, level, xoffset, yoffset, zoffset, x, y, width, height),
    _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32)
GL_VOID(framebufferTextureLayer, glFramebufferTextureLayer, (int target, int attachment, int texture, int level, int layer),
    (unsigned int, unsigned int, unsigned int, int, int), (target, attachment, texture, level, layer), _I32 _I32 _I32 _I32 _I32)
GL_VOID(generateMipmap, glGenerateMipmap, (int target), (unsigned int), (target), _I32)
GL_VOID(readPixels, glReadPixels, (int x, int y, int width, int height, int format, int type, unsigned char *pixels),
    (int, int, int, int, unsigned int, unsigned int, void *), (x, y, width, height, format, type, pixels), _I32 _I32 _I32 _I32 _I32 _I32 _BYTES)

GL_OBJECT(buffer, glGenBuffers, glDeleteBuffers)
GL_OBJECT(vertexArray, glGenVertexArrays, glDeleteVertexArrays)
GL_OBJECT(texture, glGenTextures, glDeleteTextures)
GL_OBJECT(query, glGenQueries, glDeleteQueries)
GL_VALUE(bool, isQuery, unsigned char, glIsQuery, (int query), (unsigned int), (query), _BOOL, _I32)
GL_VOID(beginQuery, glBeginQuery, (int target, int query), (unsigned int, unsigned int), (target, query), _I32 _I32)
GL_VOID(endQuery, glEndQuery, (int target), (unsigned int), (target), _I32)
GL_PARAMETER(shader, glGetShaderiv)
GL_PARAMETER(program, glGetProgramiv)
GL_VOID(validateProgram, glValidateProgram, (int program), (unsigned int), ((unsigned int)program), _I32)
GL_VALUE(void *, fenceSync, void *, glFenceSync, (int condition, int flags), (unsigned int, unsigned int),
    ((unsigned int)condition, (unsigned int)flags), _ABSTRACT(openfl_gl_sync), _I32 _I32)
GL_VALUE(int, clientWaitSync, unsigned int, glClientWaitSync, (void *sync, int flags, int timeoutHigh, int timeoutLow),
    (void *, unsigned int, uint64_t), (sync, (unsigned int)flags, ((uint64_t)(uint32_t)timeoutHigh << 32) | (uint32_t)timeoutLow),
    _I32, _ABSTRACT(openfl_gl_sync) _I32 _I32 _I32)
GL_VOID(waitSync, glWaitSync, (void *sync, int flags, int timeoutHigh, int timeoutLow),
    (void *, unsigned int, uint64_t), (sync, (unsigned int)flags, ((uint64_t)(uint32_t)timeoutHigh << 32) | (uint32_t)timeoutLow),
    _ABSTRACT(openfl_gl_sync) _I32 _I32 _I32)
GL_VOID(deleteSync, glDeleteSync, (void *sync), (void *), (sync), _ABSTRACT(openfl_gl_sync))
GL_VALUE(bool, isSync, unsigned char, glIsSync, (void *sync), (void *), (sync), _BOOL, _ABSTRACT(openfl_gl_sync))
GL_VOID(bindBufferBase, glBindBufferBase, (int target, int index, int buffer), (unsigned int, unsigned int, unsigned int),
    ((unsigned int)target, (unsigned int)index, (unsigned int)buffer), _I32 _I32 _I32)
GL_VOID(bindBufferRange, glBindBufferRange, (int target, int index, int buffer, int offset, int size),
    (unsigned int, unsigned int, unsigned int, ptrdiff_t, ptrdiff_t),
    ((unsigned int)target, (unsigned int)index, (unsigned int)buffer, offset, size), _I32 _I32 _I32 _I32 _I32)
GL_VOID(copyBufferSubData, glCopyBufferSubData, (int readTarget, int writeTarget, int readOffset, int writeOffset, int size),
    (unsigned int, unsigned int, ptrdiff_t, ptrdiff_t, ptrdiff_t),
    ((unsigned int)readTarget, (unsigned int)writeTarget, readOffset, writeOffset, size), _I32 _I32 _I32 _I32 _I32)
GL_VOID(beginTransformFeedback, glBeginTransformFeedback, (int primitiveMode), (unsigned int), ((unsigned int)primitiveMode), _I32)
GL_VOID(endTransformFeedback, glEndTransformFeedback, (void), (void), (), _NO_ARG)
GL_VALUE(int, getFragDataLocation, int, glGetFragDataLocation, (int program, const unsigned char *name),
    (unsigned int, const char *), ((unsigned int)program, (const char *)name), _I32, _I32 _BYTES)
GL_VOID(uniformBlockBinding, glUniformBlockBinding, (int program, int block, int binding),
    (unsigned int, unsigned int, unsigned int), ((unsigned int)program, (unsigned int)block, (unsigned int)binding), _I32 _I32 _I32)
GL_VALUE(int, getUniformBlockIndex, unsigned int, glGetUniformBlockIndex, (int program, const unsigned char *name),
    (unsigned int, const char *), ((unsigned int)program, (const char *)name), _I32, _I32 _BYTES)
GL_VOID(polygonOffset, glPolygonOffset, (double factor, double units), (float, float), ((float)factor, (float)units), _F64 _F64)
GL_VOID(sampleCoverage, glSampleCoverage, (double value, bool invert), (float, unsigned char), ((float)value, invert), _F64 _BOOL)
GL_LOG(shader_source, glGetShaderSource)
GL_LOG(shader, glGetShaderInfoLog)
GL_LOG(program, glGetProgramInfoLog)

GL_VOID(drawBuffers, glDrawBuffers, (int count, const unsigned char *buffers),
    (int, const unsigned int *), (count, (const unsigned int *)buffers), _I32 _BYTES)
GL_VOID(readBuffer, glReadBuffer, (int src), (unsigned int), (src), _I32)
GL_VOID(clearBufferfi, glClearBufferfi, (int buffer, int drawbuffer, double depth, int stencil),
    (unsigned int, int, float, int), (buffer, drawbuffer, (float)depth, stencil), _I32 _I32 _F64 _I32)
GL_VOID(clearBufferfv, glClearBufferfv, (int buffer, int drawbuffer, const unsigned char *value),
    (unsigned int, int, const float *), (buffer, drawbuffer, (const float *)value), _I32 _I32 _BYTES)
GL_VOID(clearBufferiv, glClearBufferiv, (int buffer, int drawbuffer, const unsigned char *value),
    (unsigned int, int, const int *), (buffer, drawbuffer, (const int *)value), _I32 _I32 _BYTES)
GL_VOID(clearBufferuiv, glClearBufferuiv, (int buffer, int drawbuffer, const unsigned char *value),
    (unsigned int, int, const unsigned int *), (buffer, drawbuffer, (const unsigned int *)value), _I32 _I32 _BYTES)
GL_VOID(bindFramebuffer, glBindFramebuffer, (int target, int framebuffer),
    (unsigned int, unsigned int), (target, framebuffer), _I32 _I32)
GL_VOID(bindRenderbuffer, glBindRenderbuffer, (int target, int renderbuffer),
    (unsigned int, unsigned int), (target, renderbuffer), _I32 _I32)
GL_VOID(renderbufferStorage, glRenderbufferStorage, (int target, int format, int width, int height),
    (unsigned int, unsigned int, int, int), (target, format, width, height), _I32 _I32 _I32 _I32)
GL_VOID(renderbufferStorageMultisample, glRenderbufferStorageMultisample, (int target, int samples, int format, int width, int height),
    (unsigned int, int, unsigned int, int, int), (target, samples, format, width, height), _I32 _I32 _I32 _I32 _I32)
GL_VOID(framebufferRenderbuffer, glFramebufferRenderbuffer, (int target, int attachment, int renderbufferTarget, int renderbuffer),
    (unsigned int, unsigned int, unsigned int, unsigned int), (target, attachment, renderbufferTarget, renderbuffer), _I32 _I32 _I32 _I32)
GL_VALUE(int, checkFramebufferStatus, unsigned int, glCheckFramebufferStatus, (int target), (unsigned int), (target), _I32, _I32)
GL_VOID(blitFramebuffer, glBlitFramebuffer, (int srcLeft, int srcBottom, int srcRight, int srcTop, int dstLeft, int dstBottom, int dstRight,
    int dstTop, int mask, int filter), (int, int, int, int, int, int, int, int, unsigned int, unsigned int),
    (srcLeft, srcBottom, srcRight, srcTop, dstLeft, dstBottom, dstRight, dstTop, mask, filter),
    _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32)
GL_VALUE(bool, isEnabled, unsigned char, glIsEnabled, (int capability), (unsigned int), (capability), _BOOL, _I32)

GL_OBJECT(framebuffer, glGenFramebuffers, glDeleteFramebuffers)
GL_OBJECT(renderbuffer, glGenRenderbuffers, glDeleteRenderbuffers)

GL_VALUE(bool, isBuffer, unsigned char, glIsBuffer, (int buffer), (unsigned int), (buffer), _BOOL, _I32)
GL_VALUE(bool, isFramebuffer, unsigned char, glIsFramebuffer, (int framebuffer), (unsigned int), (framebuffer), _BOOL, _I32)
GL_VALUE(bool, isProgram, unsigned char, glIsProgram, (int program), (unsigned int), (program), _BOOL, _I32)
GL_VALUE(bool, isRenderbuffer, unsigned char, glIsRenderbuffer, (int renderbuffer), (unsigned int), (renderbuffer), _BOOL, _I32)
GL_VALUE(bool, isShader, unsigned char, glIsShader, (int shader), (unsigned int), (shader), _BOOL, _I32)
GL_VALUE(bool, isTexture, unsigned char, glIsTexture, (int texture), (unsigned int), (texture), _BOOL, _I32)
GL_VALUE(bool, isVertexArray, unsigned char, glIsVertexArray, (int array), (unsigned int), (array), _BOOL, _I32)
GL_PARAMETER(buffer, glGetBufferParameteriv)

GL_VOID(clearStencil, glClearStencil, (int stencil), (int), (stencil), _I32)
GL_VOID(colorMask, glColorMask, (bool red, bool green, bool blue, bool alpha),
    (unsigned char, unsigned char, unsigned char, unsigned char), (red, green, blue, alpha), _BOOL _BOOL _BOOL _BOOL)
GL_VOID(depthMask, glDepthMask, (bool write), (unsigned char), (write), _BOOL)
GL_VOID(depthFunc, glDepthFunc, (int mode), (unsigned int), (mode), _I32)
GL_VOID(scissor, glScissor, (int x, int y, int width, int height), (int, int, int, int), (x, y, width, height), _I32 _I32 _I32 _I32)
GL_VOID(stencilMask, glStencilMask, (int mask), (unsigned int), (mask), _I32)
GL_VOID(stencilFunc, glStencilFunc, (int mode, int reference, int mask),
    (unsigned int, int, unsigned int), (mode, reference, mask), _I32 _I32 _I32)
GL_VOID(stencilFuncSeparate, glStencilFuncSeparate, (int face, int mode, int reference, int mask),
    (unsigned int, unsigned int, int, unsigned int), (face, mode, reference, mask), _I32 _I32 _I32 _I32)
GL_VOID(stencilMaskSeparate, glStencilMaskSeparate, (int face, int mask),
    (unsigned int, unsigned int), (face, mask), _I32 _I32)
GL_VOID(stencilOp, glStencilOp, (int fail, int depthFail, int pass),
    (unsigned int, unsigned int, unsigned int), (fail, depthFail, pass), _I32 _I32 _I32)
GL_VOID(stencilOpSeparate, glStencilOpSeparate, (int face, int fail, int depthFail, int pass),
    (unsigned int, unsigned int, unsigned int, unsigned int), (face, fail, depthFail, pass), _I32 _I32 _I32 _I32)
GL_VOID(frontFace, glFrontFace, (int mode), (unsigned int), (mode), _I32)
GL_VOID(cullFace, glCullFace, (int mode), (unsigned int), (mode), _I32)
GL_VOID(blendEquation, glBlendEquation, (int mode), (unsigned int), (mode), _I32)
GL_VOID(blendFunc, glBlendFunc, (int source, int destination), (unsigned int, unsigned int), (source, destination), _I32 _I32)
GL_VOID(blendColor, glBlendColor, (double red, double green, double blue, double alpha),
    (float, float, float, float), ((float)red, (float)green, (float)blue, (float)alpha), _F64 _F64 _F64 _F64)
GL_VOID(blendEquationSeparate, glBlendEquationSeparate, (int modeRGB, int modeAlpha),
    (unsigned int, unsigned int), (modeRGB, modeAlpha), _I32 _I32)
GL_VOID(blendFuncSeparate, glBlendFuncSeparate, (int srcRGB, int dstRGB, int srcAlpha, int dstAlpha),
    (unsigned int, unsigned int, unsigned int, unsigned int), (srcRGB, dstRGB, srcAlpha, dstAlpha), _I32 _I32 _I32 _I32)
GL_VOID(uniform4fv, glUniform4fv, (int location, int count, const unsigned char *values),
    (int, int, const float *), (location, count, (const float *)values), _I32 _I32 _BYTES)
GL_VOID(framebufferTexture2D, glFramebufferTexture2D, (int target, int attachment, int textureTarget, int texture, int level),
    (unsigned int, unsigned int, unsigned int, unsigned int, int), (target, attachment, textureTarget, texture, level), _I32 _I32 _I32 _I32 _I32)
GL_VOID(compressedTexImage2D, glCompressedTexImage2D, (int target, int level, int format, int width, int height, int border, int length,
    const unsigned char *pixels), (unsigned int, int, unsigned int, int, int, int, int, const void *),
    (target, level, format, width, height, border, length, pixels), _I32 _I32 _I32 _I32 _I32 _I32 _I32 _BYTES)
GL_VALUE(int, getAttribLocation, int, glGetAttribLocation, (int program, const unsigned char *name),
    (unsigned int, const char *), (program, (const char *)name), _I32, _I32 _BYTES)
GL_VOID(finish, glFinish, (void), (void), (), _NO_ARG)
GL_VOID(hint, glHint, (int target, int mode), (unsigned int, unsigned int), (target, mode), _I32 _I32)
GL_VOID(lineWidth, glLineWidth, (double width), (float), ((float)width), _F64)
GL_VOID(pixelStorei, glPixelStorei, (int parameter, int value), (unsigned int, int), (parameter, value), _I32 _I32)
GL_VOID(flush, glFlush, (void), (void), (), _NO_ARG)
