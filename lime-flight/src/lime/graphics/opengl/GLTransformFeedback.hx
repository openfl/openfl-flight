package lime.graphics.opengl;

#if (js && html5 && !doc_gen)
@:native("WebGLTransformFeedback")
extern class GLTransformFeedback {}
#else
typedef GLTransformFeedback = Dynamic;
#end
