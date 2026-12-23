package lime.graphics.vulkan;

#if (lime >= "8.4.0-rc.1")
/**
	How many descriptors of one type a descriptor pool holds.

	Vulkan support is experimental: this API can change in a minor release.
**/
class VKDescriptorPoolSize
{
	public var descriptorCount:Int;
	public var descriptorType:Int;

	public function new(descriptorType:Int, descriptorCount:Int)
	{
		this.descriptorType = descriptorType;
		this.descriptorCount = descriptorCount;
	}
}
#end
