package lime.graphics.vulkan;

#if (lime >= "8.4.0-rc.1")
/**
	One vertex buffer binding of a Vulkan graphics pipeline.

	Vulkan support is experimental: this API can change in a minor release.
**/
class VKVertexBinding
{
	public var binding:Int;
	public var inputRate:Int;
	public var stride:Int;

	public function new(binding:Int, stride:Int, inputRate:Int = VK.VERTEX_INPUT_RATE_VERTEX)
	{
		this.binding = binding;
		this.stride = stride;
		this.inputRate = inputRate;
	}
}
#end
