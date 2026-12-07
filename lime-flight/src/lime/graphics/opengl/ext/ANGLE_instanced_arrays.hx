package lime.graphics.opengl.ext;

#if (js && html5 && !display)
@:keep
@:native("ANGLE_instanced_arrays")
@:noCompletion extern class ANGLE_instanced_arrays
{
	public var VERTEX_ATTRIB_ARRAY_DIVISOR_ANGLE:Int;
	public function drawArraysInstancedANGLE(mode:Int, first:Int, count:Int, primcount:Int):Void;
	public function drawElementsInstancedANGLE(mode:Int, count:Int, type:Int, offset:Int, primcount:Int):Void;
	public function vertexAttribDivisorANGLE(index:Int, divisor:Int):Void;
}
#elseif (openfl_flight_native_host && (hl || cpp))
import lime.graphics.OpenGLRenderContext;

@:keep
@:noCompletion class ANGLE_instanced_arrays
{
	public var VERTEX_ATTRIB_ARRAY_DIVISOR_ANGLE = 0x88FE;
	private final context:OpenGLRenderContext;

	@:noCompletion private function new(context:OpenGLRenderContext)
	{
		this.context = context;
	}

	public function drawArraysInstancedANGLE(mode:Int, first:Int, count:Int, primcount:Int):Void
		context.drawArraysInstanced(mode, first, count, primcount);

	public function drawElementsInstancedANGLE(mode:Int, count:Int, type:Int, offset:Int, primcount:Int):Void
		context.drawElementsInstanced(mode, count, type, offset, primcount);

	public function vertexAttribDivisorANGLE(index:Int, divisor:Int):Void
		context.vertexAttribDivisor(index, divisor);
}
#end
