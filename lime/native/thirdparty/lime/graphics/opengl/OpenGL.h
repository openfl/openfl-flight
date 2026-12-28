#ifndef LIME_GRAPHICS_OPENGL_OPENGL_H
#define LIME_GRAPHICS_OPENGL_OPENGL_H

/*
	lime-flight's stand-in for Lime's OpenGL.h, for the texture frames of Lime's VideoDecoder.cpp only.

	Lime links OpenGL and reaches it through SDL. lime-flight's OpenGL contexts are made by Flight's SDL host, so the
	few calls the decoder makes are resolved at run time on the context current on the reading thread
	(OpenGLBindings::Init): through SDL where Flight's host exports it, otherwise EGL or GLX, as native/stage3d does.
*/

#include <stddef.h>

typedef unsigned int GLenum;
typedef unsigned int GLuint;
typedef int GLint;
typedef int GLsizei;
typedef unsigned char GLubyte;
typedef void GLvoid;

#ifndef GL_VERSION
#define GL_VERSION 0x1F02
#endif
#define GL_TEXTURE_2D 0x0DE1
#define GL_TEXTURE_BINDING_2D 0x8069
#define GL_TEXTURE_MIN_FILTER 0x2801
#define GL_TEXTURE_MAG_FILTER 0x2800
#define GL_TEXTURE_WRAP_S 0x2802
#define GL_TEXTURE_WRAP_T 0x2803
#define GL_LINEAR 0x2601
#define GL_CLAMP_TO_EDGE 0x812F
#define GL_RGBA 0x1908
#define GL_UNSIGNED_BYTE 0x1401

namespace lime {

	struct VideoGLFunctions {

		void (*BindBuffer) (GLenum target, GLuint buffer);
		void (*BindTexture) (GLenum target, GLuint texture);
		void (*DeleteTextures) (GLsizei n, const GLuint* textures);
		void (*GenTextures) (GLsizei n, GLuint* textures);
		void (*GetIntegerv) (GLenum name, GLint* data);
		const GLubyte* (*GetString) (GLenum name);
		void (*PixelStorei) (GLenum name, GLint param);
		void (*TexImage2D) (GLenum target, GLint level, GLint internalFormat, GLsizei width, GLsizei height, GLint border, GLenum format, GLenum type, const void* pixels);
		void (*TexParameteri) (GLenum target, GLenum name, GLint param);
		void (*TexSubImage2D) (GLenum target, GLint level, GLint x, GLint y, GLsizei width, GLsizei height, GLenum format, GLenum type, const void* pixels);

	};

	extern VideoGLFunctions videoGL;

	// The OpenGL context current on this thread, as SDL_GL_GetCurrentContext gives it, or null
	void* VideoGLCurrentContext ();

}

#define glBindBuffer lime::videoGL.BindBuffer
#define glBindTexture lime::videoGL.BindTexture
#define glDeleteTextures lime::videoGL.DeleteTextures
#define glGenTextures lime::videoGL.GenTextures
#define glGetIntegerv lime::videoGL.GetIntegerv
#define glGetString lime::videoGL.GetString
#define glPixelStorei lime::videoGL.PixelStorei
#define glTexImage2D lime::videoGL.TexImage2D
#define glTexParameteri lime::videoGL.TexParameteri
#define glTexSubImage2D lime::videoGL.TexSubImage2D

#endif
