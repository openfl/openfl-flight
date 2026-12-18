package flighthost;

#if macro
import haxe.macro.Context;
import haxe.macro.Expr;
import haxe.macro.Type;

using haxe.macro.Tools;

class EventMacro
{
	public static function alias():Type
	{
		return switch (Context.getLocalType())
		{
			case TInst(_, [parameter]):
				TPath({pack: ["flighthost"], name: "Event", params: [TPType(parameter.toComplexType())]}).toType();
			default:
				Context.error("Event requires a listener type.", Context.currentPos());
		};
	}

	public static function build()
	{
		var typeArgs;
		var typeResult;

		switch (Context.follow(Context.getLocalType()))
		{
			case TInst(_, [Context.follow(_) => TFun(args, result)]):
				typeArgs = args;
				typeResult = result;

			case TInst(localType, _):
				Context.fatalError("Invalid number of type parameters for " + localType.toString(), Context.currentPos());
				return null;

			default:
				throw false;
		}

		var typeParam = TFun(typeArgs, typeResult);
		var typeString = "";

		if (typeArgs.length == 0)
		{
			typeString = "Void->";
		}
		else
		{
			for (arg in typeArgs)
			{
				typeString += arg.t.toString() + "->";
			}
		}

		typeString += typeResult.toString();
		typeString = StringTools.replace(typeString, "->", "_");
		typeString = StringTools.replace(typeString, ".", "_");
		typeString = StringTools.replace(typeString, "<", "_");
		typeString = StringTools.replace(typeString, ">", "_");

		var name = "_Event_" + typeString;

		try
		{
			Context.getType("flighthost." + name);
		}
		catch (e:Dynamic)
		{
			var pos = Context.currentPos();
			var fields = Context.getBuildFields();

			var args:Array<FunctionArg> = [];
			var argName, argNames = [];

			for (i in 0...typeArgs.length)
			{
				if (i == 0)
				{
					argName = "a";
				}
				else
				{
					argName = "a" + i;
				}

				argNames.push(Context.parse(argName, pos));
				args.push({name: argName, type: typeArgs[i].t.toComplexType()});
			}

			#if (lime >= "8.4.0-rc.1")
			var dispatchListeners = macro
				{
					var listeners = __listeners;
					var repeat = __repeat;
					var i = 0;
					// Once listeners that added themselves again, with how many copies they added
					var readded:Array<Dynamic> = null;
					var readdedCopies:Array<Int> = null;

					while (i < listeners.length)
					{
						var listener = listeners[i];

						// A once listener that adds itself again asks for the next dispatch, not this one
						if (readded != null && __takeCopy(readded, readdedCopies, cast listener))
						{
							i++;
							continue;
						}

						var once = !repeat[i];
						var previous = null;
						var next = null;
						var priority = 0;
						var copies = 0;

						// A once listener stops being a listener before it is called, so neither a
						// dispatch from inside it nor an exception from it can reach it again
						if (once)
						{
							previous = (i > 0) ? listeners[i - 1] : null;
							priority = __priorities[i];
							__removeAt(i);
							next = (i < listeners.length) ? listeners[i] : null;
							copies = __countOf(cast listener);
						}

						var edits = __edits;

						listener($a{argNames});

						if (__edits == edits)
						{
							// A once listener's place has already been taken by the one after it
							if (!once) i++;
						}
						else if (once)
						{
							var added = __countOf(cast listener) - copies;

							if (added > 0)
							{
								if (readded == null)
								{
									readded = [];
									readdedCopies = [];
								}

								readded.push(listener);
								readdedCopies.push(added);
							}

							// The listener added or removed listeners: carry on from the one that was
							// after it, or after the one that was before it
							var index = (next != null) ? __indexOf(cast next, i) : -1;

							if (index < 0 && previous != null)
							{
								index = __indexOf(cast previous, i);
								if (index >= 0) index++;
							}

							if (index < 0)
							{
								// Neither is left: skip those added ahead of it, which have a higher priority
								index = 0;
								while (index < listeners.length && __priorities[index] > priority) index++;
							}

							i = index;
						}
						else
						{
							// When it was removed, the listener after it has already moved into its place
							var index = __indexOf(cast listener, i);
							if (index >= 0) i = index + 1;
						}

						if (canceled)
						{
							break;
						}
					}
				};

			// Keep listener exceptions on the original dispatch path without a cleanup wrapper.
			var dispatch = macro
				{
					__timestamp = lime.system.System.getTimer();
					canceled = false;
					$dispatchListeners;
				};

			var timestampDispatch = macro
				{
					__timestamp = timestamp;
					canceled = false;
					$dispatchListeners;
				};

			#else
			var dispatch = macro
				{
					canceled = false;

					var listeners = __listeners;
					var repeat = __repeat;
					var i = 0;

					while (i < listeners.length)
					{
						listeners[i]($a{argNames});

						if (!repeat[i])
						{
							this.remove(cast listeners[i]);
						}
						else
						{
							i++;
						}

						if (canceled)
						{
							break;
						}
					}
				}

			#end
			var i = 0;
			var field;

			while (i < fields.length)
			{
				field = fields[i];

				if (field.name == "__listeners" || field.name == "dispatch" #if (lime >= "8.4.0-rc.1") || field.name == "__dispatchWithTimestamp" #end)
				{
					fields.remove(field);
				}
				else
				{
					i++;
				}
			}

			fields.push(
				{
					name: "__listeners",
					access: [APublic],
					kind: FVar(TPath({pack: [], name: "Array", params: [TPType(typeParam.toComplexType())]})),
					pos: pos
				});
			fields.push(
				{
					name: "dispatch",
					access: [APublic],
					kind: FFun(
						{
							args: args,
							expr: dispatch,
							params: [],
							ret: macro:Void
						}),
					pos: pos
				});

			#if (lime >= "8.4.0-rc.1")
			fields.push(
				{
					name: "__dispatchWithTimestamp",
					access: [APublic],
					kind: FFun(
						{
							args: [
								{name: "timestamp", type: macro :Int}].concat(args),
							expr: timestampDispatch,
							params: [],
							ret: macro :Void
						}),
					meta: [
						{name: ":dox", params: [macro hide], pos: pos},
						{name: ":noCompletion", pos: pos}
					],
					pos: pos
				});
			#end

			var meta:Array<MetadataEntry> = [
				{name: ":dox", params: [macro hide], pos: pos},
				{name: ":noCompletion", pos: pos}
			];

			#if !lime_debug
			meta.push({name: ":fileXml", params: [macro 'tags="haxe,release"'], pos: pos});
			meta.push({name: ":noDebug", pos: pos});
			#end

			Context.defineType(
				{
					pos: pos,
					pack: ["flighthost"],
					name: name,
					kind: TDClass(),
					fields: fields,
					params: [
						{name: "T"}],
					meta: meta
				});
		}

		return TPath({pack: ["flighthost"], name: name, params: [TPType(typeParam.toComplexType())]}).toType();
	}
}
#end
