import haxe.macro.Context;
import haxe.macro.Type;
import haxe.macro.TypedExprTools;
import haxe.macro.TypeTools;

class LegacyFlightUses {
  static function path(type:BaseType):String return type.pack.concat([type.name]).join(".");
  static function ownerOf(type:Type):Null<String> {
    return switch (type) {
      case TType(ref, _): path(ref.get());
      case TInst(ref, _): path(ref.get());
      case TAbstract(ref, _): path(ref.get());
      case TEnum(ref, _): path(ref.get());
      case TMono(ref): ref.get() == null ? null : ownerOf(ref.get());
      case TLazy(resolve): ownerOf(resolve());
      default: null;
    };
  }
  public static function install(output:String):Void {
    var sites = new Map<String,Bool>();
    Context.onAfterTyping(function(modules) {
      function scan(expression:TypedExpr):Void {
        var pair = switch (expression.expr) {
          case TField(subject, access):
            switch (access) {
              case FInstance(ref, _, field): [path(ref.get()), field.get().name];
              case FStatic(ref, field): [path(ref.get()), field.get().name];
              case FAnon(field): [ownerOf(subject.t), field.get().name];
              case FClosure(owner, field): [owner == null ? ownerOf(subject.t) : path(owner.c.get()), field.get().name];
              case FEnum(ref, field): [path(ref.get()), field.name];
              default: null;
            }
          case TNew(ref, _, _): [path(ref.get()), "new"];
          default: null;
        };
        if (pair != null && pair[0] != null && StringTools.startsWith(pair[0], "flight.")) {
          var position = Context.getPosInfos(expression.pos);
          var file = position.file;
          for (prefix in ["src/openfl/", "test/harness/"]) {
            var index = file.indexOf(prefix);
            if (index >= 0) {
              var source = sys.io.File.getContent(file);
              var line = source.substr(0, position.min).split("\n").length;
              sites.set(pair.join(".") + "\t" + file.substr(index) + "\t" + line, true);
            }
          }
        }
        TypedExprTools.iter(expression, scan);
      }
      function fields(items:Array<ClassField>):Void {
        for (field in items) {
          var expr = field.expr();
          if (expr != null) scan(expr);
        }
      }
      for (module in modules) switch (module) {
        case TClassDecl(ref):
          var cls = ref.get();
          var file = Context.getPosInfos(cls.pos).file;
          if (file.indexOf("src/openfl/") >= 0 || file.indexOf("test/harness/") >= 0) {
            fields(cls.fields.get());
            fields(cls.statics.get());
            if (cls.constructor != null) fields([cls.constructor.get()]);
            if (cls.init != null) scan(cls.init);
          }
        default:
      }
      var rows = [for (site in sites.keys()) site];
      rows.sort(Reflect.compare);
      sys.io.File.saveContent(output, rows.join("\n") + "\n");
    });
  }
}
