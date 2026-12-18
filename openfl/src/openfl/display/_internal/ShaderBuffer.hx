package openfl.display._internal;

#if !flash
import openfl.display.Shader;
import openfl.geom.Matrix;

/** Retains the shader paint referenced by a typed Graphics command. **/
@:noCompletion
class ShaderBuffer
{
	public final shader:Shader;
	public final matrix:Matrix;

	public function new(shader:Shader, matrix:Matrix)
	{
		this.shader = shader;
		this.matrix = matrix;
	}
}
#end
