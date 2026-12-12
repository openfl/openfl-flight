package openfl.utils._internal;

#if macro
import haxe.macro.Compiler;
import haxe.macro.Context;
import haxe.macro.Expr;

/** Defers Flixel 6.2.1's software text update until its layout has allocated the bitmap. **/
@:noCompletion
class FlixelBitmapTextMacro
{
	public static function configure():Void
	{
		if (Context.definedValue("flixel") == "6.2.1")
			Compiler.addGlobalMetadata("flixel.text.FlxBitmapText",
				"@:build(openfl.utils._internal.FlixelBitmapTextMacro.build())", false, true, false);
	}

	public static macro function build():Array<Field>
	{
		final fields = Context.getBuildFields();
		for (field in fields)
		{
			if (field.name != "updateTextBitmap") continue;
			switch (field.kind)
			{
				case FFun({expr: {expr: EBlock(statements)}}) if (statements.length > 0):
					switch (statements[0].expr)
					{
						case ECall({expr: EConst(CIdent("computeTextSize"))}, []):
							final layout = statements[0];
							statements[0] = macro {
								// The layout's width getter can reenter checkPendingChanges.
								final queuedPixels = pendingPixelsChange;
								pendingPixelsChange = false;
								try
								{
									$layout;
								}
								catch (error:haxe.Exception)
								{
									pendingPixelsChange = queuedPixels || pendingPixelsChange;
									throw error;
								}
								pendingPixelsChange = queuedPixels || pendingPixelsChange;
							};
						default:
					}
				default:
			}
		}
		return fields;
	}
}
#end
