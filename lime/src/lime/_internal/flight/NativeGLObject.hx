package lime._internal.flight;

#if (openfl_flight_native_host && (hl || cpp))
/** An OpenGL name associated with its owning context and object namespace. **/
@:noCompletion
@:allow(lime._internal.flight.NativeGLCommands)
class NativeGLObject
{
	private final id:Int;
	private final type:NativeGLObjectType;
	private var refs:Array<NativeGLObject>;
	private final owner:NativeGLCommands;
	private var deletionRequested = false;
	@:allow(lime.graphics.opengl.GLObject)
	private var limeObject:Dynamic;

	private function new(owner:NativeGLCommands, type:NativeGLObjectType, id:Int)
	{
		this.owner = owner;
		this.type = type;
		this.id = id;
	}
}

enum abstract NativeGLObjectType(Int) to Int
{
	var PROGRAM = 1;
	var SHADER = 2;
	var BUFFER = 3;
	var TEXTURE = 4;
	var FRAMEBUFFER = 5;
	var RENDERBUFFER = 6;
	var VERTEX_ARRAY_OBJECT = 7;
	var SAMPLER = 8;
	var QUERY = 9;
	var TRANSFORM_FEEDBACK = 10;
}
#end
