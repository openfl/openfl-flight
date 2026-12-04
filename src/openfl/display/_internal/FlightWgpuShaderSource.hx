package openfl.display._internal;

#if openfl_flight_desktop_filters
typedef FlightWgpuFilterSource =
{
	final fragment:String;
	final textures:Array<String>;
}

/** Supplies explicit fragment IO and resource bindings for the native GLSL compiler. **/
@:noCompletion
class FlightWgpuShaderSource
{
	public static function filter(source:String):FlightWgpuFilterSource
	{
		final comments = ~/\/\/[^\r\n]*|\/\*[\s\S]*?\*\//g;
		final version = ~/^\s*#version[^\r\n]*/;
		final uniform = ~/\buniform\s+(?:(?:lowp|mediump|highp)\s+)?(\w+)\s+(\w+)(\s*\[[^\]]+\])?\s*;/g;
		final interfaceLocation = ~/^(\s*)(in|out)(\s+(?:(?:lowp|mediump|highp)\s+)?\w+\s+\w+\s*;)/gm;
		final twoRowMatrix = ~/^mat([234])x2$/;
		var source = version.replace(comments.map(FlightWebShaderSource.filterFragment(source, true),
			match -> ~/[^\r\n]/g.replace(match.matched(0), " ")), "#version 450");
		final textures = new Array<String>();
		final members = new Array<String>();
		var inputLocation = 0;
		var outputLocation = 0;
		source = interfaceLocation.map(source, match -> {
			final location = match.matched(2) == "in" ? inputLocation++ : outputLocation++;
			return match.matched(1) + "layout(location = " + location + ") " + match.matched(2) + match.matched(3);
		});
		source = uniform.map(source, match -> {
			final type = match.matched(1);
			final name = match.matched(2);
			final array = match.matched(3);
			if (type == "sampler2D" && array == null)
			{
				final imageBinding = textures.length * 2 + 1;
				textures.push(name);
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
				+ "\nlayout(set = 0, binding = 0, std140) uniform OpenFLUniforms {\n"
				+ members.join("\n") + "\n};\n");
		}
		return {fragment: source, textures: textures};
	}
}
#end
