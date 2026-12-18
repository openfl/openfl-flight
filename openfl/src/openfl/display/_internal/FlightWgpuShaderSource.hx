package openfl.display._internal;

#if (openfl_flight_desktop_filters || openfl_flight_desktop_tiles)
typedef FlightWgpuFilterSource =
{
	final fragment:String;
	final textures:Array<String>;
}

typedef FlightWgpuDisplaySource =
{
	final vertex:String;
	final fragment:String;
	final textures:Array<String>;
	final cubeTextures:Array<String>;
}

private typedef ShaderToken =
{
	final value:String;
	final start:Int;
	final end:Int;
}

private typedef ShaderEdit =
{
	final start:Int;
	final end:Int;
	final text:String;
}

private class Stage3DShaderLocations
{
	private final names:Map<String, Int> = [];
	private final used:Map<Int, Bool> = [];
	private var next = 0;

	public function new() {}

	public function reserve(name:String, location:Int):Void
	{
		names[name] = location;
		used[location] = true;
	}

	public function location(name:String):Int
	{
		final existing = names[name];
		if (existing != null) return existing;
		while (used.exists(next)) next++;
		reserve(name, next);
		return next++;
	}
}

/** Supplies explicit stage IO and resource bindings for the native GLSL compiler. **/
@:noCompletion
class FlightWgpuShaderSource
{
	public static function filter(source:String):FlightWgpuFilterSource
	{
		final textures = new Array<String>();
		var inputLocation = 0;
		var outputLocation = 0;
		final fragment = translate(FlightWebShaderSource.filterFragment(source, true), 0, 1, textures,
			(direction, _) -> direction == "in" ? inputLocation++ : outputLocation++);
		return {fragment: fragment, textures: textures};
	}

	public static function display(vertex:String, fragment:String, ?attributeLocation:String->Int, cubeTextures:Bool = false):FlightWgpuDisplaySource
	{
		final textures = new Array<String>();
		final cubes = new Array<String>();
		final locations = new Map<String, Int>();
		var nextLocation = 0;
		var attribute = 0;
		var color = 0;
		final varyingLocation = name -> {
			if (!locations.exists(name)) locations.set(name, nextLocation++);
			return locations.get(name);
		};
		// OpenFL shaders use OpenGL clip depth, while the WGPU pass clips at zero.
		vertex = ~/\}\s*$/.replace(vertex, "  gl_Position.z = (gl_Position.z + gl_Position.w) * 0.5;\n}");
		return {
			vertex: translate(vertex, 0, 2, textures,
				(direction, name) -> direction == "out" ? varyingLocation(name) : (attributeLocation != null ? attributeLocation(name) : attribute++),
				cubeTextures ? cubes : null),
			fragment: translate(fragment, 1, 2, textures, (direction, name) -> direction == "in" ? varyingLocation(name) : color++,
				cubeTextures ? cubes : null),
			textures: textures,
			cubeTextures: cubes
		};
	}

	public static function authoredStage3D(vertex:String, fragment:String):FlightWgpuDisplaySource
	{
		final attrs = new Stage3DShaderLocations();
		final varyings = new Stage3DShaderLocations();
		final colors = new Stage3DShaderLocations();
		final reservedPosition = ~/\battribute\s+\w+\s+(openfl_\w*Position\w*)\b/;
		vertex = stripComments(vertex);
		if (reservedPosition.match(vertex)) attrs.reserve(reservedPosition.matched(1), 0);
		vertex = modernStage3D(vertex, true);
		fragment = modernStage3D(stripComments(fragment), false);
		final declaration = ~/\b(?:(layout\s*\(\s*location\s*=\s*(\d+)\s*\)\s*))?((?:(?:flat|smooth|noperspective|centroid|sample)\s+)*(in|out)\s+\w+\s+(\w+)\s*;)/g;
		function locations(isVertex:Bool, direction:String):Stage3DShaderLocations
			return isVertex ? (direction == "in" ? attrs : varyings) : (direction == "in" ? varyings : colors);
		function assign(source:String, isVertex:Bool, reserve:Bool):String
		{
			return declaration.map(source, m -> {
				final bank = locations(isVertex, m.matched(4));
				final name = m.matched(5);
				final explicit = m.matched(2);
				if (reserve && explicit != null) bank.reserve(name, Std.parseInt(explicit));
				if (reserve || explicit != null) return m.matched(0);
				return 'layout(location = ${bank.location(name)}) ' + m.matched(3);
			});
		}
		assign(vertex, true, true);
		assign(fragment, false, true);
		final textures = new Array<String>();
		final cubes = new Array<String>();
		return {
			vertex: translate(assign(vertex, true, false), 0, 2, textures, null, cubes),
			fragment: translate(assign(fragment, false, false), 1, 2, textures, null, cubes),
			textures: textures,
			cubeTextures: cubes
		};
	}

	private static function modernStage3D(source:String, vertex:Bool):String
	{
		source = ~/^\s*#version[^\r\n]*\r?\n/.replace(source, "");
		source = ~/\bprecision\s+(?:lowp|mediump|highp)\s+\w+\s*;/g.replace(source, "");
		source = ~/\b(?:lowp|mediump|highp)\s+/g.replace(source, "");
		source = ~/\battribute\b/g.replace(source, "in");
		source = ~/\bvarying\b/g.replace(source, vertex ? "out" : "in");
		source = ~/\b(texture2D|textureCube)\s*\(/g.replace(source, "texture(");
		if (vertex)
		{
			source = ~/\bvoid\s+main\s*\(/.replace(source, "void openflStageMain(");
			source += "\nvoid main() { openflStageMain(); gl_Position.z = (gl_Position.z + gl_Position.w) * 0.5; }\n";
		}
		else
		{
			final color = ~/\bgl_FragColor\b/g;
			if (color.match(source)) source = "out vec4 stage3DColor;\n" + color.replace(source, "stage3DColor");
		}
		return "#version 450\n" + source;
	}

	private static function stripComments(source:String):String
	{
		final comments = ~/\/\/[^\r\n]*|\/\*[\s\S]*?\*\//g;
		return comments.map(source, m -> ~/[^\r\n]/g.replace(m.matched(0), " "));
	}

	private static function translate(source:String, uniformBinding:Int, textureBase:Int, textures:Array<String>,
			locationFor:(String, String)->Int, ?cubeTextures:Array<String>):String
	{
		final version = ~/^\s*#version[^\r\n]*/;
		final uniform = ~/\buniform\s+(?:(?:lowp|mediump|highp)\s+)?(\w+)\s+(\w+)(\s*\[[^\]]+\])?\s*;/g;
		final interfaceLocation = ~/\b(in|out)(\s+(?:(?:lowp|mediump|highp)\s+)?\w+\s+(\w+)\s*;)/g;
		final twoRowMatrix = ~/^mat([234])x2$/;
		source = version.replace(stripComments(source), "#version 450");
		final members = new Array<String>();
		if (locationFor != null) source = interfaceLocation.map(source, match -> {
			final location = locationFor(match.matched(1), match.matched(3));
			return "layout(location = " + location + ") " + match.matched(0);
		});
		source = uniform.map(source, match -> {
			final type = match.matched(1);
			final name = match.matched(2);
			final array = match.matched(3);
			if ((type == "sampler2D" || (cubeTextures != null && type == "samplerCube")) && array == null)
			{
				var index = textures.indexOf(name);
				if (index < 0)
				{
					index = textures.length;
					textures.push(name);
					if (type == "samplerCube") cubeTextures.push(name);
				}
				else if (cubeTextures != null && cubeTextures.contains(name) != (type == "samplerCube"))
				{
					throw new openfl.errors.IllegalOperationError('Incompatible GLSL sampler $name');
				}
				final imageBinding = index * 2 + textureBase;
				final textureType = type == "samplerCube" ? "textureCube" : "texture2D";
				return 'layout(set = 0, binding = $imageBinding) uniform $textureType openflImage_$name;\n'
					+ 'layout(set = 0, binding = ${imageBinding + 1}) uniform sampler openflSampler_$name;\n'
					+ '#define $name $type(openflImage_$name, openflSampler_$name)\n';
			}
			if (type == "bool" && array == null)
			{
				members.push('int openflBool_$name;');
				return '#define $name (openflBool_$name != 0)\n';
			}
			if (StringTools.startsWith(type, "bvec") && array == null)
			{
				final storage = "i" + type.substr(1);
				members.push('$storage openflBool_$name;');
				return '#define $name notEqual(openflBool_$name, $storage(0))\n';
			}
			if (array == null && (type == "mat2" || twoRowMatrix.match(type)))
			{
				// Naga cannot store two-row matrices directly in a std140 block.
				final count = type == "mat2" ? 2 : Std.parseInt(twoRowMatrix.matched(1));
				final columns = [for (index in 0...count) '$name[$index]'];
				members.push('vec2 $name[$count];');
				return '#define $name $type(${columns.join(", ")})\n';
			}
			members.push(type + " " + name + (array ?? "") + ";");
			return "";
		});
		if (members.length > 0)
		{
			source = version.map(source, match -> match.matched(0)
				+ '\nlayout(set = 0, binding = $uniformBinding, std140) uniform OpenFLUniforms {\n'
				+ members.join("\n") + "\n};\n");
		}
		return lowerSamplerParameters(source, textures);
	}

	private static function lowerSamplerParameters(source:String, textures:Array<String>):String
	{
		if (!(~/\bsampler2D\s*[a-zA-Z_,)]/).match(source)) return source;
		final tokens:Array<ShaderToken> = [];
		final token = ~/[a-zA-Z_]\w*|[(){}\[\],.;]/g;
		var offset = 0;
		while (token.matchSub(source, offset))
		{
			final pos = token.matchedPos();
			offset = pos.pos + pos.len;
			tokens.push({value: token.matched(0), start: pos.pos, end: offset});
		}

		final closes = new Map<Int, Int>();
		final opens = new Array<Int>();
		for (index in 0...tokens.length)
		{
			switch (tokens[index].value)
			{
				case "(", "[", "{": opens.push(index);
				case ")", "]", "}": if (opens.length > 0) closes.set(opens.pop(), index);
				default:
			}
		}

		final edits = new Array<ShaderEdit>();
		final signatures = new Map<String, Array<Bool>>();
		final bodies = new Map<Int, Map<String, Bool>>();
		final declarations = new Map<Int, Bool>();
		// Collect signatures before editing bodies, so calls can precede definitions.
		var index = 0;
		while (index < tokens.length)
		{
			final current = tokens[index].value;
			if (current == "{" && closes.exists(index))
			{
				index = closes.get(index) + 1;
				continue;
			}
			final close = closes.get(index);
			if (current == "(" && index >= 2 && close != null && close + 1 < tokens.length)
			{
				final next = tokens[close + 1].value;
				if (next == "{" || next == ";")
				{
					final args = argumentStarts(tokens, closes, index, close);
					final key = tokens[index - 1].value + "/" + args.length;
					final local = new Map<String, Bool>();
					for (argument in 0...args.length)
					{
						var parameter = args[argument];
						while (isParameterQualifier(tokens[parameter].value)) parameter++;
						if (tokens[parameter].value != "sampler2D") continue;
						final end = argument + 1 < args.length ? args[argument + 1] - 1 : close;
						if (end > parameter + 2) continue;
						final flags = signatures.get(key) ?? [for (_ in args) false];
						flags[argument] = true;
						signatures.set(key, flags);
						var declaration = "texture2D, sampler";
						if (end == parameter + 2)
						{
							final name = tokens[parameter + 1].value;
							local.set(name, true);
							declaration = 'texture2D openflImage_$name, sampler openflSampler_$name';
						}
						edits.push({start: tokens[args[argument]].start, end: tokens[end - 1].end, text: declaration});
					}
					declarations.set(index, true);
					if (next == "{") bodies.set(close + 1, local);
					index = close + 1;
					continue;
				}
			}
			index++;
		}
		if (!signatures.iterator().hasNext()) return source;

		final splitArguments = new Map<Int, Bool>();
		var parameters:Map<String, Bool> = null;
		var bodyEnd = -1;
		for (index in 0...tokens.length)
		{
			if (index == bodyEnd) parameters = null;
			if (bodies.exists(index))
			{
				parameters = bodies.get(index);
				bodyEnd = closes.get(index) ?? -1;
			}
			final current = tokens[index];
			final close = closes.get(index);
			if (current.value == "(" && index > 0 && close != null && !declarations.exists(index))
			{
				final args = argumentStarts(tokens, closes, index, close);
				final flags = signatures.get(tokens[index - 1].value + "/" + args.length);
				if (flags == null) continue;
				for (argument in 0...args.length)
				{
					if (!flags[argument]) continue;
					final start = args[argument];
					final end = argument + 1 < args.length ? args[argument + 1] - 1 : close;
					var first = start;
					var last = end;
					while (tokens[first].value == "(" && closes.get(first) == last - 1)
					{
						first++;
						last--;
					}
					if (first + 1 != last) continue;
					final name = tokens[first].value;
					if ((parameters != null && parameters.exists(name)) || textures.contains(name))
					{
						splitArguments.set(first, true);
						edits.push({start: tokens[start].start, end: tokens[end - 1].end, text: samplerPair(name)});
					}
				}
			}
			if (parameters != null && parameters.exists(current.value) && !splitArguments.exists(index)
				&& (index == 0 || tokens[index - 1].value != "."))
			{
				edits.push({start: current.start, end: current.end, text: 'sampler2D(${samplerPair(current.value)})'});
			}
		}
		edits.sort((a, b) -> a.start - b.start);
		final output = new StringBuf();
		offset = 0;
		for (edit in edits)
		{
			output.addSub(source, offset, edit.start - offset);
			output.add(edit.text);
			offset = edit.end;
		}
		output.addSub(source, offset);
		return output.toString();
	}

	private static function argumentStarts(tokens:Array<ShaderToken>, closes:Map<Int, Int>, open:Int, close:Int):Array<Int>
	{
		final starts = new Array<Int>();
		if (open + 1 == close) return starts;
		starts.push(open + 1);
		var index = open + 1;
		while (index < close)
		{
			if (tokens[index].value == ",") starts.push(index + 1);
			index = (closes.get(index) ?? index) + 1;
		}
		return starts;
	}

	private static function isParameterQualifier(value:String):Bool
		return value == "in" || value == "const" || value == "lowp" || value == "mediump" || value == "highp";

	private static function samplerPair(name:String):String
		return 'openflImage_$name, openflSampler_$name';
}
#end
