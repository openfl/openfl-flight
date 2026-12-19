import { existsSync, readFileSync, readdirSync } from 'node:fs';
import path from 'node:path';

const libFunctions = new Set([
  'clearInterval', 'clearTimeout', 'describeType', 'getDefinitionByName', 'getQualifiedClassName',
  'getQualifiedSuperclassName', 'navigateToURL', 'sendToURL', 'setInterval', 'setTimeout',
]);

export function publishedModules(root, suffix) {
  return readdirSync(root, { recursive: true, withFileTypes: true })
    .filter(entry => entry.isFile() && entry.name.endsWith(suffix))
    .map(entry => path.relative(root, path.join(entry.parentPath, entry.name)).split(path.sep).join('/'))
    .sort();
}

export function publicRuntimeModules(ts, reference, source, packaged) {
  const directory = path.join(reference, 'lib/openfl');
  const modules = [];
  // Public 9.5.2 API the published package declares (.d.ts) without a public JavaScript module.
  const paths = [...publishedModules(directory, '.js'), 'security/X500DistinguishedName.js', 'security/X509Certificate.js',
    'utils/Namespace.js', 'utils/QName.js'];
  for (const file of paths) {
    const subpath = file.slice(0, -3);
    const parts = subpath.split('/');
    const name = parts.pop();
    const group = parts.join('.');
    if (name === 'index' || packaged.has(subpath)) continue;

    const declaration = path.join(directory, subpath + '.d.ts');
    const values = existsSync(declaration) ? enumValues(ts, declaration, name) : null;
    const qualified = ['openfl', group, name].filter(Boolean).join('.');
    const haxeFile = path.join(source, subpath + '.hx');
    let expression;
    if (values) {
      expression = '{' + values.map(([key, value]) => `${key}: ${value}`).join(', ') + '}';
    } else if (group === 'utils' && (name === 'setTimeout' || name === 'setInterval')) {
      expression = `NpmPublicModules.${name}`;
    } else if (libFunctions.has(name) && (group === 'net' || group === 'utils')) {
      expression = `openfl.Lib.${name}`;
    } else if (qualified === 'openfl.display.ShaderData') {
      expression = '(bytes:openfl.utils.ByteArray) -> new openfl.display.ShaderData(bytes)';
    } else if (qualified === 'openfl.net.URLVariables') {
      expression = 'NpmURLVariables';
    } else if (qualified === 'openfl.utils.Dictionary') {
      // The npm constructor is installed by dictionary-runtime.js.
      expression = null;
    } else if (existsSync(haxeFile)) {
      expression = `NpmProperties.runtimeValue(${JSON.stringify(qualified)})`;
    } else if (qualified === 'openfl._Vector.VectorIterator') {
      expression = 'NpmVectorIterator';
    } else {
      throw new Error(`No Haxe implementation for published module ${subpath}`);
    }
    modules.push({ group, name, subpath, expression, named: values !== null });
  }
  modules.push({
    group: 'events', name: 'StatusEvent', subpath: 'events/StatusEvent', named: false,
    expression: 'NpmProperties.runtimeValue("openfl.events.StatusEvent")',
  }, {
    group: 'net', name: 'LocalConnection', subpath: 'net/LocalConnection', named: false,
    expression: 'NpmProperties.runtimeValue("openfl.net.LocalConnection")',
  }, {
    group: 'media', name: 'Camera', subpath: 'media/Camera', named: false,
    expression: 'NpmProperties.runtimeValue("openfl.media.Camera")',
  }, {
    group: 'system', name: 'ImageDecodingPolicy', subpath: 'system/ImageDecodingPolicy', named: true,
    expression: '{ON_DEMAND: openfl.system.ImageDecodingPolicy.ON_DEMAND, ON_LOAD: openfl.system.ImageDecodingPolicy.ON_LOAD}',
  });
  const groups = ['events', 'display', 'net', 'errors', 'system'];
  const rank = group => groups.includes(group) ? groups.indexOf(group) : groups.length;
  return modules.sort((left, right) => rank(left.group) - rank(right.group));
}

export function haxePublicModules(modules) {
  const assignments = modules.filter(module => module.expression !== null).map(({ group, name, expression }) =>
    `set(api, ${JSON.stringify(group)}, ${JSON.stringify(name)}, ${expression});`);
  return `class NpmPublicModules {
  public static function add(api:Dynamic):Dynamic {
    ${assignments.join('\n    ')}
    return api;
  }

  private static function setTimeout(closure:Dynamic, delay:Int = 0):UInt {
    return openfl.Lib.setTimeout(closure, delay, openfl.utils._internal.JsRestArguments.collect(2));
  }

  private static function setInterval(closure:Dynamic, delay:Int = 0):UInt {
    return openfl.Lib.setInterval(closure, delay, openfl.utils._internal.JsRestArguments.collect(2));
  }

  private static function set(api:Dynamic, path:String, name:String, value:Dynamic):Void {
    var group = api;
    if (path != "") for (part in path.split(".")) {
      if (!Reflect.hasField(group, part)) Reflect.setField(group, part, {});
      group = Reflect.field(group, part);
    }
    Reflect.setField(group, name, value);
  }
}

@:keep private class NpmURLVariables {
  public function new(source:String = null) {
    if (source != null) decode(source);
  }

  public function decode(source:String):Void {
    var values:openfl.net.URLVariables = cast this;
    values.decode(source);
  }

  public function toString():String {
    var values:openfl.net.URLVariables = cast this;
    return values.toString();
  }
}

@:keep private class NpmVectorIterator {
  private var items:Array<Dynamic>;
  private var index = 0;

  public function new(items:Array<Dynamic>) this.items = items;
  public function hasNext():Bool return index < items.length;
  public function next():Dynamic return items[index++];
}
`;
}

function enumValues(ts, filename, name) {
  const source = ts.createSourceFile(filename, readFileSync(filename, 'utf8'), ts.ScriptTarget.Latest, true);
  let values = null;
  function visit(node) {
    if (ts.isEnumDeclaration(node) && node.name.text === name) {
      let next = 0;
      values = Array.from(node.members, member => {
        const initializer = member.initializer;
        if (initializer && ts.isStringLiteral(initializer)) return [member.name.getText(source), JSON.stringify(initializer.text)];
        if (initializer) {
          next = Number(initializer.getText(source));
          if (!Number.isFinite(next)) throw new Error(`Unsupported enum initializer in ${filename}: ${initializer.getText(source)}`);
        }
        return [member.name.getText(source), next++];
      });
      return;
    }
    node.forEachChild(visit);
  }
  source.forEachChild(visit);
  return values;
}
