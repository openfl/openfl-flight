/*
	lime-flight: the OpenGL calls of Lime's VideoDecoder.cpp texture frames, resolved at run time (see OpenGL.h), and
	the groups of lime-flight's window contexts, which Lime's OpenGLShareGroups keeps for its own windows.
*/

#include "OpenGL.h"
#include "OpenGLBindings.h"
#include "OpenGLShareGroups.h"

#include <mutex>

#ifdef _WIN32
#include <windows.h>
#else
#include <dlfcn.h>
#endif

namespace lime {

	VideoGLFunctions videoGL = {};

	typedef void* (*GetProc) (const char* name);
	typedef void* (*GetCurrentContext) ();

	// What looks up the decoder's OpenGL calls, and what gives the context current on this thread
	struct GLLoader {

		GetProc getProc;
		GetCurrentContext getCurrentContext;

	};

	#ifndef _WIN32
	static void* glxLibrary = 0;

	static void* GlxGetProc (const char* name) {

		typedef void* (*GlxGetProcAddress) (const unsigned char*);
		static GlxGetProcAddress getProc = glxLibrary ? (GlxGetProcAddress)dlsym (glxLibrary, "glXGetProcAddressARB") : 0;
		void* address = getProc ? getProc ((const unsigned char*)name) : 0;
		return address ? address : dlsym (glxLibrary, name);

	}
	#endif

	// SDL's own lookup where Flight's host exports it; otherwise the platform's, as native/stage3d falls back to it
	// when the desktop package links SDL with hidden visibility: EGL where its context is current, then GLX
	static GLLoader FindLoader () {

		GLLoader loader = { 0, 0 };
		#ifdef _WIN32
		HMODULE module = GetModuleHandleW (L"SDL3.dll");
		if (!module) module = GetModuleHandleW (NULL);
		if (module) {

			loader.getProc = (GetProc)GetProcAddress (module, "SDL_GL_GetProcAddress");
			loader.getCurrentContext = (GetCurrentContext)GetProcAddress (module, "SDL_GL_GetCurrentContext");

		}
		#else
		loader.getProc = (GetProc)dlsym (RTLD_DEFAULT, "SDL_GL_GetProcAddress");
		loader.getCurrentContext = (GetCurrentContext)dlsym (RTLD_DEFAULT, "SDL_GL_GetCurrentContext");
		if (loader.getProc && loader.getCurrentContext) return loader;

		#ifndef __APPLE__
		void* egl = dlopen ("libEGL.so.1", RTLD_LAZY | RTLD_LOCAL);
		if (egl) {

			GetCurrentContext current = (GetCurrentContext)dlsym (egl, "eglGetCurrentContext");
			if (current && current ()) {

				loader.getProc = (GetProc)dlsym (egl, "eglGetProcAddress");
				loader.getCurrentContext = current;
				if (loader.getProc) return loader;

			}

		}

		glxLibrary = dlopen ("libGL.so.1", RTLD_LAZY | RTLD_LOCAL);
		if (glxLibrary) {

			loader.getCurrentContext = (GetCurrentContext)dlsym (glxLibrary, "glXGetCurrentContext");
			loader.getProc = loader.getCurrentContext ? GlxGetProc : 0;

		}
		#endif
		#endif
		if (!loader.getProc || !loader.getCurrentContext) loader.getProc = 0, loader.getCurrentContext = 0;
		return loader;

	}

	// Found once a context is current, as EGL's is only known then
	static GLLoader loader = { 0, 0 };
	static std::mutex loaderMutex;

	static const GLLoader& GetLoader () {

		std::lock_guard<std::mutex> lock (loaderMutex);
		if (!loader.getCurrentContext) loader = FindLoader ();
		return loader;

	}

	void* VideoGLCurrentContext () {

		const GLLoader& found = GetLoader ();
		return found.getCurrentContext ? found.getCurrentContext () : 0;

	}

	bool OpenGLBindings::Init () {

		const GLLoader& sdl = GetLoader ();
		if (!sdl.getProc || !sdl.getCurrentContext ()) return false;
		if (videoGL.TexSubImage2D) return true;

		// The entry points are the same for every context SDL makes here, so they are resolved once
		VideoGLFunctions functions = {};
		functions.BindBuffer = (void (*) (GLenum, GLuint))sdl.getProc ("glBindBuffer");
		functions.BindTexture = (void (*) (GLenum, GLuint))sdl.getProc ("glBindTexture");
		functions.DeleteTextures = (void (*) (GLsizei, const GLuint*))sdl.getProc ("glDeleteTextures");
		functions.GenTextures = (void (*) (GLsizei, GLuint*))sdl.getProc ("glGenTextures");
		functions.GetIntegerv = (void (*) (GLenum, GLint*))sdl.getProc ("glGetIntegerv");
		functions.GetString = (const GLubyte* (*) (GLenum))sdl.getProc ("glGetString");
		functions.PixelStorei = (void (*) (GLenum, GLint))sdl.getProc ("glPixelStorei");
		functions.TexImage2D = (void (*) (GLenum, GLint, GLint, GLsizei, GLsizei, GLint, GLenum, GLenum, const void*))sdl.getProc ("glTexImage2D");
		functions.TexParameteri = (void (*) (GLenum, GLenum, GLint))sdl.getProc ("glTexParameteri");
		functions.TexSubImage2D = (void (*) (GLenum, GLint, GLint, GLint, GLsizei, GLsizei, GLenum, GLenum, const void*))sdl.getProc ("glTexSubImage2D");

		if (!functions.BindBuffer || !functions.BindTexture || !functions.DeleteTextures || !functions.GenTextures
			|| !functions.GetIntegerv || !functions.GetString || !functions.PixelStorei || !functions.TexImage2D
			|| !functions.TexParameteri || !functions.TexSubImage2D) return false;

		videoGL = functions;
		return true;

	}

}

extern "C" {

	// lime._internal.flight.GLShareGroups, while video is in use: the current context is one of `group`'s
	void lime_video_gl_current_group (int group) {

		lime::OpenGLShareGroups::Set (lime::VideoGLCurrentContext (), group);

	}

	// `group`'s last window has gone
	void lime_video_gl_group_gone (int group) {

		lime::OpenGLShareGroups::Gone (group);

	}

}
