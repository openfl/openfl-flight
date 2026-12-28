#ifndef LIME_GRAPHICS_OPENGL_OPENGL_BINDINGS_H
#define LIME_GRAPHICS_OPENGL_OPENGL_BINDINGS_H

/* lime-flight's stand-in for Lime's OpenGLBindings.h, for VideoDecoder.cpp's texture frames (see OpenGL.h) */

namespace lime {

	class OpenGLBindings {

		public:

			// Resolves the decoder's OpenGL calls where a context is current; false where none is, or SDL can't be found
			static bool Init ();

	};

}

#endif
