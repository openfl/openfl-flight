package lime.graphics.opengl;

#if (js && html5 && !doc_gen)
@:native("WebGLSync")
extern class GLSync {}
#else
typedef GLSync = Dynamic;
#end
