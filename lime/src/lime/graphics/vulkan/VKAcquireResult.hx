package lime.graphics.vulkan;

#if (lime >= "8.4.0-rc.1")
/**
	Result metadata from `vkAcquireNextImageKHR`.

	Vulkan support is experimental: this API can change in a minor release.
**/
class VKAcquireResult
{
	public var imageIndex(default, null):Int;
	public var result(default, null):Int;

	@:allow(lime.graphics.vulkan.VKSwapchain)
	private function new(result:Int, imageIndex:Int)
	{
		this.result = result;
		this.imageIndex = imageIndex;
	}

	public inline function isSuccess():Bool
	{
		return result == VK.SUCCESS || result == VK.SUBOPTIMAL_KHR;
	}
}
#end
