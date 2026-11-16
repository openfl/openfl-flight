package harness;

#if macro
import haxe.macro.Context;
import haxe.macro.Expr;

/** Select registrations before scenario classes are typed, so unrelated packages stay unloaded. */
class ScenarioRegistration {
	public static function build():Array<Field> {
		var fields = Context.getBuildFields();
		var packages = selection("harness_package");
		var scenarios = selection("harness_scenario");
		for (field in fields) {
			if (field.name != "all") continue;
			switch (field.kind) {
				case FFun(fn):
					fn.expr = select(fn.expr, packages, scenarios);
				default:
					Context.fatalError("Scenario registration must be a function", field.pos);
			}
		}
		return fields;
	}

	private static function selection(define:String):Array<String> {
		var value = Context.definedValue(define);
		return value == null || value == "all" ? [] : value.split(",").map(StringTools.trim);
	}

	private static function group(name:String):String {
		// These geometry fixtures construct a Stage/Sprite and need the display port too.
		return switch (name) {
			case "geom/transform", "geom/perspective-projection": "geom-display";
			default: name.split("/")[0];
		}
	}

	private static function select(expr:Expr, packages:Array<String>, scenarios:Array<String>):Expr {
		return switch (expr.expr) {
			case EBlock(expressions):
				{expr: EBlock(expressions.map(function(item) return select(item, packages, scenarios))), pos: expr.pos};
			case EReturn(values):
				switch (values.expr) {
					case EArrayDecl(entries):
						var names = entries.map(nameOf);
						var groups = names.map(group);
						for (requested in packages) {
							if (groups.indexOf(requested) < 0)
								Context.fatalError('Unknown harness_package "$requested"', expr.pos);
						}
						for (requested in scenarios) {
							if (names.indexOf(requested) < 0)
								Context.fatalError('Unknown harness_scenario "$requested"', expr.pos);
						}
						var selected = entries.filter(function(entry) {
							var name = nameOf(entry);
							return (packages.length == 0 || packages.indexOf(group(name)) >= 0)
								&& (scenarios.length == 0 || scenarios.indexOf(name) >= 0);
						});
						if (selected.length == 0) Context.fatalError("Harness selection contains no scenarios", expr.pos);
						{expr: EReturn({expr: EArrayDecl(selected), pos: values.pos}), pos: expr.pos};
					default:
						Context.fatalError("Scenario registration must return an array literal", expr.pos);
				}
			default:
				Context.fatalError("Unexpected scenario registration expression", expr.pos);
		}
	}

	private static function nameOf(entry:Expr):String {
		switch (entry.expr) {
			case EObjectDecl(fields):
				for (field in fields) {
					if (field.field == "name") {
						switch (field.expr.expr) {
							case EConst(CString(value)): return value;
							default:
						}
					}
				}
			default:
		}
		return Context.fatalError("Scenario registration needs a literal name", entry.pos);
	}
}
#end
