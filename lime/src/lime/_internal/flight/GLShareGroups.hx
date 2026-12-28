package lime._internal.flight;

/**
	The groups of lime-flight's desktop windows whose OpenGL contexts share textures, as Lime's native library records
	the contexts it makes (OpenGLShareGroups). Flight's SDL host shares a new window's context with the one current as
	it is made, and makes the new one current. Only video reads them, to free a texture frame on a context that shares
	it: while a decoder is in use (`listener`), each window says which group is current, and the last window of a group
	that it has gone.
**/
@:noCompletion
class GLShareGroups
{
	@:allow(lime._internal.flight.VideoDecoders)
	private static var listener:Null<GLShareGroupListener>;

	private static var nextGroup = 1;
	private static var current:Null<Int>;
	private static final sizes = new Map<Int, Int>();

	/** The group of a window's context as it is made: the current one's, or a new one **/
	public static function contextMade():Int
	{
		final group = current ?? nextGroup++;
		sizes.set(group, (sizes.get(group) ?? 0) + 1);
		current = group;
		return group;
	}

	/** A window's context, in `group`, is current **/
	public static function contextCurrent(group:Int):Void
	{
		current = group;
		listener?.current(group);
	}

	/** A window's context, in `group`, has gone, or was lost **/
	public static function contextGone(group:Int):Void
	{
		if (current == group) current = null;
		final size = (sizes.get(group) ?? 1) - 1;
		if (size > 0)
		{
			sizes.set(group, size);
			return;
		}
		sizes.remove(group);
		listener?.gone(group);
	}

	/** The group current now, for a listener that starts with a context already current **/
	@:allow(lime._internal.flight.VideoDecoders)
	private static function currentGroup():Null<Int>
	{
		return current;
	}
}

typedef GLShareGroupListener =
{
	function current(group:Int):Void;
	function gone(group:Int):Void;
}
