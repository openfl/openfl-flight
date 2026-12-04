package openfl.display3D._internal;

#if ((!lime_flight && lime) || (js && html5) || (openfl_flight_native_host && (hl || cpp)))
import openfl.display3D._internal.Stage3DGL.Float32Array;
import openfl.display3D._internal.Stage3DGL.GLContext;
import openfl.display3D._internal.Stage3DGL.GLProgram;
import openfl.display3D._internal.Stage3DGL.GLUniformLocation;
#if openfl_flight_native_host
import openfl.display3D._internal.Stage3DGL.NativeArrayBufferView;
#end

/** Reflects AGAL register and sampler bindings from the linked GL program. **/
@:noCompletion
class AGALProgramBindings
{
	public final samplers:Array<AGALSamplerUniform> = [];
	private final registers:Array<AGALRegisterUniform> = [];

	public function new(gl:GLContext, program:GLProgram)
	{
		var count:Int = gl.getProgramParameter(program, gl.ACTIVE_UNIFORMS);
		var registerName = ~/^([vf])c([0-9]+)(\[0\])?$/;
		var samplerName = ~/^sampler([0-9]+)$/;
		for (index in 0...count)
		{
			var uniform = gl.getActiveUniform(program, index);
			if (uniform == null) continue;
			if (samplerName.match(uniform.name))
			{
				samplers.push({
					slot: Std.parseInt(samplerName.matched(1)),
					target: uniform.type == gl.SAMPLER_CUBE ? gl.TEXTURE_CUBE_MAP : gl.TEXTURE_2D,
					location: gl.getUniformLocation(program, uniform.name),
					alpha: gl.getUniformLocation(program, uniform.name + "_alpha"),
					alphaEnabled: gl.getUniformLocation(program, uniform.name + "_alphaEnabled")
				});
				continue;
			}
			if (!registerName.match(uniform.name)) continue;
			var matrix = uniform.type == gl.FLOAT_MAT4;
			var size = uniform.size * (matrix ? 16 : 4);
			registers.push(new AGALRegisterUniform(gl.getUniformLocation(program, uniform.name),
				registerName.matched(1) == "v", Std.parseInt(registerName.matched(2)) * 4, matrix, size));
		}
	}

	public function flush(gl:GLContext, vertexRegisters:Array<Null<Float>>, fragmentRegisters:Array<Null<Float>>):Void
	{
		for (uniform in registers)
			uniform.flush(gl, uniform.vertex ? vertexRegisters : fragmentRegisters);
	}
}

typedef AGALSamplerUniform =
{
	var slot:Int;
	var target:Int;
	var location:GLUniformLocation;
	var alpha:GLUniformLocation;
	var alphaEnabled:GLUniformLocation;
}

private class AGALRegisterUniform
{
	public final vertex:Bool;
	private final location:GLUniformLocation;
	private final offset:Int;
	private final matrix:Bool;
	private final values:Float32Array;

	public function new(location:GLUniformLocation, vertex:Bool, offset:Int, matrix:Bool, size:Int)
	{
		this.location = location;
		this.vertex = vertex;
		this.offset = offset;
		this.matrix = matrix;
		values = new Float32Array(size);
	}

	public function flush(gl:GLContext, registers:Array<Null<Float>>):Void
	{
		for (index in 0...values.length)
		{
			var value = registers[offset + index];
			values[index] = value == null ? 0 : value;
		}
		#if (openfl_flight_native_host && (hl || cpp))
		// This array owns a contiguous backing buffer.
		final view:NativeArrayBufferView = #if (!lime_flight && lime) values #else values.view #end;
		if (matrix) gl.uniformMatrix4fv(location, false, view.buffer);
		else gl.uniform4fv(location, view.buffer);
		#else
		if (matrix) gl.uniformMatrix4fv(location, false, values);
		else gl.uniform4fv(location, values);
		#end
	}
}
#end
