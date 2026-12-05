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

	public static function display(vertex:String, fragment:String):FlightWgpuDisplaySource
	{
		final textures = new Array<String>();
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
			vertex: translate(vertex, 0, 2, textures, (direction, name) -> direction == "out" ? varyingLocation(name) : attribute++),
			fragment: translate(fragment, 1, 2, textures, (direction, name) -> direction == "in" ? varyingLocation(name) : color++),
			textures: textures
		};
	}

	private static function translate(source:String, uniformBinding:Int, textureBase:Int, textures:Array<String>,
			locationFor:(String, String)->Int):String
	{
		final comments = ~/\/\/[^\r\n]*|\/\*[\s\S]*?\*\//g;
		final version = ~/^\s*#version[^\r\n]*/;
		final uniform = ~/\buniform\s+(?:(?:lowp|mediump|highp)\s+)?(\w+)\s+(\w+)(\s*\[[^\]]+\])?\s*;/g;
		final interfaceLocation = ~/\b(in|out)(\s+(?:(?:lowp|mediump|highp)\s+)?\w+\s+(\w+)\s*;)/g;
		final twoRowMatrix = ~/^mat([234])x2$/;
		source = version.replace(comments.map(source,
			match -> ~/[^\r\n]/g.replace(match.matched(0), " ")), "#version 450");
		final members = new Array<String>();
		source = interfaceLocation.map(source, match -> {
			final location = locationFor(match.matched(1), match.matched(3));
			return "layout(location = " + location + ") " + match.matched(0);
		});
		source = uniform.map(source, match -> {
			final type = match.matched(1);
			final name = match.matched(2);
			final array = match.matched(3);
			if (type == "sampler2D" && array == null)
			{
				var index = textures.indexOf(name);
				if (index < 0)
				{
					index = textures.length;
					textures.push(name);
				}
				final imageBinding = index * 2 + textureBase;
				return 'layout(set = 0, binding = $imageBinding) uniform texture2D openflImage_$name;\n'
					+ 'layout(set = 0, binding = ${imageBinding + 1}) uniform sampler openflSampler_$name;\n'
					+ '#define $name sampler2D(openflImage_$name, openflSampler_$name)\n';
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
		return source;
	}
}
#end
