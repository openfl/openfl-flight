package lime.system;

#if (!lime_doc_gen || android)
#if (!android || !lime_cffi || macro)

#if macro
import haxe.macro.Context;
import haxe.macro.Expr;
#end
#if !lime_doc_gen
#if target.threaded
import sys.thread.Thread;
#elseif cpp
import cpp.vm.Thread;
#elseif neko
import neko.vm.Thread;
#end
#end

/** Java invocation helpers and the portable behavior when the JNI backend is disabled. **/
#if !lime_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
class JNI
{
	public static function callMember(method:Dynamic, jobject:Dynamic, a:Array<Dynamic>):Dynamic
	{
		return Reflect.callMethod(null, method, [jobject].concat(a));
	}

	public static function callStatic(method:Dynamic, a:Array<Dynamic>):Dynamic
	{
		return Reflect.callMethod(null, method, a);
	}

	public static function createMemberField(className:String, memberName:String, signature:String):JNIMemberField
	{
		return new JNIMemberField(null);
	}

	public static function createMemberMethod(className:String, memberName:String, signature:String, useArray:Bool = false, quietFail:Bool = false):Dynamic
	{
		return null;
	}

	public static function createStaticField(className:String, memberName:String, signature:String):JNIStaticField
	{
		return new JNIStaticField(null);
	}

	public static function createStaticMethod(className:String, memberName:String, signature:String, useArray:Bool = false, quietFail:Bool = false):Dynamic
	{
		return null;
	}

	public static function getEnv():Dynamic
	{
		return null;
	}

	public static function postUICallback(callback:Void->Void):Void
	{
		callback();
	}
}

#if !lime_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
class JNIMemberField
{
	public function new(field:Dynamic) {}
	public function get(jobject:Dynamic):Dynamic return null;
	public function set(jobject:Dynamic, value:Dynamic):Dynamic return value;
}

#if !lime_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
class JNIStaticField
{
	public function new(field:Dynamic) {}
	public function get():Dynamic return null;
	public function set(value:Dynamic):Dynamic return value;
}

#if !lime_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
class JNIMethod
{
	public function new(method:Dynamic) {}
	public function callMember(args:Array<Dynamic>):Dynamic return null;
	public function callStatic(args:Array<Dynamic>):Dynamic return null;

	public function getMemberMethod(useArray:Bool):Dynamic
	{
		return useArray ? callMember : Reflect.makeVarArgs(callMember);
	}

	public function getStaticMethod(useArray:Bool):Dynamic
	{
		return useArray ? callStatic : Reflect.makeVarArgs(callStatic);
	}
}
/**
	Most times a Java class calls a Haxe function, it does so on the UI thread,
	which can lead to thread-related errors. These errors can be avoided by
	switching back to the main thread before executing any code.

	Usage:

	```haxe
	class MyClass implements JNISafety
	{
		@:runOnMainThread
		public function callbackFunction(data:Dynamic):Void
		{
			// Code here is guaranteed to run on Haxe's main thread. It's safe
			// to call `callbackFunction` via JNI.
		}

		public function notACallbackFunction():Void
		{
			// Code here will run on whichever thread calls the function. It may
			// not be safe to call `notACallbackFunction` via JNI.
		}
	}
	```
**/
// Haxe 3 can't parse "target.threaded" inside parentheses.
#if !(doc_gen || macro)
#if target.threaded
@:autoBuild(lime.system.JNI.JNISafetyTools.build())
#elseif (cpp || neko)
@:autoBuild(lime.system.JNI.JNISafetyTools.build())
#end
#end
interface JNISafety {}

#if !doc_gen
class JNISafetyTools
{
	#if target.threaded
	private static var mainThread:Thread = Thread.current();
	#elseif (cpp || neko)
	private static var mainThread:Thread = Thread.current();
	#end

	/**
		@return Whether the calling function is being run on the main thread.
	**/
	public static inline function onMainThread():Bool
	{
		#if target.threaded
		return Thread.current() == mainThread;
		#elseif (cpp || neko)
		return Thread.current() == mainThread;
		#else
		return true;
		#end
	}

	public static macro function build():Array<Field>
	{
		var fields:Array<Field> = Context.getBuildFields();

		#if macro
		for (field in fields)
		{
			// Don't modify constructors.
			if (field.name == "new")
			{
				continue;
			}

			// Don't modify functions lacking `@:runOnMainThread`.
			if (field.meta == null || !Lambda.exists(field.meta,
				function(meta) return meta.name == ":runOnMainThread"))
			{
				continue;
			}

			switch (field.kind)
			{
				case FFun(f):
					// The function needs to call itself and can't be inline.
					field.access.remove(AInline);

					// Make sure there's no return value.
					switch (f.ret)
					{
						case macro:Void:
							// Good to go.
						case null:
							f.ret = macro:Void;
						default:
							Context.error("Expected return type Void, got "
								+ new haxe.macro.Printer().printComplexType(f.ret) + ".", field.pos);
					}

					var args:Array<Expr> = [];
					for (arg in f.args)
					{
						args.push(macro $i{arg.name});

						// Account for an unlikely edge case.
						if (arg.name == field.name)
							Context.error('${field.name}() should not take an argument named ${field.name}.', field.pos);
					}

					// Check the thread before running the function.
					f.expr = macro
						if (!lime.system.JNI.JNISafetyTools.onMainThread())
							haxe.MainLoop.runInMainThread($i{field.name}.bind($a{args}))
						else
							${f.expr};
				default:
			}
		}
		#end

		return fields;
	}
}
#end
#end
#end
