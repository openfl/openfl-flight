package lime._internal.flight;

@:noCompletion
class DesktopWindowCreationError extends haxe.Exception
{
	public final detail:Null<String>;

	public function new(message:String, detail:Null<String> = null)
	{
		super(message);
		this.detail = detail;
	}
}
