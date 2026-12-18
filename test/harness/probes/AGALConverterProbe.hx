import haxe.io.Bytes;
import openfl.display._internal.SamplerState;
import openfl.display3D._internal.AGALConverter;
import openfl.errors.IllegalOperationError;
import openfl.utils.ByteArray;

class AGALConverterProbe {
	static function main():Void {
		// OpenFL 9.5.2 assembler output for "mov op, va0\nmov v0, va1".
		var vertex = ByteArray.fromBytes(Bytes.ofHex("a001000000a1000000000000000f03000000e40000000000000000000000000000000000000f04010000e4000000000000000000000000"));
		// "tex oc, v0, fs0 <2d,repeat,linear,miplinear>"
		var fragment = ByteArray.fromBytes(Bytes.ofHex("a001000000a1012800000000000f03000000e4040000000000000005001012"));
		var samplers:Array<SamplerState> = [];
		@:privateAccess AGALConverter.limitedProfile = false;
		var desktop = AGALConverter.convertToGLSL(vertex, null);
		@:privateAccess AGALConverter.limitedProfile = true;
		var webgl = AGALConverter.convertToGLSL(vertex, null);
		var sampled = AGALConverter.convertToGLSL(fragment, samplers);

		expect(desktop, "#version 120");
		expect(webgl, "#version 100");
		expect(webgl, "attribute vec4 va0");
		expect(webgl, "varying vec4 v0");
		expect(webgl, "gl_Position *= vcPositionScale");
		expect(sampled, "uniform sampler2D sampler0");
		expect(sampled, "texture2D(sampler0");
		if (samplers.length != 1 || samplers[0].wrap != REPEAT || samplers[0].filter != LINEAR || samplers[0].mipfilter != MIPLINEAR)
			throw "Incorrect AGAL sampler state";

		try {
			AGALConverter.convertToGLSL(ByteArray.fromBytes(Bytes.ofHex("00")), null);
			throw "Expected to reject invalid AGAL magic";
		} catch (_:IllegalOperationError) {}
		trace("AGAL desktop and WebGL shader profiles passed");
	}

	private static function expect(shader:String, fragment:String):Void {
		if (shader.indexOf(fragment) == -1) throw 'Expected GLSL to contain "$fragment":\n$shader';
	}
}
