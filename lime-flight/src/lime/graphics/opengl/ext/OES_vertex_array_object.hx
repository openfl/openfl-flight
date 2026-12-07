package lime.graphics.opengl.ext;

#if (js && html5 && !display)
@:keep
@:native("OES_vertex_array_object")
@:noCompletion extern class OES_vertex_array_object
{
	public var VERTEX_ARRAY_BINDING_OES:Int;
	public function createVertexArrayOES():Dynamic;
	public function deleteVertexArrayOES(arrayObject:Dynamic):Void;
	public function isVertexArrayOES(arrayObject:Dynamic):Bool;
	public function bindVertexArrayOES(arrayObject:Dynamic):Void;
}
#elseif (openfl_flight_native_host && (hl || cpp))
import lime.graphics.OpenGLRenderContext;

@:keep
@:noCompletion class OES_vertex_array_object
{
	public var VERTEX_ARRAY_BINDING_OES = 0x85B5;
	private final context:OpenGLRenderContext;

	@:noCompletion private function new(context:OpenGLRenderContext)
	{
		this.context = context;
	}

	public function createVertexArrayOES():Dynamic return context.createVertexArray();
	public function deleteVertexArrayOES(arrayObject:Dynamic):Void context.deleteVertexArray(cast arrayObject);
	public function isVertexArrayOES(arrayObject:Dynamic):Bool return context.isVertexArray(cast arrayObject);
	public function bindVertexArrayOES(arrayObject:Dynamic):Void context.bindVertexArray(cast arrayObject);
}
#end
