// Lime 8.4's Vulkan bindings, carried from Lime's project/src/ExternalInterface.cpp (MIT, see THIRD_PARTY_NOTICES)
// with only their regions taken: the shared helpers and every Vulkan call, window Vulkan call and VKRenderer call.
// Each call is kept as Lime writes it, for hxcpp (CFFI, statically registered) and for HashLink, and built for
// the one target it serves. Only the includes and the guards around each call are new.
#include "lime_vulkan_support.h"
#include <graphics/vulkan/VKRenderer.h>

#include <algorithm>
#include <cstdio>
#include <cstdlib>
#include <cmath>
#include <cstring>
#include <map>
#include <unordered_map>
#include <mutex>
#include <string>
#include <vector>

namespace lime {
	static std::string lastVulkanRendererError;
	static std::string lastVKError;


	static void LogVulkanNativeBootstrap (const char* message) {

#ifdef LIME_VULKAN
		// Shown with SDL_LOGGING=render=debug, as SDL shows Lime's debug messages in its render category
		const char* logging = getenv ("SDL_LOGGING");
		if (logging && strstr (logging, "render=debug")) fprintf (stderr, "DEBUG: %s\n", message ? message : "<null>");
#endif

	}


	static void LogVulkanNativeBootstrap (const std::string& message) {

		LogVulkanNativeBootstrap (message.c_str ());

	}


	// Non-dispatchable handles (VkFence, VkBuffer and the rest) are uint64_t on
	// 32-bit builds, so they go to and from this without uintptr_t, which dropped
	// their high half there. Dispatchable ones are pointers on every build (#2684)
	static uint64_t CombineVulkanHandle (int high, int low) {

		return ((uint64_t)(uint32_t)high << 32) | (uint32_t)low;

	}


#ifndef OPENFL_HASHLINK
	static value CreateVulkanHandleValue (uint64_t handleValue) {

		value result = alloc_empty_object ();
		alloc_field (result, val_id ("low"), alloc_int ((int32_t)(handleValue & 0xFFFFFFFFULL)));
		alloc_field (result, val_id ("high"), alloc_int ((int32_t)(handleValue >> 32)));
		return result;

	}
#endif


#ifdef OPENFL_HASHLINK
	static vdynamic* HLCreateVulkanHandleValue (uint64_t handleValue) {

		const int id_low = hl_hash_utf8 ("low");
		const int id_high = hl_hash_utf8 ("high");
		vdynamic* result = (vdynamic*)hl_alloc_dynobj ();
		hl_dyn_seti (result, id_low, &hlt_i32, (int32_t)(handleValue & 0xFFFFFFFFULL));
		hl_dyn_seti (result, id_high, &hlt_i32, (int32_t)(handleValue >> 32));
		return result;

	}
#endif


#ifdef LIME_VULKAN
	static VkSurfaceKHR UInt64ToVulkanSurface (uint64_t value) {

		return (VkSurfaceKHR)value;

	}


	struct ManagedVulkanMappedMemory {

		VkDevice device;
		VkDeviceMemory memory;
		VkDeviceSize offset;
		VkDeviceSize size;
		void* data;

	};


	// Keyed by device and memory, as a later device can get a handle value an
	// earlier one had, with each allocation's size, which a whole-size mapping is
	// resolved against, so a write can't go past the allocation (#2688)
	typedef std::pair<uint64_t, uint64_t> ManagedVulkanMemoryKey;
	typedef std::map<ManagedVulkanMemoryKey, ManagedVulkanMappedMemory> ManagedVulkanMappedMemoryMap;
	static ManagedVulkanMappedMemoryMap mappedVulkanMemory;
	static std::map<ManagedVulkanMemoryKey, VkDeviceSize> managedVulkanAllocationSizes;
	// Each swapchain's present mode, as a present to one that doesn't wait for
	// the display doesn't pace the frame loop (#2694)
	static std::map<uint64_t, VkPresentModeKHR> managedVulkanSwapchainModes;
	static std::unordered_map<uint64_t, std::unordered_map<std::string, PFN_vkVoidFunction> > managedVulkanDeviceProcCache;


	static ManagedVulkanMemoryKey GetManagedVulkanMappedMemoryKey (VkDevice device, VkDeviceMemory memory) {

		return ManagedVulkanMemoryKey ((uint64_t)(uintptr_t)device, (uint64_t)memory);

	}


	// What the table knew of a destroyed device's memory, dropped with it
	static void ForgetManagedVulkanDeviceMemory (VkDevice device) {

		uint64_t key = (uint64_t)(uintptr_t)device;

		for (ManagedVulkanMappedMemoryMap::iterator i = mappedVulkanMemory.begin (); i != mappedVulkanMemory.end ();) {

			if (i->first.first == key) mappedVulkanMemory.erase (i++);
			else ++i;

		}

		for (std::map<ManagedVulkanMemoryKey, VkDeviceSize>::iterator i = managedVulkanAllocationSizes.begin (); i != managedVulkanAllocationSizes.end ();) {

			if (i->first.first == key) managedVulkanAllocationSizes.erase (i++);
			else ++i;

		}

	}


	// For upload() and download(): the bytes from offset for length in memory
	// that map() has mapped, which mapping again isn't allowed and unmapping
	// would end, or false with the error set where they aren't all in the
	// mapping or the allocation. mapping is set to 0 for memory that isn't mapped
	static bool FindManagedVulkanRange (VkDevice device, VkDeviceMemory memory, uint64_t offset, uint64_t length, void** mapping) {

		*mapping = 0;
		ManagedVulkanMemoryKey key = GetManagedVulkanMappedMemoryKey (device, memory);

		std::map<ManagedVulkanMemoryKey, VkDeviceSize>::iterator allocation = managedVulkanAllocationSizes.find (key);
		if (allocation != managedVulkanAllocationSizes.end () && (offset > allocation->second || length > allocation->second - offset)) {

			lastVKError = "Vulkan memory range is outside the allocation";
			return false;

		}

		ManagedVulkanMappedMemoryMap::iterator mapped = mappedVulkanMemory.find (key);
		if (mapped == mappedVulkanMemory.end ()) return true;

		if (offset < mapped->second.offset || mapped->second.size == VK_WHOLE_SIZE
			|| offset - mapped->second.offset + length > (uint64_t)mapped->second.size) {

			lastVKError = "Vulkan memory range is outside the memory's mapping";
			return false;

		}

		*mapping = (unsigned char*)mapped->second.data + (offset - mapped->second.offset);
		return true;

	}


	static VkDeviceSize NormalizeVulkanRangeSize (uint64_t size) {

		return size == 0 ? VK_WHOLE_SIZE : (VkDeviceSize)size;

	}


	// Bumped when a device goes, so that the address each binding keeps for a
	// device function is looked up again, should a new device reuse the address
	static unsigned int managedVulkanDeviceGeneration = 1;


	static void ClearManagedVulkanDeviceProcCache (VkDevice device) {

		if (device) managedVulkanDeviceProcCache.erase ((uint64_t)(uintptr_t)device);
		managedVulkanDeviceGeneration++;

	}


	static bool CreateManagedVulkanInstance (Window* targetWindow, const char* applicationName, VkInstance* outInstance) {

		if (!targetWindow || !outInstance) {

			lastVKError = "Missing Vulkan window or output instance";
			return false;

		}

		*outInstance = VK_NULL_HANDLE;

		PFN_vkGetInstanceProcAddr vkGetInstanceProcAddr = (PFN_vkGetInstanceProcAddr)targetWindow->GetVulkanInstanceProcAddr ();
		if (!vkGetInstanceProcAddr) {

			lastVKError = "SDL did not expose vkGetInstanceProcAddr";
			return false;

		}

		PFN_vkCreateInstance vkCreateInstance = (PFN_vkCreateInstance)vkGetInstanceProcAddr (VK_NULL_HANDLE, "vkCreateInstance");
		PFN_vkEnumerateInstanceExtensionProperties vkEnumerateInstanceExtensionProperties =
			(PFN_vkEnumerateInstanceExtensionProperties)vkGetInstanceProcAddr (VK_NULL_HANDLE, "vkEnumerateInstanceExtensionProperties");
		PFN_vkEnumerateInstanceVersion vkEnumerateInstanceVersion =
			(PFN_vkEnumerateInstanceVersion)vkGetInstanceProcAddr (VK_NULL_HANDLE, "vkEnumerateInstanceVersion");

		if (!vkCreateInstance || !vkEnumerateInstanceExtensionProperties) {

			lastVKError = "Missing required Vulkan global functions";
			return false;

		}

		unsigned int requiredExtensionCount = 0;
		if (!targetWindow->GetVulkanInstanceExtensions (&requiredExtensionCount, 0)) {

			lastVKError = "Failed to query required Vulkan window extensions";
			return false;

		}

		std::vector<const char*> requiredExtensions (requiredExtensionCount);
		if (requiredExtensionCount > 0 && !targetWindow->GetVulkanInstanceExtensions (&requiredExtensionCount, requiredExtensions.data ())) {

			lastVKError = "Failed to fetch required Vulkan window extensions";
			return false;

		}

		std::vector<const char*> instanceExtensions;
		for (size_t i = 0; i < requiredExtensions.size (); ++i) {

			instanceExtensions.push_back (requiredExtensions[i]);

		}

		bool portabilityEnumerationSupported = false;
		uint32_t availableExtensionCount = 0;
		if (vkEnumerateInstanceExtensionProperties (0, &availableExtensionCount, 0) == VK_SUCCESS && availableExtensionCount > 0) {

			std::vector<VkExtensionProperties> availableExtensions (availableExtensionCount);
			if (vkEnumerateInstanceExtensionProperties (0, &availableExtensionCount, availableExtensions.data ()) == VK_SUCCESS) {

				for (size_t i = 0; i < availableExtensions.size (); ++i) {

					#ifdef VK_KHR_PORTABILITY_ENUMERATION_EXTENSION_NAME
					if (strcmp (availableExtensions[i].extensionName, VK_KHR_PORTABILITY_ENUMERATION_EXTENSION_NAME) == 0) {

						portabilityEnumerationSupported = true;

					}
					#endif

				}

			}

		}

		if (portabilityEnumerationSupported) {

			#ifdef VK_KHR_PORTABILITY_ENUMERATION_EXTENSION_NAME
			instanceExtensions.push_back (VK_KHR_PORTABILITY_ENUMERATION_EXTENSION_NAME);
			#endif

		}

		uint32_t instanceVersion = VK_API_VERSION_1_0;
		if (vkEnumerateInstanceVersion) {

			vkEnumerateInstanceVersion (&instanceVersion);

		}

		VkApplicationInfo applicationInfo;
		memset (&applicationInfo, 0, sizeof (applicationInfo));
		applicationInfo.sType = VK_STRUCTURE_TYPE_APPLICATION_INFO;
		applicationInfo.pApplicationName = applicationName ? applicationName : "Lime";
		applicationInfo.pEngineName = "Lime";
		applicationInfo.applicationVersion = VK_MAKE_VERSION (1, 0, 0);
		applicationInfo.engineVersion = VK_MAKE_VERSION (1, 0, 0);
		applicationInfo.apiVersion = instanceVersion >= VK_API_VERSION_1_0 ? VK_API_VERSION_1_0 : instanceVersion;

		VkInstanceCreateInfo createInfo;
		memset (&createInfo, 0, sizeof (createInfo));
		createInfo.sType = VK_STRUCTURE_TYPE_INSTANCE_CREATE_INFO;
		createInfo.pApplicationInfo = &applicationInfo;
		createInfo.enabledExtensionCount = (uint32_t)instanceExtensions.size ();
		createInfo.ppEnabledExtensionNames = instanceExtensions.empty () ? 0 : instanceExtensions.data ();

		if (portabilityEnumerationSupported) {

			createInfo.flags |= VK_INSTANCE_CREATE_ENUMERATE_PORTABILITY_BIT_KHR;

		}

		VkResult result = vkCreateInstance (&createInfo, 0, outInstance);
		if (result != VK_SUCCESS) {

			lastVKError = "vkCreateInstance failed";
			return false;

		}

		lastVKError.clear ();
		return true;

	}


#ifndef OPENFL_HASHLINK
	static std::vector<std::string> GetVulkanDeviceExtensions (value extensions) {

		std::vector<std::string> deviceExtensions;

		if (val_is_null (extensions)) {

			deviceExtensions.push_back (VK_KHR_SWAPCHAIN_EXTENSION_NAME);
			return deviceExtensions;

		}

		int length = val_array_size (extensions);
		for (int i = 0; i < length; ++i) {

			value extension = val_array_i (extensions, i);
			if (!val_is_null (extension)) {

				deviceExtensions.push_back (val_string (extension));

			}

		}

		return deviceExtensions;

	}
#endif


#ifdef OPENFL_HASHLINK
	static std::vector<std::string> GetHLVulkanDeviceExtensions (hl_varray* extensions) {

		std::vector<std::string> deviceExtensions;

		if (!extensions) {

			deviceExtensions.push_back (VK_KHR_SWAPCHAIN_EXTENSION_NAME);
			return deviceExtensions;

		}

		int length = extensions->size;
		hl_vstring** extensionData = hl_aptr (extensions, hl_vstring*);

		for (int i = 0; i < length; ++i) {

			hl_vstring* extension = *extensionData++;
			if (extension) {

				deviceExtensions.push_back (hl_to_utf8 ((const uchar*)extension->bytes));

			}

		}

		return deviceExtensions;

	}
#endif


	static PFN_vkVoidFunction GetManagedVulkanDeviceProc (Window* targetWindow, VkInstance instance, VkDevice device, const char* name) {

		if (!targetWindow || !instance || !device || !name) {

			lastVKError = "Missing Vulkan window, instance, or device";
			return 0;

		}

		uint64_t deviceKey = (uint64_t)(uintptr_t)device;
		std::string procName (name);
		std::unordered_map<uint64_t, std::unordered_map<std::string, PFN_vkVoidFunction> >::iterator deviceCache =
			managedVulkanDeviceProcCache.find (deviceKey);
		if (deviceCache != managedVulkanDeviceProcCache.end ()) {

			std::unordered_map<std::string, PFN_vkVoidFunction>::iterator procCache = deviceCache->second.find (procName);
			if (procCache != deviceCache->second.end ()) return procCache->second;

		}

		PFN_vkGetInstanceProcAddr vkGetInstanceProcAddr = (PFN_vkGetInstanceProcAddr)targetWindow->GetVulkanInstanceProcAddr ();
		if (!vkGetInstanceProcAddr) {

			lastVKError = "SDL did not expose vkGetInstanceProcAddr";
			return 0;

		}

		PFN_vkGetDeviceProcAddr vkGetDeviceProcAddr = (PFN_vkGetDeviceProcAddr)vkGetInstanceProcAddr (instance, "vkGetDeviceProcAddr");
		if (!vkGetDeviceProcAddr) {

			lastVKError = "Missing Vulkan device proc address function";
			return 0;

		}

		PFN_vkVoidFunction proc = vkGetDeviceProcAddr (device, procName.c_str ());
		if (!proc) {

			lastVKError = std::string ("Missing Vulkan device function: ") + procName;
			return 0;

		}

		managedVulkanDeviceProcCache[deviceKey][procName] = proc;
		return proc;

	}


	// A device function's address for one binding, so that recording a command
	// doesn't look it up by name each time: the lookup builds a std::string and
	// hashes it twice
	struct ManagedVulkanDeviceProcSlot {

		VkDevice device;
		unsigned int generation;
		PFN_vkVoidFunction proc;

	};


	static inline PFN_vkVoidFunction GetManagedVulkanDeviceProc (Window* targetWindow, VkInstance instance, VkDevice device, const char* name, ManagedVulkanDeviceProcSlot* slot) {

		if (slot->proc && slot->device == device && slot->generation == managedVulkanDeviceGeneration) return slot->proc;

		PFN_vkVoidFunction proc = GetManagedVulkanDeviceProc (targetWindow, instance, device, name);

		if (proc) {

			slot->device = device;
			slot->generation = managedVulkanDeviceGeneration;
			slot->proc = proc;

		}

		return proc;

	}


	// The device function name, with a slot of its own where it is used
	#define LIME_VK_DEVICE_PROC(name) \
		([&] () { static ManagedVulkanDeviceProcSlot slot = { 0, 0, 0 }; return (PFN_##name)GetManagedVulkanDeviceProc (targetWindow, instance, device, #name, &slot); } ())


	static bool UpdateManagedVulkanDescriptorSets (Window* targetWindow, VkInstance instance, VkDevice device, const std::vector<int>& packed) {

		if (packed.empty ()) return true;

		PFN_vkUpdateDescriptorSets vkUpdateDescriptorSets =
			LIME_VK_DEVICE_PROC (vkUpdateDescriptorSets);
		if (!vkUpdateDescriptorSets) return false;

		int writeCount = packed[0];
		if (writeCount < 0) return false;

		std::vector<VkDescriptorBufferInfo> bufferInfos;
		std::vector<VkDescriptorImageInfo> imageInfos;
		std::vector<VkWriteDescriptorSet> descriptorWrites;
		bufferInfos.reserve ((size_t)writeCount);
		imageInfos.reserve ((size_t)writeCount);
		descriptorWrites.reserve ((size_t)writeCount);

		size_t index = 1;
		for (int i = 0; i < writeCount; ++i) {

			if (index >= packed.size ()) return false;
			int kind = packed[index++];

			VkWriteDescriptorSet write;
			memset (&write, 0, sizeof (write));
			write.sType = VK_STRUCTURE_TYPE_WRITE_DESCRIPTOR_SET;
			write.descriptorCount = 1;

			if (kind == 0) {

				if (index + 11 > packed.size ()) return false;
				write.dstSet = (VkDescriptorSet)CombineVulkanHandle (packed[index], packed[index + 1]);
				write.dstBinding = (uint32_t)packed[index + 2];
				write.dstArrayElement = (uint32_t)packed[index + 3];
				write.descriptorType = (VkDescriptorType)packed[index + 4];

				VkDescriptorBufferInfo bufferInfo;
				memset (&bufferInfo, 0, sizeof (bufferInfo));
				bufferInfo.buffer = (VkBuffer)CombineVulkanHandle (packed[index + 5], packed[index + 6]);
				bufferInfo.offset = (VkDeviceSize)CombineVulkanHandle (packed[index + 7], packed[index + 8]);
				bufferInfo.range = NormalizeVulkanRangeSize (CombineVulkanHandle (packed[index + 9], packed[index + 10]));
				bufferInfos.push_back (bufferInfo);
				write.pBufferInfo = &bufferInfos[bufferInfos.size () - 1];
				index += 11;

			} else if (kind == 1) {

				if (index + 10 > packed.size ()) return false;
				write.dstSet = (VkDescriptorSet)CombineVulkanHandle (packed[index], packed[index + 1]);
				write.dstBinding = (uint32_t)packed[index + 2];
				write.dstArrayElement = (uint32_t)packed[index + 3];
				write.descriptorType = (VkDescriptorType)packed[index + 4];

				VkDescriptorImageInfo imageInfo;
				memset (&imageInfo, 0, sizeof (imageInfo));
				imageInfo.imageView = (VkImageView)CombineVulkanHandle (packed[index + 5], packed[index + 6]);
				imageInfo.sampler = (VkSampler)CombineVulkanHandle (packed[index + 7], packed[index + 8]);
				imageInfo.imageLayout = (VkImageLayout)packed[index + 9];
				imageInfos.push_back (imageInfo);
				write.pImageInfo = &imageInfos[imageInfos.size () - 1];
				index += 10;

			} else {

				lastVKError = "Invalid Vulkan descriptor write kind";
				return false;

			}

			if (!write.dstSet) return false;
			descriptorWrites.push_back (write);

		}

		vkUpdateDescriptorSets (device, (uint32_t)descriptorWrites.size (), descriptorWrites.empty () ? 0 : descriptorWrites.data (), 0, 0);
		lastVKError.clear ();
		return true;

	}


	// The optional device features VK's FEATURE_ bits stand for, the ones the
	// API's samplers, pipelines and indirect draws can need (#2699)
	static int GetManagedVulkanFeatureBits (const VkPhysicalDeviceFeatures& features) {

		return (features.samplerAnisotropy ? 1 : 0) | (features.fillModeNonSolid ? 2 : 0) | (features.multiDrawIndirect ? 4 : 0);

	}


	// VK_KHR_portability_subset is provisional, so vulkan.h names it only with VK_ENABLE_BETA_EXTENSIONS, and an
	// #ifdef on VK_KHR_PORTABILITY_SUBSET_EXTENSION_NAME was always false. A device that has it, as MoltenVK's do, must
	// be made with it enabled
	static const char* const VULKAN_PORTABILITY_SUBSET_EXTENSION_NAME = "VK_KHR_portability_subset";


	static bool CreateManagedVulkanDevice (Window* targetWindow, VkInstance instance, VkPhysicalDevice physicalDevice, uint32_t queueFamilyIndex,
		const std::vector<std::string>& requestedExtensions, int features, VkDevice* outDevice, VkQueue* outQueue) {

		LogVulkanNativeBootstrap ("CreateManagedVulkanDevice: begin");
		if (!targetWindow || !instance || !physicalDevice || !outDevice || !outQueue) {

			lastVKError = "Missing Vulkan instance, physical device, or output device";
			LogVulkanNativeBootstrap ("CreateManagedVulkanDevice: missing input");
			return false;

		}

		*outDevice = VK_NULL_HANDLE;
		*outQueue = VK_NULL_HANDLE;

		PFN_vkGetInstanceProcAddr vkGetInstanceProcAddr = (PFN_vkGetInstanceProcAddr)targetWindow->GetVulkanInstanceProcAddr ();
		LogVulkanNativeBootstrap ("CreateManagedVulkanDevice: acquired vkGetInstanceProcAddr");
		if (!vkGetInstanceProcAddr) {

			lastVKError = "SDL did not expose vkGetInstanceProcAddr";
			LogVulkanNativeBootstrap ("CreateManagedVulkanDevice: missing vkGetInstanceProcAddr");
			return false;

		}

		PFN_vkCreateDevice vkCreateDevice = (PFN_vkCreateDevice)vkGetInstanceProcAddr (instance, "vkCreateDevice");
		PFN_vkGetDeviceProcAddr vkGetDeviceProcAddr = (PFN_vkGetDeviceProcAddr)vkGetInstanceProcAddr (instance, "vkGetDeviceProcAddr");
		PFN_vkEnumerateDeviceExtensionProperties vkEnumerateDeviceExtensionProperties =
			(PFN_vkEnumerateDeviceExtensionProperties)vkGetInstanceProcAddr (instance, "vkEnumerateDeviceExtensionProperties");
		PFN_vkGetPhysicalDeviceQueueFamilyProperties vkGetPhysicalDeviceQueueFamilyProperties =
			(PFN_vkGetPhysicalDeviceQueueFamilyProperties)vkGetInstanceProcAddr (instance, "vkGetPhysicalDeviceQueueFamilyProperties");
		LogVulkanNativeBootstrap ("CreateManagedVulkanDevice: loaded device creation procs");

		if (!vkCreateDevice || !vkGetDeviceProcAddr || !vkEnumerateDeviceExtensionProperties || !vkGetPhysicalDeviceQueueFamilyProperties) {

			lastVKError = "Missing required Vulkan device creation functions";
			LogVulkanNativeBootstrap ("CreateManagedVulkanDevice: missing required procs");
			return false;

		}

		uint32_t queueFamilyCount = 0;
		LogVulkanNativeBootstrap ("CreateManagedVulkanDevice: query queue family count");
		vkGetPhysicalDeviceQueueFamilyProperties (physicalDevice, &queueFamilyCount, 0);
		if (queueFamilyIndex >= queueFamilyCount) {

			lastVKError = "Invalid Vulkan queue family index";
			LogVulkanNativeBootstrap ("CreateManagedVulkanDevice: invalid queue family index");
			return false;

		}

		float queuePriority = 1.0f;
		VkDeviceQueueCreateInfo queueCreateInfo;
		memset (&queueCreateInfo, 0, sizeof (queueCreateInfo));
		queueCreateInfo.sType = VK_STRUCTURE_TYPE_DEVICE_QUEUE_CREATE_INFO;
		queueCreateInfo.queueFamilyIndex = queueFamilyIndex;
		queueCreateInfo.queueCount = 1;
		queueCreateInfo.pQueuePriorities = &queuePriority;

		std::vector<const char*> deviceExtensions;
		for (size_t i = 0; i < requestedExtensions.size (); ++i) {

			deviceExtensions.push_back (requestedExtensions[i].c_str ());

		}

		uint32_t extensionCount = 0;
		LogVulkanNativeBootstrap ("CreateManagedVulkanDevice: enumerate device extension count");
		VkResult extensionResult = vkEnumerateDeviceExtensionProperties (physicalDevice, 0, &extensionCount, 0);
		if (extensionResult != VK_SUCCESS) {

			lastVKError = "Could not enumerate Vulkan device extensions";
			LogVulkanNativeBootstrap ("CreateManagedVulkanDevice: extension count enumeration failed");
			return false;

		}

		std::vector<VkExtensionProperties> availableExtensions (extensionCount);
		if (extensionCount > 0) {

			LogVulkanNativeBootstrap ("CreateManagedVulkanDevice: enumerate device extensions");
			extensionResult = vkEnumerateDeviceExtensionProperties (physicalDevice, 0, &extensionCount, availableExtensions.data ());
			if (extensionResult != VK_SUCCESS) {

				lastVKError = "Could not enumerate Vulkan device extensions";
				LogVulkanNativeBootstrap ("CreateManagedVulkanDevice: extension enumeration failed");
				return false;

			}

		}

		bool portabilitySubsetSupported = false;
		bool portabilitySubsetRequested = false;

		for (size_t i = 0; i < requestedExtensions.size (); ++i) {

			bool extensionSupported = false;

			for (size_t e = 0; e < availableExtensions.size (); ++e) {

				if (strcmp (availableExtensions[e].extensionName, requestedExtensions[i].c_str ()) == 0) {

					extensionSupported = true;
					break;

				}

			}

			if (!extensionSupported) {

				lastVKError = std::string ("Vulkan physical device does not support ") + requestedExtensions[i];
				LogVulkanNativeBootstrap ("CreateManagedVulkanDevice: requested extension missing");
				return false;

			}

			if (strcmp (requestedExtensions[i].c_str (), VULKAN_PORTABILITY_SUBSET_EXTENSION_NAME) == 0) {

				portabilitySubsetRequested = true;

			}

		}

		for (size_t i = 0; i < availableExtensions.size (); ++i) {

			if (strcmp (availableExtensions[i].extensionName, VULKAN_PORTABILITY_SUBSET_EXTENSION_NAME) == 0) {

				portabilitySubsetSupported = true;
				break;

			}

		}

		if (portabilitySubsetSupported && !portabilitySubsetRequested) {

			deviceExtensions.push_back (VULKAN_PORTABILITY_SUBSET_EXTENSION_NAME);

		}

		// The features asked for, each of which the device must have, where the
		// device was made with every one off, so the API's options that need
		// one were invalid usage (#2699)
		VkPhysicalDeviceFeatures deviceFeatures;
		memset (&deviceFeatures, 0, sizeof (deviceFeatures));

		if (features != 0) {

			VkPhysicalDeviceFeatures supported;
			memset (&supported, 0, sizeof (supported));
			PFN_vkGetPhysicalDeviceFeatures vkGetPhysicalDeviceFeatures = (PFN_vkGetPhysicalDeviceFeatures)vkGetInstanceProcAddr (instance, "vkGetPhysicalDeviceFeatures");
			if (vkGetPhysicalDeviceFeatures) vkGetPhysicalDeviceFeatures (physicalDevice, &supported);

			if ((features & ~GetManagedVulkanFeatureBits (supported)) != 0) {

				lastVKError = "The Vulkan physical device lacks a feature asked for";
				return false;

			}

			deviceFeatures.samplerAnisotropy = (features & 1) ? VK_TRUE : VK_FALSE;
			deviceFeatures.fillModeNonSolid = (features & 2) ? VK_TRUE : VK_FALSE;
			deviceFeatures.multiDrawIndirect = (features & 4) ? VK_TRUE : VK_FALSE;

		}

		VkDeviceCreateInfo createInfo;
		memset (&createInfo, 0, sizeof (createInfo));
		createInfo.sType = VK_STRUCTURE_TYPE_DEVICE_CREATE_INFO;
		createInfo.queueCreateInfoCount = 1;
		createInfo.pQueueCreateInfos = &queueCreateInfo;
		createInfo.pEnabledFeatures = &deviceFeatures;
		createInfo.enabledExtensionCount = (uint32_t)deviceExtensions.size ();
		createInfo.ppEnabledExtensionNames = deviceExtensions.empty () ? 0 : deviceExtensions.data ();

		VkResult result = vkCreateDevice (physicalDevice, &createInfo, 0, outDevice);
		LogVulkanNativeBootstrap ("CreateManagedVulkanDevice: returned from vkCreateDevice");
		if (result != VK_SUCCESS) {

			lastVKError = "vkCreateDevice failed";
			LogVulkanNativeBootstrap ("CreateManagedVulkanDevice: vkCreateDevice failed");
			return false;

		}

		PFN_vkGetDeviceQueue vkGetDeviceQueue = (PFN_vkGetDeviceQueue)vkGetDeviceProcAddr (*outDevice, "vkGetDeviceQueue");
		LogVulkanNativeBootstrap ("CreateManagedVulkanDevice: loaded vkGetDeviceQueue");
		if (!vkGetDeviceQueue) {

			PFN_vkDestroyDevice vkDestroyDevice = (PFN_vkDestroyDevice)vkGetDeviceProcAddr (*outDevice, "vkDestroyDevice");
			if (vkDestroyDevice) vkDestroyDevice (*outDevice, 0);
			*outDevice = VK_NULL_HANDLE;
			lastVKError = "Missing Vulkan device queue function";
			LogVulkanNativeBootstrap ("CreateManagedVulkanDevice: missing vkGetDeviceQueue");
			return false;

		}

		LogVulkanNativeBootstrap ("CreateManagedVulkanDevice: get device queue");
		vkGetDeviceQueue (*outDevice, queueFamilyIndex, 0, outQueue);
		if (!*outQueue) {

			PFN_vkDestroyDevice vkDestroyDevice = (PFN_vkDestroyDevice)vkGetDeviceProcAddr (*outDevice, "vkDestroyDevice");
			if (vkDestroyDevice) vkDestroyDevice (*outDevice, 0);
			*outDevice = VK_NULL_HANDLE;
			lastVKError = "Failed to get Vulkan device queue";
			LogVulkanNativeBootstrap ("CreateManagedVulkanDevice: device queue was null");
			return false;

		}

		lastVKError.clear ();
		LogVulkanNativeBootstrap ("CreateManagedVulkanDevice: success");
		return true;

	}


	struct ManagedVulkanSwapchain {

		VkSwapchainKHR handle;
		VkFormat format;
		VkColorSpaceKHR colorSpace;
		VkExtent2D extent;
		VkPresentModeKHR presentMode;
		uint32_t imageCount;

	};


	static VkPresentModeKHR ChooseManagedVulkanPresentMode (const std::vector<VkPresentModeKHR>& presentModes, VkPresentModeKHR requestedPresentMode) {

		bool hasRequested = false;
		bool hasFifo = false;
		bool hasMailbox = false;
		bool hasImmediate = false;

		for (size_t i = 0; i < presentModes.size (); ++i) {

			if (presentModes[i] == requestedPresentMode) hasRequested = true;
			if (presentModes[i] == VK_PRESENT_MODE_FIFO_KHR) hasFifo = true;
			if (presentModes[i] == VK_PRESENT_MODE_MAILBOX_KHR) hasMailbox = true;
			if (presentModes[i] == VK_PRESENT_MODE_IMMEDIATE_KHR) hasImmediate = true;

		}

		if (hasRequested) return requestedPresentMode;
		if (hasFifo) return VK_PRESENT_MODE_FIFO_KHR;
		if (hasMailbox) return VK_PRESENT_MODE_MAILBOX_KHR;
		if (hasImmediate) return VK_PRESENT_MODE_IMMEDIATE_KHR;
		return VK_PRESENT_MODE_FIFO_KHR;

	}


#ifndef OPENFL_HASHLINK
	static value CreateVulkanSwapchainValue (const ManagedVulkanSwapchain& swapchain) {

		value result = alloc_empty_object ();
		alloc_field (result, val_id ("handle"), CreateVulkanHandleValue ((uint64_t)swapchain.handle));
		alloc_field (result, val_id ("format"), alloc_int ((int)swapchain.format));
		alloc_field (result, val_id ("colorSpace"), alloc_int ((int)swapchain.colorSpace));
		alloc_field (result, val_id ("width"), alloc_int ((int)swapchain.extent.width));
		alloc_field (result, val_id ("height"), alloc_int ((int)swapchain.extent.height));
		alloc_field (result, val_id ("imageCount"), alloc_int ((int)swapchain.imageCount));
		alloc_field (result, val_id ("presentMode"), alloc_int ((int)swapchain.presentMode));
		return result;

	}
#endif


#ifdef OPENFL_HASHLINK
	static vdynamic* HLCreateVulkanSwapchainValue (const ManagedVulkanSwapchain& swapchain) {

		const int id_handle = hl_hash_utf8 ("handle");
		const int id_format = hl_hash_utf8 ("format");
		const int id_colorSpace = hl_hash_utf8 ("colorSpace");
		const int id_width = hl_hash_utf8 ("width");
		const int id_height = hl_hash_utf8 ("height");
		const int id_imageCount = hl_hash_utf8 ("imageCount");
		const int id_presentMode = hl_hash_utf8 ("presentMode");

		vdynamic* result = (vdynamic*)hl_alloc_dynobj ();
		hl_dyn_setp (result, id_handle, &hlt_dynobj, HLCreateVulkanHandleValue ((uint64_t)swapchain.handle));
		hl_dyn_seti (result, id_format, &hlt_i32, (int)swapchain.format);
		hl_dyn_seti (result, id_colorSpace, &hlt_i32, (int)swapchain.colorSpace);
		hl_dyn_seti (result, id_width, &hlt_i32, (int)swapchain.extent.width);
		hl_dyn_seti (result, id_height, &hlt_i32, (int)swapchain.extent.height);
		hl_dyn_seti (result, id_imageCount, &hlt_i32, (int)swapchain.imageCount);
		hl_dyn_seti (result, id_presentMode, &hlt_i32, (int)swapchain.presentMode);
		return result;

	}
#endif


#ifndef OPENFL_HASHLINK
	static value CreateVulkanAcquireValue (VkResult acquireResult, int imageIndex) {

		value result = alloc_empty_object ();
		alloc_field (result, val_id ("result"), alloc_int ((int)acquireResult));
		alloc_field (result, val_id ("imageIndex"), alloc_int (imageIndex));
		return result;

	}
#endif


#ifdef OPENFL_HASHLINK
	static vdynamic* HLCreateVulkanAcquireValue (VkResult acquireResult, int imageIndex) {

		const int id_result = hl_hash_utf8 ("result");
		const int id_imageIndex = hl_hash_utf8 ("imageIndex");

		vdynamic* result = (vdynamic*)hl_alloc_dynobj ();
		hl_dyn_seti (result, id_result, &hlt_i32, (int)acquireResult);
		hl_dyn_seti (result, id_imageIndex, &hlt_i32, imageIndex);
		return result;

	}
#endif


#ifndef OPENFL_HASHLINK
	static value CreateVulkanMemoryRequirementsValue (const VkMemoryRequirements& requirements) {

		value result = alloc_empty_object ();
		alloc_field (result, val_id ("size"), CreateVulkanHandleValue ((uint64_t)requirements.size));
		alloc_field (result, val_id ("alignment"), CreateVulkanHandleValue ((uint64_t)requirements.alignment));
		alloc_field (result, val_id ("memoryTypeBits"), alloc_int ((int)requirements.memoryTypeBits));
		return result;

	}
#endif


#ifdef OPENFL_HASHLINK
	static vdynamic* HLCreateVulkanMemoryRequirementsValue (const VkMemoryRequirements& requirements) {

		const int id_size = hl_hash_utf8 ("size");
		const int id_alignment = hl_hash_utf8 ("alignment");
		const int id_memoryTypeBits = hl_hash_utf8 ("memoryTypeBits");

		vdynamic* result = (vdynamic*)hl_alloc_dynobj ();
		hl_dyn_setp (result, id_size, &hlt_dynobj, HLCreateVulkanHandleValue ((uint64_t)requirements.size));
		hl_dyn_setp (result, id_alignment, &hlt_dynobj, HLCreateVulkanHandleValue ((uint64_t)requirements.alignment));
		hl_dyn_seti (result, id_memoryTypeBits, &hlt_i32, (int)requirements.memoryTypeBits);
		return result;

	}
#endif


#ifndef OPENFL_HASHLINK
	static value CreateVulkanMemoryValue (VkDeviceMemory memory, uint32_t memoryTypeIndex) {

		value result = alloc_empty_object ();
		alloc_field (result, val_id ("handle"), CreateVulkanHandleValue ((uint64_t)memory));
		alloc_field (result, val_id ("memoryTypeIndex"), alloc_int ((int)memoryTypeIndex));
		return result;

	}
#endif


#ifdef OPENFL_HASHLINK
	static vdynamic* HLCreateVulkanMemoryValue (VkDeviceMemory memory, uint32_t memoryTypeIndex) {

		const int id_handle = hl_hash_utf8 ("handle");
		const int id_memoryTypeIndex = hl_hash_utf8 ("memoryTypeIndex");

		vdynamic* result = (vdynamic*)hl_alloc_dynobj ();
		hl_dyn_setp (result, id_handle, &hlt_dynobj, HLCreateVulkanHandleValue ((uint64_t)memory));
		hl_dyn_seti (result, id_memoryTypeIndex, &hlt_i32, (int)memoryTypeIndex);
		return result;

	}
#endif


#ifndef OPENFL_HASHLINK
	static std::vector<int> GetVulkanIntVector (value data) {

		std::vector<int> result;
		if (val_is_null (data)) return result;

		int length = val_array_size (data);
		result.reserve (length);
		for (int i = 0; i < length; ++i) {

			result.push_back (val_int (val_array_i (data, i)));

		}

		return result;

	}
#endif


#ifdef OPENFL_HASHLINK
	static std::vector<int> GetHLVulkanIntVector (hl_varray* data) {

		std::vector<int> result;
		if (!data) return result;

		result.reserve (data->size);
		int* values = hl_aptr (data, int);
		for (int i = 0; i < data->size; ++i) {

			result.push_back (values[i]);

		}

		return result;

	}
#endif


#ifndef OPENFL_HASHLINK
	static std::vector<double> GetVulkanDoubleVector (value data) {

		std::vector<double> result;
		if (val_is_null (data)) return result;

		int length = val_array_size (data);
		result.reserve (length);
		for (int i = 0; i < length; ++i) {

			result.push_back (val_number (val_array_i (data, i)));

		}

		return result;

	}
#endif


#ifdef OPENFL_HASHLINK
	static std::vector<double> GetHLVulkanDoubleVector (hl_varray* data) {

		std::vector<double> result;
		if (!data) return result;

		result.reserve (data->size);
		double* values = hl_aptr (data, double);
		for (int i = 0; i < data->size; ++i) {

			result.push_back (values[i]);

		}

		return result;

	}
#endif


	static bool FindManagedVulkanMemoryType (Window* targetWindow, VkInstance instance, VkPhysicalDevice physicalDevice, uint32_t typeFilter,
		VkMemoryPropertyFlags properties, uint32_t* outMemoryTypeIndex) {

		if (!targetWindow || !instance || !physicalDevice || !outMemoryTypeIndex) {

			lastVKError = "Missing Vulkan window, instance, physical device, or memory type output";
			return false;

		}

		PFN_vkGetInstanceProcAddr vkGetInstanceProcAddr = (PFN_vkGetInstanceProcAddr)targetWindow->GetVulkanInstanceProcAddr ();
		if (!vkGetInstanceProcAddr) {

			lastVKError = "SDL did not expose vkGetInstanceProcAddr";
			return false;

		}

		PFN_vkGetPhysicalDeviceMemoryProperties vkGetPhysicalDeviceMemoryProperties =
			(PFN_vkGetPhysicalDeviceMemoryProperties)vkGetInstanceProcAddr (instance, "vkGetPhysicalDeviceMemoryProperties");
		if (!vkGetPhysicalDeviceMemoryProperties) {

			lastVKError = "Missing Vulkan physical device memory properties function";
			return false;

		}

		VkPhysicalDeviceMemoryProperties memoryProperties;
		memset (&memoryProperties, 0, sizeof (memoryProperties));
		vkGetPhysicalDeviceMemoryProperties (physicalDevice, &memoryProperties);

		for (uint32_t i = 0; i < memoryProperties.memoryTypeCount; ++i) {

			if ((typeFilter & (1u << i)) && (memoryProperties.memoryTypes[i].propertyFlags & properties) == properties) {

				*outMemoryTypeIndex = i;
				lastVKError.clear ();
				return true;

			}

		}

		lastVKError = "Failed to find a compatible Vulkan memory type";
		return false;

	}


	static bool CreateManagedVulkanSwapchain (Window* targetWindow, VkInstance instance, VkPhysicalDevice physicalDevice, VkDevice device,
		VkSurfaceKHR surface, uint32_t queueFamilyIndex, int requestedWidth, int requestedHeight, VkPresentModeKHR requestedPresentMode,
		VkSwapchainKHR oldSwapchain, ManagedVulkanSwapchain* outSwapchain) {

		if (!targetWindow || !instance || !physicalDevice || !device || !surface || !outSwapchain) {

			lastVKError = "Missing Vulkan window, instance, device, surface, or output swapchain";
			return false;

		}

		outSwapchain->handle = VK_NULL_HANDLE;
		outSwapchain->format = VK_FORMAT_UNDEFINED;
		outSwapchain->colorSpace = VK_COLOR_SPACE_SRGB_NONLINEAR_KHR;
		outSwapchain->extent.width = 0;
		outSwapchain->extent.height = 0;
		outSwapchain->presentMode = VK_PRESENT_MODE_FIFO_KHR;
		outSwapchain->imageCount = 0;

		PFN_vkGetInstanceProcAddr vkGetInstanceProcAddr = (PFN_vkGetInstanceProcAddr)targetWindow->GetVulkanInstanceProcAddr ();
		if (!vkGetInstanceProcAddr) {

			lastVKError = "SDL did not expose vkGetInstanceProcAddr";
			return false;

		}

		PFN_vkGetPhysicalDeviceSurfaceCapabilitiesKHR vkGetPhysicalDeviceSurfaceCapabilitiesKHR =
			(PFN_vkGetPhysicalDeviceSurfaceCapabilitiesKHR)vkGetInstanceProcAddr (instance, "vkGetPhysicalDeviceSurfaceCapabilitiesKHR");
		PFN_vkGetPhysicalDeviceSurfaceFormatsKHR vkGetPhysicalDeviceSurfaceFormatsKHR =
			(PFN_vkGetPhysicalDeviceSurfaceFormatsKHR)vkGetInstanceProcAddr (instance, "vkGetPhysicalDeviceSurfaceFormatsKHR");
		PFN_vkGetPhysicalDeviceSurfacePresentModesKHR vkGetPhysicalDeviceSurfacePresentModesKHR =
			(PFN_vkGetPhysicalDeviceSurfacePresentModesKHR)vkGetInstanceProcAddr (instance, "vkGetPhysicalDeviceSurfacePresentModesKHR");
		PFN_vkGetPhysicalDeviceSurfaceSupportKHR vkGetPhysicalDeviceSurfaceSupportKHR =
			(PFN_vkGetPhysicalDeviceSurfaceSupportKHR)vkGetInstanceProcAddr (instance, "vkGetPhysicalDeviceSurfaceSupportKHR");

		if (!vkGetPhysicalDeviceSurfaceCapabilitiesKHR || !vkGetPhysicalDeviceSurfaceFormatsKHR || !vkGetPhysicalDeviceSurfacePresentModesKHR) {

			lastVKError = "Missing required Vulkan surface functions";
			return false;

		}

		if (vkGetPhysicalDeviceSurfaceSupportKHR) {

			VkBool32 supportsPresent = VK_FALSE;
			VkResult supportResult = vkGetPhysicalDeviceSurfaceSupportKHR (physicalDevice, queueFamilyIndex, surface, &supportsPresent);
			if (supportResult != VK_SUCCESS || supportsPresent == VK_FALSE) {

				lastVKError = "Vulkan queue family does not support presenting to this surface";
				return false;

			}

		}

		VkSurfaceCapabilitiesKHR capabilities;
		memset (&capabilities, 0, sizeof (capabilities));
		VkResult result = vkGetPhysicalDeviceSurfaceCapabilitiesKHR (physicalDevice, surface, &capabilities);
		if (result != VK_SUCCESS) {

			lastVKError = "vkGetPhysicalDeviceSurfaceCapabilitiesKHR failed";
			return false;

		}

		uint32_t formatCount = 0;
		result = vkGetPhysicalDeviceSurfaceFormatsKHR (physicalDevice, surface, &formatCount, 0);
		if (result != VK_SUCCESS || formatCount == 0) {

			lastVKError = "Failed to query Vulkan surface formats";
			return false;

		}

		std::vector<VkSurfaceFormatKHR> formats (formatCount);
		result = vkGetPhysicalDeviceSurfaceFormatsKHR (physicalDevice, surface, &formatCount, formats.data ());
		if (result != VK_SUCCESS) {

			lastVKError = "vkGetPhysicalDeviceSurfaceFormatsKHR failed";
			return false;

		}

		VkSurfaceFormatKHR surfaceFormat = formats[0];
		if (formats.size () == 1 && formats[0].format == VK_FORMAT_UNDEFINED) {

			surfaceFormat.format = VK_FORMAT_B8G8R8A8_UNORM;
			surfaceFormat.colorSpace = VK_COLOR_SPACE_SRGB_NONLINEAR_KHR;

		} else {

			for (size_t i = 0; i < formats.size (); ++i) {

				if (formats[i].format == VK_FORMAT_B8G8R8A8_UNORM && formats[i].colorSpace == VK_COLOR_SPACE_SRGB_NONLINEAR_KHR) {

					surfaceFormat = formats[i];
					break;

				}

			}

		}

		uint32_t presentModeCount = 0;
		result = vkGetPhysicalDeviceSurfacePresentModesKHR (physicalDevice, surface, &presentModeCount, 0);
		if (result != VK_SUCCESS) {

			lastVKError = "Failed to query Vulkan present modes";
			return false;

		}

		std::vector<VkPresentModeKHR> presentModes (presentModeCount > 0 ? presentModeCount : 1, VK_PRESENT_MODE_FIFO_KHR);
		if (presentModeCount > 0) {

			result = vkGetPhysicalDeviceSurfacePresentModesKHR (physicalDevice, surface, &presentModeCount, presentModes.data ());
			if (result != VK_SUCCESS) {

				lastVKError = "vkGetPhysicalDeviceSurfacePresentModesKHR failed";
				return false;

			}

		}

		int drawableWidth = requestedWidth;
		int drawableHeight = requestedHeight;
		if (drawableWidth <= 0 || drawableHeight <= 0) {

			drawableWidth = 0;
			drawableHeight = 0;
			targetWindow->GetVulkanDrawableSize (&drawableWidth, &drawableHeight);

		}

		if (drawableWidth <= 0 || drawableHeight <= 0) {

			lastVKError = "Vulkan drawable size is zero";
			return false;

		}

		VkExtent2D extent;
		if (capabilities.currentExtent.width != UINT32_MAX) {

			extent = capabilities.currentExtent;

		} else {

			extent.width = (uint32_t)(std::max) ((int)capabilities.minImageExtent.width,
				(std::min) (drawableWidth, (int)capabilities.maxImageExtent.width));
			extent.height = (uint32_t)(std::max) ((int)capabilities.minImageExtent.height,
				(std::min) (drawableHeight, (int)capabilities.maxImageExtent.height));

		}

		// A minimised window's surface is 0x0 while SDL keeps its restored
		// drawable size, and Vulkan allows no zero-sized swapchain (#2695)
		if (extent.width == 0 || extent.height == 0) {

			lastVKError = "Vulkan surface extent is zero";
			return false;

		}

		if ((capabilities.supportedUsageFlags & VK_IMAGE_USAGE_COLOR_ATTACHMENT_BIT) == 0) {

			lastVKError = "Vulkan surface images do not support color attachments";
			return false;

		}

		VkImageUsageFlags imageUsage = VK_IMAGE_USAGE_COLOR_ATTACHMENT_BIT;
		if (capabilities.supportedUsageFlags & VK_IMAGE_USAGE_TRANSFER_DST_BIT) {

			imageUsage |= VK_IMAGE_USAGE_TRANSFER_DST_BIT;

		}
		if (capabilities.supportedUsageFlags & VK_IMAGE_USAGE_TRANSFER_SRC_BIT) {

			imageUsage |= VK_IMAGE_USAGE_TRANSFER_SRC_BIT;

		}

		uint32_t imageCount = capabilities.minImageCount + 1;
		if (capabilities.maxImageCount > 0 && imageCount > capabilities.maxImageCount) {

			imageCount = capabilities.maxImageCount;

		}

		VkCompositeAlphaFlagBitsKHR compositeAlpha = VK_COMPOSITE_ALPHA_OPAQUE_BIT_KHR;
		const bool transparentWindow = targetWindow && ((targetWindow->flags & WINDOW_FLAG_TRANSPARENT) != 0);
		const VkCompositeAlphaFlagBitsKHR opaqueCompositeAlphaFlags[] = {
			VK_COMPOSITE_ALPHA_OPAQUE_BIT_KHR,
			VK_COMPOSITE_ALPHA_PRE_MULTIPLIED_BIT_KHR,
			VK_COMPOSITE_ALPHA_POST_MULTIPLIED_BIT_KHR,
			VK_COMPOSITE_ALPHA_INHERIT_BIT_KHR
		};
		const VkCompositeAlphaFlagBitsKHR transparentCompositeAlphaFlags[] = {
			VK_COMPOSITE_ALPHA_PRE_MULTIPLIED_BIT_KHR,
			VK_COMPOSITE_ALPHA_POST_MULTIPLIED_BIT_KHR,
			VK_COMPOSITE_ALPHA_INHERIT_BIT_KHR,
			VK_COMPOSITE_ALPHA_OPAQUE_BIT_KHR
		};
		const VkCompositeAlphaFlagBitsKHR* compositeAlphaFlags = transparentWindow ? transparentCompositeAlphaFlags : opaqueCompositeAlphaFlags;
		const size_t compositeAlphaFlagCount = transparentWindow
			? sizeof (transparentCompositeAlphaFlags) / sizeof (transparentCompositeAlphaFlags[0])
			: sizeof (opaqueCompositeAlphaFlags) / sizeof (opaqueCompositeAlphaFlags[0]);

		for (size_t i = 0; i < compositeAlphaFlagCount; ++i) {

			if (capabilities.supportedCompositeAlpha & compositeAlphaFlags[i]) {

				compositeAlpha = compositeAlphaFlags[i];
				break;

			}

		}

		PFN_vkCreateSwapchainKHR vkCreateSwapchainKHR = LIME_VK_DEVICE_PROC (vkCreateSwapchainKHR);
		PFN_vkGetSwapchainImagesKHR vkGetSwapchainImagesKHR = LIME_VK_DEVICE_PROC (vkGetSwapchainImagesKHR);
		if (!vkCreateSwapchainKHR || !vkGetSwapchainImagesKHR) return false;

		VkSwapchainCreateInfoKHR createInfo;
		memset (&createInfo, 0, sizeof (createInfo));
		createInfo.sType = VK_STRUCTURE_TYPE_SWAPCHAIN_CREATE_INFO_KHR;
		createInfo.surface = surface;
		createInfo.minImageCount = imageCount;
		createInfo.imageFormat = surfaceFormat.format;
		createInfo.imageColorSpace = surfaceFormat.colorSpace;
		createInfo.imageExtent = extent;
		createInfo.imageArrayLayers = 1;
		createInfo.imageUsage = imageUsage;
		createInfo.imageSharingMode = VK_SHARING_MODE_EXCLUSIVE;
		createInfo.preTransform = capabilities.currentTransform;
		createInfo.compositeAlpha = compositeAlpha;
		createInfo.presentMode = ChooseManagedVulkanPresentMode (presentModes, requestedPresentMode);
		createInfo.clipped = VK_TRUE;
		createInfo.oldSwapchain = oldSwapchain;

		VkSwapchainKHR swapchain = VK_NULL_HANDLE;
		result = vkCreateSwapchainKHR (device, &createInfo, 0, &swapchain);
		if (result != VK_SUCCESS) {

			lastVKError = "vkCreateSwapchainKHR failed";
			return false;

		}

		uint32_t swapchainImageCount = 0;
		result = vkGetSwapchainImagesKHR (device, swapchain, &swapchainImageCount, 0);
		if (result != VK_SUCCESS || swapchainImageCount == 0) {

			PFN_vkDestroySwapchainKHR vkDestroySwapchainKHR = LIME_VK_DEVICE_PROC (vkDestroySwapchainKHR);
			if (vkDestroySwapchainKHR) vkDestroySwapchainKHR (device, swapchain, 0);
			lastVKError = "Failed to query Vulkan swapchain images";
			return false;

		}

		outSwapchain->handle = swapchain;
		outSwapchain->format = surfaceFormat.format;
		outSwapchain->colorSpace = surfaceFormat.colorSpace;
		outSwapchain->extent = extent;
		outSwapchain->presentMode = createInfo.presentMode;
		managedVulkanSwapchainModes[(uint64_t)swapchain] = createInfo.presentMode;
		outSwapchain->imageCount = swapchainImageCount;
		lastVKError.clear ();
		return true;

	}
#endif

#ifndef OPENFL_HASHLINK
	value lime_window_get_vulkan_instance_extensions (value window) {

		Window* targetWindow = (Window*)val_data (window);
		unsigned int count = 0;

		if (!targetWindow->GetVulkanInstanceExtensions (&count, 0) || count == 0) {

			return alloc_array (0);

		}

		std::vector<const char*> names (count);
		if (!targetWindow->GetVulkanInstanceExtensions (&count, names.data ())) {

			return alloc_array (0);

		}

		value result = alloc_array (count);

		for (unsigned int i = 0; i < count; ++i) {

			val_array_set_i (result, i, alloc_string (names[i]));

		}

		return result;

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM hl_varray* HL_NAME(hl_window_get_vulkan_instance_extensions) (HL_CFFIPointer* window) {

		Window* targetWindow = (Window*)window->ptr;
		unsigned int count = 0;

		if (!targetWindow->GetVulkanInstanceExtensions (&count, 0) || count == 0) {

			return hl_alloc_array (&hlt_bytes, 0);

		}

		std::vector<const char*> names (count);
		if (!targetWindow->GetVulkanInstanceExtensions (&count, names.data ())) {

			return hl_alloc_array (&hlt_bytes, 0);

		}

		hl_varray* result = (hl_varray*)hl_alloc_array (&hlt_bytes, count);
		vbyte** resultData = hl_aptr (result, vbyte*);

		for (unsigned int i = 0; i < count; ++i) {

			*resultData++ = hl_copy_bytes ((const vbyte*)names[i], (int)std::strlen (names[i]) + 1);

		}

		return result;

	}
#endif


#ifndef OPENFL_HASHLINK
	value lime_window_get_vulkan_drawable_size (value window) {

		Window* targetWindow = (Window*)val_data (window);
		int width = 0;
		int height = 0;
		targetWindow->GetVulkanDrawableSize (&width, &height);

		value result = alloc_empty_object ();
		alloc_field (result, val_id ("width"), alloc_int (width));
		alloc_field (result, val_id ("height"), alloc_int (height));
		return result;

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM vdynamic* HL_NAME(hl_window_get_vulkan_drawable_size) (HL_CFFIPointer* window) {

		Window* targetWindow = (Window*)window->ptr;
		int width = 0;
		int height = 0;
		targetWindow->GetVulkanDrawableSize (&width, &height);

		const int id_width = hl_hash_utf8 ("width");
		const int id_height = hl_hash_utf8 ("height");
		vdynamic* result = (vdynamic*)hl_alloc_dynobj();
		hl_dyn_seti (result, id_width, &hlt_i32, width);
		hl_dyn_seti (result, id_height, &hlt_i32, height);
		return result;

	}
#endif


#ifndef OPENFL_HASHLINK
	value lime_window_get_vulkan_instance_proc_addr (value window) {

		Window* targetWindow = (Window*)val_data (window);
		return CreateVulkanHandleValue ((uint64_t)(uintptr_t)targetWindow->GetVulkanInstanceProcAddr ());

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM vdynamic* HL_NAME(hl_window_get_vulkan_instance_proc_addr) (HL_CFFIPointer* window) {

		Window* targetWindow = (Window*)window->ptr;
		return HLCreateVulkanHandleValue ((uint64_t)(uintptr_t)targetWindow->GetVulkanInstanceProcAddr ());

	}
#endif


#ifndef OPENFL_HASHLINK
	value lime_window_create_vulkan_surface (value window, int instanceHigh, int instanceLow) {

		Window* targetWindow = (Window*)val_data (window);
		uint64_t surface = targetWindow->CreateVulkanSurface ((uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow));

		if (!surface) {

			return alloc_null ();

		}

		return CreateVulkanHandleValue (surface);

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM vdynamic* HL_NAME(hl_window_create_vulkan_surface) (HL_CFFIPointer* window, int instanceHigh, int instanceLow) {

		Window* targetWindow = (Window*)window->ptr;
		uint64_t surface = targetWindow->CreateVulkanSurface ((uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow));

		if (!surface) {

			return 0;

		}

		return HLCreateVulkanHandleValue (surface);

	}
#endif


#ifndef OPENFL_HASHLINK
	value lime_vk_create_instance (value window, HxString applicationName) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = VK_NULL_HANDLE;

		if (!CreateManagedVulkanInstance (targetWindow, applicationName.c_str () ? hxs_utf8 (applicationName, nullptr) : 0, &instance)) {

			return alloc_null ();

		}

		return CreateVulkanHandleValue ((uint64_t)(uintptr_t)instance);
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return alloc_null ();
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM vdynamic* HL_NAME(hl_vk_create_instance) (HL_CFFIPointer* window, hl_vstring* applicationName) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = VK_NULL_HANDLE;
		const char* applicationNameUTF8 = applicationName ? (const char*)hl_to_utf8 ((const uchar*)applicationName->bytes) : 0;

		if (!CreateManagedVulkanInstance (targetWindow, applicationNameUTF8, &instance)) {

			return 0;

		}

		return HLCreateVulkanHandleValue ((uint64_t)(uintptr_t)instance);
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return 0;
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	void lime_vk_destroy_instance (value window, int instanceHigh, int instanceLow) {

#ifdef LIME_VULKAN
		if (instanceHigh == 0 && instanceLow == 0) return;
		Window* targetWindow = (Window*)val_data (window);
		PFN_vkGetInstanceProcAddr vkGetInstanceProcAddr = targetWindow ? (PFN_vkGetInstanceProcAddr)targetWindow->GetVulkanInstanceProcAddr () : 0;
		if (!vkGetInstanceProcAddr) return;

		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		PFN_vkDestroyInstance vkDestroyInstance = (PFN_vkDestroyInstance)vkGetInstanceProcAddr (instance, "vkDestroyInstance");
		if (vkDestroyInstance) {

			vkDestroyInstance (instance, 0);

		}
#else
		lastVKError = "Lime was built without lime-vulkan support";
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM void HL_NAME(hl_vk_destroy_instance) (HL_CFFIPointer* window, int instanceHigh, int instanceLow) {

#ifdef LIME_VULKAN
		if (instanceHigh == 0 && instanceLow == 0) return;
		Window* targetWindow = (Window*)window->ptr;
		PFN_vkGetInstanceProcAddr vkGetInstanceProcAddr = targetWindow ? (PFN_vkGetInstanceProcAddr)targetWindow->GetVulkanInstanceProcAddr () : 0;
		if (!vkGetInstanceProcAddr) return;

		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		PFN_vkDestroyInstance vkDestroyInstance = (PFN_vkDestroyInstance)vkGetInstanceProcAddr (instance, "vkDestroyInstance");
		if (vkDestroyInstance) {

			vkDestroyInstance (instance, 0);

		}
#else
		lastVKError = "Lime was built without lime-vulkan support";
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	void lime_vk_destroy_surface (value window, int instanceHigh, int instanceLow, int surfaceHigh, int surfaceLow) {

#ifdef LIME_VULKAN
		if (instanceHigh == 0 && instanceLow == 0) return;
		Window* targetWindow = (Window*)val_data (window);
		PFN_vkGetInstanceProcAddr vkGetInstanceProcAddr = targetWindow ? (PFN_vkGetInstanceProcAddr)targetWindow->GetVulkanInstanceProcAddr () : 0;
		if (!vkGetInstanceProcAddr) return;

		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkSurfaceKHR surface = UInt64ToVulkanSurface (CombineVulkanHandle (surfaceHigh, surfaceLow));
		if (!surface) return;

		PFN_vkDestroySurfaceKHR vkDestroySurfaceKHR = (PFN_vkDestroySurfaceKHR)vkGetInstanceProcAddr (instance, "vkDestroySurfaceKHR");
		if (vkDestroySurfaceKHR) {

			vkDestroySurfaceKHR (instance, surface, 0);

		}
#else
		lastVKError = "Lime was built without lime-vulkan support";
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM void HL_NAME(hl_vk_destroy_surface) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int surfaceHigh, int surfaceLow) {

#ifdef LIME_VULKAN
		if (instanceHigh == 0 && instanceLow == 0) return;
		Window* targetWindow = (Window*)window->ptr;
		PFN_vkGetInstanceProcAddr vkGetInstanceProcAddr = targetWindow ? (PFN_vkGetInstanceProcAddr)targetWindow->GetVulkanInstanceProcAddr () : 0;
		if (!vkGetInstanceProcAddr) return;

		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkSurfaceKHR surface = UInt64ToVulkanSurface (CombineVulkanHandle (surfaceHigh, surfaceLow));
		if (!surface) return;

		PFN_vkDestroySurfaceKHR vkDestroySurfaceKHR = (PFN_vkDestroySurfaceKHR)vkGetInstanceProcAddr (instance, "vkDestroySurfaceKHR");
		if (vkDestroySurfaceKHR) {

			vkDestroySurfaceKHR (instance, surface, 0);

		}
#else
		lastVKError = "Lime was built without lime-vulkan support";
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	value lime_vk_get_physical_devices (value window, int instanceHigh, int instanceLow, int surfaceHigh, int surfaceLow) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);

		if (!targetWindow || !instance) {

			lastVKError = "Missing Vulkan window or instance";
			return alloc_null ();

		}

		PFN_vkGetInstanceProcAddr vkGetInstanceProcAddr = (PFN_vkGetInstanceProcAddr)targetWindow->GetVulkanInstanceProcAddr ();
		if (!vkGetInstanceProcAddr) {

			lastVKError = "SDL did not expose vkGetInstanceProcAddr";
			return alloc_null ();

		}

		PFN_vkEnumeratePhysicalDevices vkEnumeratePhysicalDevices = (PFN_vkEnumeratePhysicalDevices)vkGetInstanceProcAddr (instance,
			"vkEnumeratePhysicalDevices");
		PFN_vkGetPhysicalDeviceProperties vkGetPhysicalDeviceProperties = (PFN_vkGetPhysicalDeviceProperties)vkGetInstanceProcAddr (instance,
			"vkGetPhysicalDeviceProperties");
		PFN_vkGetPhysicalDeviceQueueFamilyProperties vkGetPhysicalDeviceQueueFamilyProperties =
			(PFN_vkGetPhysicalDeviceQueueFamilyProperties)vkGetInstanceProcAddr (instance, "vkGetPhysicalDeviceQueueFamilyProperties");
		PFN_vkGetPhysicalDeviceSurfaceSupportKHR vkGetPhysicalDeviceSurfaceSupportKHR =
			(PFN_vkGetPhysicalDeviceSurfaceSupportKHR)vkGetInstanceProcAddr (instance, "vkGetPhysicalDeviceSurfaceSupportKHR");

		if (!vkEnumeratePhysicalDevices || !vkGetPhysicalDeviceProperties || !vkGetPhysicalDeviceQueueFamilyProperties) {

			lastVKError = "Missing required Vulkan instance functions";
			return alloc_null ();

		}

		VkSurfaceKHR surface = UInt64ToVulkanSurface (CombineVulkanHandle (surfaceHigh, surfaceLow));
		uint32_t deviceCount = 0;
		VkResult result = vkEnumeratePhysicalDevices (instance, &deviceCount, 0);

		if (result != VK_SUCCESS) {

			lastVKError = "vkEnumeratePhysicalDevices failed";
			return alloc_null ();

		}

		value devices = alloc_array (deviceCount);
		if (deviceCount == 0) {

			lastVKError.clear ();
			return devices;

		}

		std::vector<VkPhysicalDevice> physicalDevices (deviceCount);
		result = vkEnumeratePhysicalDevices (instance, &deviceCount, physicalDevices.data ());

		if (result != VK_SUCCESS) {

			lastVKError = "vkEnumeratePhysicalDevices returned incomplete data";
			return alloc_null ();

		}

		const int id_handle = val_id ("handle");
		const int id_name = val_id ("name");
		const int id_apiVersion = val_id ("apiVersion");
		const int id_driverVersion = val_id ("driverVersion");
		const int id_vendorID = val_id ("vendorID");
		const int id_deviceID = val_id ("deviceID");
		const int id_deviceType = val_id ("deviceType");
		const int id_framebufferColorSampleCounts = val_id ("framebufferColorSampleCounts");
		const int id_framebufferDepthSampleCounts = val_id ("framebufferDepthSampleCounts");
		const int id_framebufferNoAttachmentsSampleCounts = val_id ("framebufferNoAttachmentsSampleCounts");
		const int id_framebufferStencilSampleCounts = val_id ("framebufferStencilSampleCounts");
		const int id_maxPushConstantsSize = val_id ("maxPushConstantsSize");
		const int id_minStorageBufferOffsetAlignment = val_id ("minStorageBufferOffsetAlignment");
		const int id_minUniformBufferOffsetAlignment = val_id ("minUniformBufferOffsetAlignment");
		const int id_nonCoherentAtomSize = val_id ("nonCoherentAtomSize");
		const int id_queueFamilies = val_id ("queueFamilies");

		const int id_index = val_id ("index");
		const int id_flags = val_id ("flags");
		const int id_queueCount = val_id ("queueCount");
		const int id_timestampValidBits = val_id ("timestampValidBits");
		const int id_supportsGraphics = val_id ("supportsGraphics");
		const int id_supportsCompute = val_id ("supportsCompute");
		const int id_supportsTransfer = val_id ("supportsTransfer");
		const int id_supportsPresent = val_id ("supportsPresent");

		for (uint32_t i = 0; i < deviceCount; ++i) {

			VkPhysicalDeviceProperties properties;
			memset (&properties, 0, sizeof (properties));
			vkGetPhysicalDeviceProperties (physicalDevices[i], &properties);

			VkPhysicalDeviceFeatures supportedFeatures;
			memset (&supportedFeatures, 0, sizeof (supportedFeatures));
			PFN_vkGetPhysicalDeviceFeatures vkGetPhysicalDeviceFeatures = (PFN_vkGetPhysicalDeviceFeatures)vkGetInstanceProcAddr (instance, "vkGetPhysicalDeviceFeatures");
			if (vkGetPhysicalDeviceFeatures) vkGetPhysicalDeviceFeatures (physicalDevices[i], &supportedFeatures);

			uint32_t queueFamilyCount = 0;
			vkGetPhysicalDeviceQueueFamilyProperties (physicalDevices[i], &queueFamilyCount, 0);
			std::vector<VkQueueFamilyProperties> queueFamilies (queueFamilyCount);
			if (queueFamilyCount > 0) {

				vkGetPhysicalDeviceQueueFamilyProperties (physicalDevices[i], &queueFamilyCount, queueFamilies.data ());

			}

			value queueFamilyArray = alloc_array (queueFamilyCount);

			for (uint32_t q = 0; q < queueFamilyCount; ++q) {

				VkBool32 supportsPresent = VK_FALSE;
				if (surface && vkGetPhysicalDeviceSurfaceSupportKHR) {

					vkGetPhysicalDeviceSurfaceSupportKHR (physicalDevices[i], q, surface, &supportsPresent);

				}

				value queueFamilyObject = alloc_empty_object ();
				alloc_field (queueFamilyObject, id_index, alloc_int (q));
				alloc_field (queueFamilyObject, id_flags, alloc_int (queueFamilies[q].queueFlags));
				alloc_field (queueFamilyObject, id_queueCount, alloc_int (queueFamilies[q].queueCount));
				alloc_field (queueFamilyObject, id_timestampValidBits, alloc_int (queueFamilies[q].timestampValidBits));
				alloc_field (queueFamilyObject, id_supportsGraphics, alloc_bool ((queueFamilies[q].queueFlags & VK_QUEUE_GRAPHICS_BIT) != 0));
				alloc_field (queueFamilyObject, id_supportsCompute, alloc_bool ((queueFamilies[q].queueFlags & VK_QUEUE_COMPUTE_BIT) != 0));
				alloc_field (queueFamilyObject, id_supportsTransfer, alloc_bool ((queueFamilies[q].queueFlags & VK_QUEUE_TRANSFER_BIT) != 0));
				alloc_field (queueFamilyObject, id_supportsPresent, alloc_bool (supportsPresent != VK_FALSE));
				val_array_set_i (queueFamilyArray, q, queueFamilyObject);

			}

			value deviceObject = alloc_empty_object ();
			alloc_field (deviceObject, id_handle, CreateVulkanHandleValue ((uint64_t)(uintptr_t)physicalDevices[i]));
			alloc_field (deviceObject, id_name, alloc_string (properties.deviceName));
			alloc_field (deviceObject, id_apiVersion, alloc_int (properties.apiVersion));
			alloc_field (deviceObject, id_driverVersion, alloc_int (properties.driverVersion));
			alloc_field (deviceObject, id_vendorID, alloc_int (properties.vendorID));
			alloc_field (deviceObject, id_deviceID, alloc_int (properties.deviceID));
			alloc_field (deviceObject, id_deviceType, alloc_int (properties.deviceType));
			alloc_field (deviceObject, id_framebufferColorSampleCounts, alloc_int ((int)properties.limits.framebufferColorSampleCounts));
			alloc_field (deviceObject, id_framebufferDepthSampleCounts, alloc_int ((int)properties.limits.framebufferDepthSampleCounts));
			alloc_field (deviceObject, id_framebufferNoAttachmentsSampleCounts, alloc_int ((int)properties.limits.framebufferNoAttachmentsSampleCounts));
			alloc_field (deviceObject, id_framebufferStencilSampleCounts, alloc_int ((int)properties.limits.framebufferStencilSampleCounts));
			alloc_field (deviceObject, id_maxPushConstantsSize, alloc_int ((int)properties.limits.maxPushConstantsSize));
			alloc_field (deviceObject, id_minStorageBufferOffsetAlignment,
				CreateVulkanHandleValue ((uint64_t)properties.limits.minStorageBufferOffsetAlignment));
			alloc_field (deviceObject, id_minUniformBufferOffsetAlignment,
				CreateVulkanHandleValue ((uint64_t)properties.limits.minUniformBufferOffsetAlignment));
			alloc_field (deviceObject, id_nonCoherentAtomSize, CreateVulkanHandleValue ((uint64_t)properties.limits.nonCoherentAtomSize));
			alloc_field (deviceObject, id_queueFamilies, queueFamilyArray);
			alloc_field (deviceObject, val_id ("features"), alloc_int (GetManagedVulkanFeatureBits (supportedFeatures)));
			val_array_set_i (devices, i, deviceObject);

		}

		lastVKError.clear ();
		return devices;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return alloc_array (0);
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM hl_varray* HL_NAME(hl_vk_get_physical_devices) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int surfaceHigh, int surfaceLow) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);

		if (!targetWindow || !instance) {

			lastVKError = "Missing Vulkan window or instance";
			return 0;

		}

		PFN_vkGetInstanceProcAddr vkGetInstanceProcAddr = (PFN_vkGetInstanceProcAddr)targetWindow->GetVulkanInstanceProcAddr ();
		if (!vkGetInstanceProcAddr) {

			lastVKError = "SDL did not expose vkGetInstanceProcAddr";
			return 0;

		}

		PFN_vkEnumeratePhysicalDevices vkEnumeratePhysicalDevices = (PFN_vkEnumeratePhysicalDevices)vkGetInstanceProcAddr (instance,
			"vkEnumeratePhysicalDevices");
		PFN_vkGetPhysicalDeviceProperties vkGetPhysicalDeviceProperties = (PFN_vkGetPhysicalDeviceProperties)vkGetInstanceProcAddr (instance,
			"vkGetPhysicalDeviceProperties");
		PFN_vkGetPhysicalDeviceQueueFamilyProperties vkGetPhysicalDeviceQueueFamilyProperties =
			(PFN_vkGetPhysicalDeviceQueueFamilyProperties)vkGetInstanceProcAddr (instance, "vkGetPhysicalDeviceQueueFamilyProperties");
		PFN_vkGetPhysicalDeviceSurfaceSupportKHR vkGetPhysicalDeviceSurfaceSupportKHR =
			(PFN_vkGetPhysicalDeviceSurfaceSupportKHR)vkGetInstanceProcAddr (instance, "vkGetPhysicalDeviceSurfaceSupportKHR");

		if (!vkEnumeratePhysicalDevices || !vkGetPhysicalDeviceProperties || !vkGetPhysicalDeviceQueueFamilyProperties) {

			lastVKError = "Missing required Vulkan instance functions";
			return 0;

		}

		VkSurfaceKHR surface = UInt64ToVulkanSurface (CombineVulkanHandle (surfaceHigh, surfaceLow));
		uint32_t deviceCount = 0;
		VkResult result = vkEnumeratePhysicalDevices (instance, &deviceCount, 0);

		if (result != VK_SUCCESS) {

			lastVKError = "vkEnumeratePhysicalDevices failed";
			return 0;

		}

		hl_varray* devices = (hl_varray*)hl_alloc_array (&hlt_dynobj, deviceCount);
		if (deviceCount == 0) {

			lastVKError.clear ();
			return devices;

		}

		std::vector<VkPhysicalDevice> physicalDevices (deviceCount);
		result = vkEnumeratePhysicalDevices (instance, &deviceCount, physicalDevices.data ());

		if (result != VK_SUCCESS) {

			lastVKError = "vkEnumeratePhysicalDevices returned incomplete data";
			return 0;

		}

		vdynamic** deviceData = hl_aptr (devices, vdynamic*);

		const int id_handle = hl_hash_utf8 ("handle");
		const int id_name = hl_hash_utf8 ("name");
		const int id_apiVersion = hl_hash_utf8 ("apiVersion");
		const int id_driverVersion = hl_hash_utf8 ("driverVersion");
		const int id_vendorID = hl_hash_utf8 ("vendorID");
		const int id_deviceID = hl_hash_utf8 ("deviceID");
		const int id_deviceType = hl_hash_utf8 ("deviceType");
		const int id_framebufferColorSampleCounts = hl_hash_utf8 ("framebufferColorSampleCounts");
		const int id_framebufferDepthSampleCounts = hl_hash_utf8 ("framebufferDepthSampleCounts");
		const int id_framebufferNoAttachmentsSampleCounts = hl_hash_utf8 ("framebufferNoAttachmentsSampleCounts");
		const int id_framebufferStencilSampleCounts = hl_hash_utf8 ("framebufferStencilSampleCounts");
		const int id_maxPushConstantsSize = hl_hash_utf8 ("maxPushConstantsSize");
		const int id_minStorageBufferOffsetAlignment = hl_hash_utf8 ("minStorageBufferOffsetAlignment");
		const int id_minUniformBufferOffsetAlignment = hl_hash_utf8 ("minUniformBufferOffsetAlignment");
		const int id_nonCoherentAtomSize = hl_hash_utf8 ("nonCoherentAtomSize");
		const int id_queueFamilies = hl_hash_utf8 ("queueFamilies");

		const int id_index = hl_hash_utf8 ("index");
		const int id_flags = hl_hash_utf8 ("flags");
		const int id_queueCount = hl_hash_utf8 ("queueCount");
		const int id_timestampValidBits = hl_hash_utf8 ("timestampValidBits");
		const int id_supportsGraphics = hl_hash_utf8 ("supportsGraphics");
		const int id_supportsCompute = hl_hash_utf8 ("supportsCompute");
		const int id_supportsTransfer = hl_hash_utf8 ("supportsTransfer");
		const int id_supportsPresent = hl_hash_utf8 ("supportsPresent");

		for (uint32_t i = 0; i < deviceCount; ++i) {

			VkPhysicalDeviceProperties properties;
			memset (&properties, 0, sizeof (properties));
			vkGetPhysicalDeviceProperties (physicalDevices[i], &properties);

			VkPhysicalDeviceFeatures supportedFeatures;
			memset (&supportedFeatures, 0, sizeof (supportedFeatures));
			PFN_vkGetPhysicalDeviceFeatures vkGetPhysicalDeviceFeatures = (PFN_vkGetPhysicalDeviceFeatures)vkGetInstanceProcAddr (instance, "vkGetPhysicalDeviceFeatures");
			if (vkGetPhysicalDeviceFeatures) vkGetPhysicalDeviceFeatures (physicalDevices[i], &supportedFeatures);

			uint32_t queueFamilyCount = 0;
			vkGetPhysicalDeviceQueueFamilyProperties (physicalDevices[i], &queueFamilyCount, 0);
			std::vector<VkQueueFamilyProperties> queueFamilies (queueFamilyCount);
			if (queueFamilyCount > 0) {

				vkGetPhysicalDeviceQueueFamilyProperties (physicalDevices[i], &queueFamilyCount, queueFamilies.data ());

			}

			hl_varray* queueFamilyArray = (hl_varray*)hl_alloc_array (&hlt_dynobj, queueFamilyCount);
			vdynamic** queueFamilyData = hl_aptr (queueFamilyArray, vdynamic*);

			for (uint32_t q = 0; q < queueFamilyCount; ++q) {

				VkBool32 supportsPresent = VK_FALSE;
				if (surface && vkGetPhysicalDeviceSurfaceSupportKHR) {

					vkGetPhysicalDeviceSurfaceSupportKHR (physicalDevices[i], q, surface, &supportsPresent);

				}

				vdynamic* queueFamilyObject = (vdynamic*)hl_alloc_dynobj ();
				*queueFamilyData++ = queueFamilyObject;
				hl_dyn_seti (queueFamilyObject, id_index, &hlt_i32, q);
				hl_dyn_seti (queueFamilyObject, id_flags, &hlt_i32, queueFamilies[q].queueFlags);
				hl_dyn_seti (queueFamilyObject, id_queueCount, &hlt_i32, queueFamilies[q].queueCount);
				hl_dyn_seti (queueFamilyObject, id_timestampValidBits, &hlt_i32, queueFamilies[q].timestampValidBits);
				hl_dyn_seti (queueFamilyObject, id_supportsGraphics, &hlt_bool, (queueFamilies[q].queueFlags & VK_QUEUE_GRAPHICS_BIT) != 0);
				hl_dyn_seti (queueFamilyObject, id_supportsCompute, &hlt_bool, (queueFamilies[q].queueFlags & VK_QUEUE_COMPUTE_BIT) != 0);
				hl_dyn_seti (queueFamilyObject, id_supportsTransfer, &hlt_bool, (queueFamilies[q].queueFlags & VK_QUEUE_TRANSFER_BIT) != 0);
				hl_dyn_seti (queueFamilyObject, id_supportsPresent, &hlt_bool, supportsPresent != VK_FALSE);

			}

			vdynamic* deviceObject = (vdynamic*)hl_alloc_dynobj ();
			*deviceData++ = deviceObject;
			hl_dyn_setp (deviceObject, id_handle, &hlt_dynobj, HLCreateVulkanHandleValue ((uint64_t)(uintptr_t)physicalDevices[i]));
			hl_dyn_setp (deviceObject, id_name, &hlt_bytes, hl_copy_bytes ((const vbyte*)properties.deviceName, (int)std::strlen (properties.deviceName) + 1));
			hl_dyn_seti (deviceObject, id_apiVersion, &hlt_i32, properties.apiVersion);
			hl_dyn_seti (deviceObject, id_driverVersion, &hlt_i32, properties.driverVersion);
			hl_dyn_seti (deviceObject, id_vendorID, &hlt_i32, properties.vendorID);
			hl_dyn_seti (deviceObject, hl_hash_utf8 ("features"), &hlt_i32, GetManagedVulkanFeatureBits (supportedFeatures));
			hl_dyn_seti (deviceObject, id_deviceID, &hlt_i32, properties.deviceID);
			hl_dyn_seti (deviceObject, id_deviceType, &hlt_i32, properties.deviceType);
			hl_dyn_seti (deviceObject, id_framebufferColorSampleCounts, &hlt_i32, properties.limits.framebufferColorSampleCounts);
			hl_dyn_seti (deviceObject, id_framebufferDepthSampleCounts, &hlt_i32, properties.limits.framebufferDepthSampleCounts);
			hl_dyn_seti (deviceObject, id_framebufferNoAttachmentsSampleCounts, &hlt_i32, properties.limits.framebufferNoAttachmentsSampleCounts);
			hl_dyn_seti (deviceObject, id_framebufferStencilSampleCounts, &hlt_i32, properties.limits.framebufferStencilSampleCounts);
			hl_dyn_seti (deviceObject, id_maxPushConstantsSize, &hlt_i32, properties.limits.maxPushConstantsSize);
			hl_dyn_setp (deviceObject, id_minStorageBufferOffsetAlignment, &hlt_dynobj,
				HLCreateVulkanHandleValue ((uint64_t)properties.limits.minStorageBufferOffsetAlignment));
			hl_dyn_setp (deviceObject, id_minUniformBufferOffsetAlignment, &hlt_dynobj,
				HLCreateVulkanHandleValue ((uint64_t)properties.limits.minUniformBufferOffsetAlignment));
			hl_dyn_setp (deviceObject, id_nonCoherentAtomSize, &hlt_dynobj,
				HLCreateVulkanHandleValue ((uint64_t)properties.limits.nonCoherentAtomSize));
			hl_dyn_setp (deviceObject, id_queueFamilies, &hlt_array, queueFamilyArray);

		}

		lastVKError.clear ();
		return devices;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return (hl_varray*)hl_alloc_array (&hlt_dynobj, 0);
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	value lime_vk_create_device (value window, int instanceHigh, int instanceLow, int physicalDeviceHigh, int physicalDeviceLow, int queueFamilyIndex,
		value extensions, int features) {

#ifdef LIME_VULKAN
		LogVulkanNativeBootstrap ("lime_vk_create_device: begin");
		if (val_is_null (window)) {

			lastVKError = "Missing Lime window for Vulkan device creation";
			LogVulkanNativeBootstrap ("lime_vk_create_device: null window");
			return alloc_null ();

		}
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkPhysicalDevice physicalDevice = (VkPhysicalDevice)(uintptr_t)CombineVulkanHandle (physicalDeviceHigh, physicalDeviceLow);
		LogVulkanNativeBootstrap ("lime_vk_create_device: decoded handles");
		std::vector<std::string> deviceExtensions = GetVulkanDeviceExtensions (extensions);
		LogVulkanNativeBootstrap ("lime_vk_create_device: decoded extensions");
		VkDevice device = VK_NULL_HANDLE;
		VkQueue queue = VK_NULL_HANDLE;

		if (!CreateManagedVulkanDevice (targetWindow, instance, physicalDevice, queueFamilyIndex, deviceExtensions, features, &device, &queue)) {

			LogVulkanNativeBootstrap ("lime_vk_create_device: CreateManagedVulkanDevice failed");
			return alloc_null ();

		}

		LogVulkanNativeBootstrap ("lime_vk_create_device: create result object");
		value result = alloc_empty_object ();
		alloc_field (result, val_id ("handle"), CreateVulkanHandleValue ((uint64_t)(uintptr_t)device));
		alloc_field (result, val_id ("queue"), CreateVulkanHandleValue ((uint64_t)(uintptr_t)queue));
		alloc_field (result, val_id ("queueFamilyIndex"), alloc_int (queueFamilyIndex));
		LogVulkanNativeBootstrap ("lime_vk_create_device: success");
		return result;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return alloc_null ();
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM vdynamic* HL_NAME(hl_vk_create_device) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int physicalDeviceHigh,
		int physicalDeviceLow, int queueFamilyIndex, hl_varray* extensions, int features) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkPhysicalDevice physicalDevice = (VkPhysicalDevice)(uintptr_t)CombineVulkanHandle (physicalDeviceHigh, physicalDeviceLow);
		std::vector<std::string> deviceExtensions = GetHLVulkanDeviceExtensions (extensions);
		VkDevice device = VK_NULL_HANDLE;
		VkQueue queue = VK_NULL_HANDLE;

		if (!CreateManagedVulkanDevice (targetWindow, instance, physicalDevice, queueFamilyIndex, deviceExtensions, features, &device, &queue)) {

			return 0;

		}

		const int id_handle = hl_hash_utf8 ("handle");
		const int id_queue = hl_hash_utf8 ("queue");
		const int id_queueFamilyIndex = hl_hash_utf8 ("queueFamilyIndex");
		vdynamic* result = (vdynamic*)hl_alloc_dynobj ();
		hl_dyn_setp (result, id_handle, &hlt_dynobj, HLCreateVulkanHandleValue ((uint64_t)(uintptr_t)device));
		hl_dyn_setp (result, id_queue, &hlt_dynobj, HLCreateVulkanHandleValue ((uint64_t)(uintptr_t)queue));
		hl_dyn_seti (result, id_queueFamilyIndex, &hlt_i32, queueFamilyIndex);
		return result;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return 0;
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	void lime_vk_destroy_device (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow) {

#ifdef LIME_VULKAN
		if (deviceHigh == 0 && deviceLow == 0) return;
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		PFN_vkGetInstanceProcAddr vkGetInstanceProcAddr = targetWindow ? (PFN_vkGetInstanceProcAddr)targetWindow->GetVulkanInstanceProcAddr () : 0;
		if (!vkGetInstanceProcAddr) return;

		PFN_vkGetDeviceProcAddr vkGetDeviceProcAddr = (PFN_vkGetDeviceProcAddr)vkGetInstanceProcAddr (instance, "vkGetDeviceProcAddr");
		if (!vkGetDeviceProcAddr) return;

		PFN_vkDestroyDevice vkDestroyDevice = (PFN_vkDestroyDevice)vkGetDeviceProcAddr (device, "vkDestroyDevice");
		if (vkDestroyDevice) {

			ClearManagedVulkanDeviceProcCache (device);
			ForgetManagedVulkanDeviceMemory (device);
			vkDestroyDevice (device, 0);

		}
#else
		lastVKError = "Lime was built without lime-vulkan support";
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM void HL_NAME(hl_vk_destroy_device) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow) {

#ifdef LIME_VULKAN
		if (deviceHigh == 0 && deviceLow == 0) return;
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		PFN_vkGetInstanceProcAddr vkGetInstanceProcAddr = targetWindow ? (PFN_vkGetInstanceProcAddr)targetWindow->GetVulkanInstanceProcAddr () : 0;
		if (!vkGetInstanceProcAddr) return;

		PFN_vkGetDeviceProcAddr vkGetDeviceProcAddr = (PFN_vkGetDeviceProcAddr)vkGetInstanceProcAddr (instance, "vkGetDeviceProcAddr");
		if (!vkGetDeviceProcAddr) return;

		PFN_vkDestroyDevice vkDestroyDevice = (PFN_vkDestroyDevice)vkGetDeviceProcAddr (device, "vkDestroyDevice");
		if (vkDestroyDevice) {

			ClearManagedVulkanDeviceProcCache (device);
			ForgetManagedVulkanDeviceMemory (device);
			vkDestroyDevice (device, 0);

		}
#else
		lastVKError = "Lime was built without lime-vulkan support";
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	bool lime_vk_device_wait_idle (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		PFN_vkGetInstanceProcAddr vkGetInstanceProcAddr = targetWindow ? (PFN_vkGetInstanceProcAddr)targetWindow->GetVulkanInstanceProcAddr () : 0;
		if (!vkGetInstanceProcAddr || !instance || !device) {

			lastVKError = "Missing Vulkan window, instance, or device";
			return false;

		}

		PFN_vkGetDeviceProcAddr vkGetDeviceProcAddr = (PFN_vkGetDeviceProcAddr)vkGetInstanceProcAddr (instance, "vkGetDeviceProcAddr");
		if (!vkGetDeviceProcAddr) {

			lastVKError = "Missing Vulkan device proc address function";
			return false;

		}

		PFN_vkDeviceWaitIdle vkDeviceWaitIdle = (PFN_vkDeviceWaitIdle)vkGetDeviceProcAddr (device, "vkDeviceWaitIdle");
		if (!vkDeviceWaitIdle) {

			lastVKError = "Missing Vulkan device wait idle function";
			return false;

		}

		VkResult result = vkDeviceWaitIdle (device);
		if (result != VK_SUCCESS) {

			lastVKError = "vkDeviceWaitIdle failed";
			return false;

		}

		lastVKError.clear ();
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM bool HL_NAME(hl_vk_device_wait_idle) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		PFN_vkGetInstanceProcAddr vkGetInstanceProcAddr = targetWindow ? (PFN_vkGetInstanceProcAddr)targetWindow->GetVulkanInstanceProcAddr () : 0;
		if (!vkGetInstanceProcAddr || !instance || !device) {

			lastVKError = "Missing Vulkan window, instance, or device";
			return false;

		}

		PFN_vkGetDeviceProcAddr vkGetDeviceProcAddr = (PFN_vkGetDeviceProcAddr)vkGetInstanceProcAddr (instance, "vkGetDeviceProcAddr");
		if (!vkGetDeviceProcAddr) {

			lastVKError = "Missing Vulkan device proc address function";
			return false;

		}

		PFN_vkDeviceWaitIdle vkDeviceWaitIdle = (PFN_vkDeviceWaitIdle)vkGetDeviceProcAddr (device, "vkDeviceWaitIdle");
		if (!vkDeviceWaitIdle) {

			lastVKError = "Missing Vulkan device wait idle function";
			return false;

		}

		VkResult result = vkDeviceWaitIdle (device);
		if (result != VK_SUCCESS) {

			lastVKError = "vkDeviceWaitIdle failed";
			return false;

		}

		lastVKError.clear ();
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	bool lime_vk_queue_wait_idle (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int queueHigh, int queueLow) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkQueue queue = (VkQueue)(uintptr_t)CombineVulkanHandle (queueHigh, queueLow);
		PFN_vkGetInstanceProcAddr vkGetInstanceProcAddr = targetWindow ? (PFN_vkGetInstanceProcAddr)targetWindow->GetVulkanInstanceProcAddr () : 0;
		if (!vkGetInstanceProcAddr || !instance || !device || !queue) {

			lastVKError = "Missing Vulkan window, instance, device, or queue";
			return false;

		}

		PFN_vkGetDeviceProcAddr vkGetDeviceProcAddr = (PFN_vkGetDeviceProcAddr)vkGetInstanceProcAddr (instance, "vkGetDeviceProcAddr");
		if (!vkGetDeviceProcAddr) {

			lastVKError = "Missing Vulkan device proc address function";
			return false;

		}

		PFN_vkQueueWaitIdle vkQueueWaitIdle = (PFN_vkQueueWaitIdle)vkGetDeviceProcAddr (device, "vkQueueWaitIdle");
		if (!vkQueueWaitIdle) {

			lastVKError = "Missing Vulkan queue wait idle function";
			return false;

		}

		VkResult result = vkQueueWaitIdle (queue);
		if (result != VK_SUCCESS) {

			lastVKError = "vkQueueWaitIdle failed";
			return false;

		}

		lastVKError.clear ();
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM bool HL_NAME(hl_vk_queue_wait_idle) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int queueHigh,
		int queueLow) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkQueue queue = (VkQueue)(uintptr_t)CombineVulkanHandle (queueHigh, queueLow);
		PFN_vkGetInstanceProcAddr vkGetInstanceProcAddr = targetWindow ? (PFN_vkGetInstanceProcAddr)targetWindow->GetVulkanInstanceProcAddr () : 0;
		if (!vkGetInstanceProcAddr || !instance || !device || !queue) {

			lastVKError = "Missing Vulkan window, instance, device, or queue";
			return false;

		}

		PFN_vkGetDeviceProcAddr vkGetDeviceProcAddr = (PFN_vkGetDeviceProcAddr)vkGetInstanceProcAddr (instance, "vkGetDeviceProcAddr");
		if (!vkGetDeviceProcAddr) {

			lastVKError = "Missing Vulkan device proc address function";
			return false;

		}

		PFN_vkQueueWaitIdle vkQueueWaitIdle = (PFN_vkQueueWaitIdle)vkGetDeviceProcAddr (device, "vkQueueWaitIdle");
		if (!vkQueueWaitIdle) {

			lastVKError = "Missing Vulkan queue wait idle function";
			return false;

		}

		VkResult result = vkQueueWaitIdle (queue);
		if (result != VK_SUCCESS) {

			lastVKError = "vkQueueWaitIdle failed";
			return false;

		}

		lastVKError.clear ();
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	value lime_vk_create_command_pool (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int queueFamilyIndex, int flags) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		PFN_vkCreateCommandPool vkCreateCommandPool = LIME_VK_DEVICE_PROC (vkCreateCommandPool);
		if (!vkCreateCommandPool) return alloc_null ();

		VkCommandPoolCreateInfo createInfo;
		memset (&createInfo, 0, sizeof (createInfo));
		createInfo.sType = VK_STRUCTURE_TYPE_COMMAND_POOL_CREATE_INFO;
		createInfo.flags = flags;
		createInfo.queueFamilyIndex = queueFamilyIndex;

		VkCommandPool commandPool = VK_NULL_HANDLE;
		VkResult result = vkCreateCommandPool (device, &createInfo, 0, &commandPool);
		if (result != VK_SUCCESS) {

			lastVKError = "vkCreateCommandPool failed";
			return alloc_null ();

		}

		lastVKError.clear ();
		return CreateVulkanHandleValue ((uint64_t)commandPool);
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return alloc_null ();
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM vdynamic* HL_NAME(hl_vk_create_command_pool) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow,
		int queueFamilyIndex, int flags) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		PFN_vkCreateCommandPool vkCreateCommandPool = LIME_VK_DEVICE_PROC (vkCreateCommandPool);
		if (!vkCreateCommandPool) return 0;

		VkCommandPoolCreateInfo createInfo;
		memset (&createInfo, 0, sizeof (createInfo));
		createInfo.sType = VK_STRUCTURE_TYPE_COMMAND_POOL_CREATE_INFO;
		createInfo.flags = flags;
		createInfo.queueFamilyIndex = queueFamilyIndex;

		VkCommandPool commandPool = VK_NULL_HANDLE;
		VkResult result = vkCreateCommandPool (device, &createInfo, 0, &commandPool);
		if (result != VK_SUCCESS) {

			lastVKError = "vkCreateCommandPool failed";
			return 0;

		}

		lastVKError.clear ();
		return HLCreateVulkanHandleValue ((uint64_t)commandPool);
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return 0;
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	void lime_vk_destroy_command_pool (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int commandPoolHigh,
		int commandPoolLow) {

#ifdef LIME_VULKAN
		if (commandPoolHigh == 0 && commandPoolLow == 0) return;
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkCommandPool commandPool = (VkCommandPool)CombineVulkanHandle (commandPoolHigh, commandPoolLow);
		PFN_vkDestroyCommandPool vkDestroyCommandPool = LIME_VK_DEVICE_PROC (vkDestroyCommandPool);
		if (vkDestroyCommandPool) vkDestroyCommandPool (device, commandPool, 0);
#else
		lastVKError = "Lime was built without lime-vulkan support";
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM void HL_NAME(hl_vk_destroy_command_pool) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow,
		int commandPoolHigh, int commandPoolLow) {

#ifdef LIME_VULKAN
		if (commandPoolHigh == 0 && commandPoolLow == 0) return;
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkCommandPool commandPool = (VkCommandPool)CombineVulkanHandle (commandPoolHigh, commandPoolLow);
		PFN_vkDestroyCommandPool vkDestroyCommandPool = LIME_VK_DEVICE_PROC (vkDestroyCommandPool);
		if (vkDestroyCommandPool) vkDestroyCommandPool (device, commandPool, 0);
#else
		lastVKError = "Lime was built without lime-vulkan support";
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	bool lime_vk_reset_command_pool (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int commandPoolHigh,
		int commandPoolLow, int flags) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkCommandPool commandPool = (VkCommandPool)CombineVulkanHandle (commandPoolHigh, commandPoolLow);
		PFN_vkResetCommandPool vkResetCommandPool = LIME_VK_DEVICE_PROC (vkResetCommandPool);
		if (!vkResetCommandPool) return false;

		VkResult result = vkResetCommandPool (device, commandPool, flags);
		if (result != VK_SUCCESS) {

			lastVKError = "vkResetCommandPool failed";
			return false;

		}

		lastVKError.clear ();
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM bool HL_NAME(hl_vk_reset_command_pool) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow,
		int commandPoolHigh, int commandPoolLow, int flags) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkCommandPool commandPool = (VkCommandPool)CombineVulkanHandle (commandPoolHigh, commandPoolLow);
		PFN_vkResetCommandPool vkResetCommandPool = LIME_VK_DEVICE_PROC (vkResetCommandPool);
		if (!vkResetCommandPool) return false;

		VkResult result = vkResetCommandPool (device, commandPool, flags);
		if (result != VK_SUCCESS) {

			lastVKError = "vkResetCommandPool failed";
			return false;

		}

		lastVKError.clear ();
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	value lime_vk_allocate_command_buffer (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int commandPoolHigh,
		int commandPoolLow, int level) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkCommandPool commandPool = (VkCommandPool)CombineVulkanHandle (commandPoolHigh, commandPoolLow);
		PFN_vkAllocateCommandBuffers vkAllocateCommandBuffers = LIME_VK_DEVICE_PROC (vkAllocateCommandBuffers);
		if (!vkAllocateCommandBuffers) return alloc_null ();

		VkCommandBufferAllocateInfo allocateInfo;
		memset (&allocateInfo, 0, sizeof (allocateInfo));
		allocateInfo.sType = VK_STRUCTURE_TYPE_COMMAND_BUFFER_ALLOCATE_INFO;
		allocateInfo.commandPool = commandPool;
		allocateInfo.level = (VkCommandBufferLevel)level;
		allocateInfo.commandBufferCount = 1;

		VkCommandBuffer commandBuffer = VK_NULL_HANDLE;
		VkResult result = vkAllocateCommandBuffers (device, &allocateInfo, &commandBuffer);
		if (result != VK_SUCCESS) {

			lastVKError = "vkAllocateCommandBuffers failed";
			return alloc_null ();

		}

		lastVKError.clear ();
		return CreateVulkanHandleValue ((uint64_t)(uintptr_t)commandBuffer);
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return alloc_null ();
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM vdynamic* HL_NAME(hl_vk_allocate_command_buffer) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh,
		int deviceLow, int commandPoolHigh, int commandPoolLow, int level) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkCommandPool commandPool = (VkCommandPool)CombineVulkanHandle (commandPoolHigh, commandPoolLow);
		PFN_vkAllocateCommandBuffers vkAllocateCommandBuffers = LIME_VK_DEVICE_PROC (vkAllocateCommandBuffers);
		if (!vkAllocateCommandBuffers) return 0;

		VkCommandBufferAllocateInfo allocateInfo;
		memset (&allocateInfo, 0, sizeof (allocateInfo));
		allocateInfo.sType = VK_STRUCTURE_TYPE_COMMAND_BUFFER_ALLOCATE_INFO;
		allocateInfo.commandPool = commandPool;
		allocateInfo.level = (VkCommandBufferLevel)level;
		allocateInfo.commandBufferCount = 1;

		VkCommandBuffer commandBuffer = VK_NULL_HANDLE;
		VkResult result = vkAllocateCommandBuffers (device, &allocateInfo, &commandBuffer);
		if (result != VK_SUCCESS) {

			lastVKError = "vkAllocateCommandBuffers failed";
			return 0;

		}

		lastVKError.clear ();
		return HLCreateVulkanHandleValue ((uint64_t)(uintptr_t)commandBuffer);
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return 0;
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	void lime_vk_free_command_buffer (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int commandPoolHigh,
		int commandPoolLow, int commandBufferHigh, int commandBufferLow) {

#ifdef LIME_VULKAN
		if (commandBufferHigh == 0 && commandBufferLow == 0) return;
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkCommandPool commandPool = (VkCommandPool)CombineVulkanHandle (commandPoolHigh, commandPoolLow);
		VkCommandBuffer commandBuffer = (VkCommandBuffer)(uintptr_t)CombineVulkanHandle (commandBufferHigh, commandBufferLow);
		PFN_vkFreeCommandBuffers vkFreeCommandBuffers = LIME_VK_DEVICE_PROC (vkFreeCommandBuffers);
		if (vkFreeCommandBuffers) vkFreeCommandBuffers (device, commandPool, 1, &commandBuffer);
#else
		lastVKError = "Lime was built without lime-vulkan support";
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM void HL_NAME(hl_vk_free_command_buffer) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow,
		int commandPoolHigh, int commandPoolLow, int commandBufferHigh, int commandBufferLow) {

#ifdef LIME_VULKAN
		if (commandBufferHigh == 0 && commandBufferLow == 0) return;
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkCommandPool commandPool = (VkCommandPool)CombineVulkanHandle (commandPoolHigh, commandPoolLow);
		VkCommandBuffer commandBuffer = (VkCommandBuffer)(uintptr_t)CombineVulkanHandle (commandBufferHigh, commandBufferLow);
		PFN_vkFreeCommandBuffers vkFreeCommandBuffers = LIME_VK_DEVICE_PROC (vkFreeCommandBuffers);
		if (vkFreeCommandBuffers) vkFreeCommandBuffers (device, commandPool, 1, &commandBuffer);
#else
		lastVKError = "Lime was built without lime-vulkan support";
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	bool lime_vk_begin_command_buffer (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int commandBufferHigh,
		int commandBufferLow, int flags) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkCommandBuffer commandBuffer = (VkCommandBuffer)(uintptr_t)CombineVulkanHandle (commandBufferHigh, commandBufferLow);
		PFN_vkBeginCommandBuffer vkBeginCommandBuffer = LIME_VK_DEVICE_PROC (vkBeginCommandBuffer);
		if (!vkBeginCommandBuffer) return false;

		VkCommandBufferBeginInfo beginInfo;
		memset (&beginInfo, 0, sizeof (beginInfo));
		beginInfo.sType = VK_STRUCTURE_TYPE_COMMAND_BUFFER_BEGIN_INFO;
		beginInfo.flags = flags;

		VkResult result = vkBeginCommandBuffer (commandBuffer, &beginInfo);
		if (result != VK_SUCCESS) {

			lastVKError = "vkBeginCommandBuffer failed";
			return false;

		}

		lastVKError.clear ();
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM bool HL_NAME(hl_vk_begin_command_buffer) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow,
		int commandBufferHigh, int commandBufferLow, int flags) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkCommandBuffer commandBuffer = (VkCommandBuffer)(uintptr_t)CombineVulkanHandle (commandBufferHigh, commandBufferLow);
		PFN_vkBeginCommandBuffer vkBeginCommandBuffer = LIME_VK_DEVICE_PROC (vkBeginCommandBuffer);
		if (!vkBeginCommandBuffer) return false;

		VkCommandBufferBeginInfo beginInfo;
		memset (&beginInfo, 0, sizeof (beginInfo));
		beginInfo.sType = VK_STRUCTURE_TYPE_COMMAND_BUFFER_BEGIN_INFO;
		beginInfo.flags = flags;

		VkResult result = vkBeginCommandBuffer (commandBuffer, &beginInfo);
		if (result != VK_SUCCESS) {

			lastVKError = "vkBeginCommandBuffer failed";
			return false;

		}

		lastVKError.clear ();
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	bool lime_vk_end_command_buffer (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int commandBufferHigh,
		int commandBufferLow) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkCommandBuffer commandBuffer = (VkCommandBuffer)(uintptr_t)CombineVulkanHandle (commandBufferHigh, commandBufferLow);
		PFN_vkEndCommandBuffer vkEndCommandBuffer = LIME_VK_DEVICE_PROC (vkEndCommandBuffer);
		if (!vkEndCommandBuffer) return false;

		VkResult result = vkEndCommandBuffer (commandBuffer);
		if (result != VK_SUCCESS) {

			lastVKError = "vkEndCommandBuffer failed";
			return false;

		}

		lastVKError.clear ();
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM bool HL_NAME(hl_vk_end_command_buffer) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow,
		int commandBufferHigh, int commandBufferLow) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkCommandBuffer commandBuffer = (VkCommandBuffer)(uintptr_t)CombineVulkanHandle (commandBufferHigh, commandBufferLow);
		PFN_vkEndCommandBuffer vkEndCommandBuffer = LIME_VK_DEVICE_PROC (vkEndCommandBuffer);
		if (!vkEndCommandBuffer) return false;

		VkResult result = vkEndCommandBuffer (commandBuffer);
		if (result != VK_SUCCESS) {

			lastVKError = "vkEndCommandBuffer failed";
			return false;

		}

		lastVKError.clear ();
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	bool lime_vk_reset_command_buffer (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int commandBufferHigh,
		int commandBufferLow, int flags) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkCommandBuffer commandBuffer = (VkCommandBuffer)(uintptr_t)CombineVulkanHandle (commandBufferHigh, commandBufferLow);
		PFN_vkResetCommandBuffer vkResetCommandBuffer = LIME_VK_DEVICE_PROC (vkResetCommandBuffer);
		if (!vkResetCommandBuffer) return false;

		VkResult result = vkResetCommandBuffer (commandBuffer, flags);
		if (result != VK_SUCCESS) {

			lastVKError = "vkResetCommandBuffer failed";
			return false;

		}

		lastVKError.clear ();
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM bool HL_NAME(hl_vk_reset_command_buffer) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow,
		int commandBufferHigh, int commandBufferLow, int flags) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkCommandBuffer commandBuffer = (VkCommandBuffer)(uintptr_t)CombineVulkanHandle (commandBufferHigh, commandBufferLow);
		PFN_vkResetCommandBuffer vkResetCommandBuffer = LIME_VK_DEVICE_PROC (vkResetCommandBuffer);
		if (!vkResetCommandBuffer) return false;

		VkResult result = vkResetCommandBuffer (commandBuffer, flags);
		if (result != VK_SUCCESS) {

			lastVKError = "vkResetCommandBuffer failed";
			return false;

		}

		lastVKError.clear ();
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	value lime_vk_create_semaphore (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		PFN_vkCreateSemaphore vkCreateSemaphore = LIME_VK_DEVICE_PROC (vkCreateSemaphore);
		if (!vkCreateSemaphore) return alloc_null ();

		VkSemaphoreCreateInfo createInfo;
		memset (&createInfo, 0, sizeof (createInfo));
		createInfo.sType = VK_STRUCTURE_TYPE_SEMAPHORE_CREATE_INFO;

		VkSemaphore semaphore = VK_NULL_HANDLE;
		VkResult result = vkCreateSemaphore (device, &createInfo, 0, &semaphore);
		if (result != VK_SUCCESS) {

			lastVKError = "vkCreateSemaphore failed";
			return alloc_null ();

		}

		lastVKError.clear ();
		return CreateVulkanHandleValue ((uint64_t)semaphore);
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return alloc_null ();
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM vdynamic* HL_NAME(hl_vk_create_semaphore) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		PFN_vkCreateSemaphore vkCreateSemaphore = LIME_VK_DEVICE_PROC (vkCreateSemaphore);
		if (!vkCreateSemaphore) return 0;

		VkSemaphoreCreateInfo createInfo;
		memset (&createInfo, 0, sizeof (createInfo));
		createInfo.sType = VK_STRUCTURE_TYPE_SEMAPHORE_CREATE_INFO;

		VkSemaphore semaphore = VK_NULL_HANDLE;
		VkResult result = vkCreateSemaphore (device, &createInfo, 0, &semaphore);
		if (result != VK_SUCCESS) {

			lastVKError = "vkCreateSemaphore failed";
			return 0;

		}

		lastVKError.clear ();
		return HLCreateVulkanHandleValue ((uint64_t)semaphore);
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return 0;
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	void lime_vk_destroy_semaphore (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int semaphoreHigh,
		int semaphoreLow) {

#ifdef LIME_VULKAN
		if (semaphoreHigh == 0 && semaphoreLow == 0) return;
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkSemaphore semaphore = (VkSemaphore)CombineVulkanHandle (semaphoreHigh, semaphoreLow);
		PFN_vkDestroySemaphore vkDestroySemaphore = LIME_VK_DEVICE_PROC (vkDestroySemaphore);
		if (vkDestroySemaphore) vkDestroySemaphore (device, semaphore, 0);
#else
		lastVKError = "Lime was built without lime-vulkan support";
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM void HL_NAME(hl_vk_destroy_semaphore) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow,
		int semaphoreHigh, int semaphoreLow) {

#ifdef LIME_VULKAN
		if (semaphoreHigh == 0 && semaphoreLow == 0) return;
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkSemaphore semaphore = (VkSemaphore)CombineVulkanHandle (semaphoreHigh, semaphoreLow);
		PFN_vkDestroySemaphore vkDestroySemaphore = LIME_VK_DEVICE_PROC (vkDestroySemaphore);
		if (vkDestroySemaphore) vkDestroySemaphore (device, semaphore, 0);
#else
		lastVKError = "Lime was built without lime-vulkan support";
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	value lime_vk_create_fence (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int flags) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		PFN_vkCreateFence vkCreateFence = LIME_VK_DEVICE_PROC (vkCreateFence);
		if (!vkCreateFence) return alloc_null ();

		VkFenceCreateInfo createInfo;
		memset (&createInfo, 0, sizeof (createInfo));
		createInfo.sType = VK_STRUCTURE_TYPE_FENCE_CREATE_INFO;
		createInfo.flags = flags;

		VkFence fence = VK_NULL_HANDLE;
		VkResult result = vkCreateFence (device, &createInfo, 0, &fence);
		if (result != VK_SUCCESS) {

			lastVKError = "vkCreateFence failed";
			return alloc_null ();

		}

		lastVKError.clear ();
		return CreateVulkanHandleValue ((uint64_t)fence);
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return alloc_null ();
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM vdynamic* HL_NAME(hl_vk_create_fence) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow,
		int flags) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		PFN_vkCreateFence vkCreateFence = LIME_VK_DEVICE_PROC (vkCreateFence);
		if (!vkCreateFence) return 0;

		VkFenceCreateInfo createInfo;
		memset (&createInfo, 0, sizeof (createInfo));
		createInfo.sType = VK_STRUCTURE_TYPE_FENCE_CREATE_INFO;
		createInfo.flags = flags;

		VkFence fence = VK_NULL_HANDLE;
		VkResult result = vkCreateFence (device, &createInfo, 0, &fence);
		if (result != VK_SUCCESS) {

			lastVKError = "vkCreateFence failed";
			return 0;

		}

		lastVKError.clear ();
		return HLCreateVulkanHandleValue ((uint64_t)fence);
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return 0;
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	void lime_vk_destroy_fence (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int fenceHigh, int fenceLow) {

#ifdef LIME_VULKAN
		if (fenceHigh == 0 && fenceLow == 0) return;
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkFence fence = (VkFence)CombineVulkanHandle (fenceHigh, fenceLow);
		PFN_vkDestroyFence vkDestroyFence = LIME_VK_DEVICE_PROC (vkDestroyFence);
		if (vkDestroyFence) vkDestroyFence (device, fence, 0);
#else
		lastVKError = "Lime was built without lime-vulkan support";
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM void HL_NAME(hl_vk_destroy_fence) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int fenceHigh,
		int fenceLow) {

#ifdef LIME_VULKAN
		if (fenceHigh == 0 && fenceLow == 0) return;
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkFence fence = (VkFence)CombineVulkanHandle (fenceHigh, fenceLow);
		PFN_vkDestroyFence vkDestroyFence = LIME_VK_DEVICE_PROC (vkDestroyFence);
		if (vkDestroyFence) vkDestroyFence (device, fence, 0);
#else
		lastVKError = "Lime was built without lime-vulkan support";
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	int lime_vk_wait_for_fence (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int fenceHigh, int fenceLow,
		int timeoutHigh, int timeoutLow) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkFence fence = (VkFence)CombineVulkanHandle (fenceHigh, fenceLow);
		uint64_t timeout = CombineVulkanHandle (timeoutHigh, timeoutLow);
		PFN_vkWaitForFences vkWaitForFences = LIME_VK_DEVICE_PROC (vkWaitForFences);
		if (!vkWaitForFences) return VK_ERROR_INITIALIZATION_FAILED;

		// The result itself, as a timeout, the usual answer to a poll, and a
		// lost device were both false with the same error (#2701)
		VkResult result = vkWaitForFences (device, 1, &fence, VK_TRUE, timeout);
		if (result == VK_SUCCESS) lastVKError.clear ();
		else if (result != VK_TIMEOUT) lastVKError = "vkWaitForFences failed";
		return result;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return -3; // VK_ERROR_INITIALIZATION_FAILED
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM int HL_NAME(hl_vk_wait_for_fence) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int fenceHigh,
		int fenceLow, int timeoutHigh, int timeoutLow) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkFence fence = (VkFence)CombineVulkanHandle (fenceHigh, fenceLow);
		uint64_t timeout = CombineVulkanHandle (timeoutHigh, timeoutLow);
		PFN_vkWaitForFences vkWaitForFences = LIME_VK_DEVICE_PROC (vkWaitForFences);
		if (!vkWaitForFences) return VK_ERROR_INITIALIZATION_FAILED;

		// The result itself, as a timeout, the usual answer to a poll, and a
		// lost device were both false with the same error (#2701)
		VkResult result = vkWaitForFences (device, 1, &fence, VK_TRUE, timeout);
		if (result == VK_SUCCESS) lastVKError.clear ();
		else if (result != VK_TIMEOUT) lastVKError = "vkWaitForFences failed";
		return result;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return -3; // VK_ERROR_INITIALIZATION_FAILED
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	bool lime_vk_reset_fence (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int fenceHigh, int fenceLow) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkFence fence = (VkFence)CombineVulkanHandle (fenceHigh, fenceLow);
		PFN_vkResetFences vkResetFences = LIME_VK_DEVICE_PROC (vkResetFences);
		if (!vkResetFences) return false;

		VkResult result = vkResetFences (device, 1, &fence);
		if (result != VK_SUCCESS) {

			lastVKError = "vkResetFences failed";
			return false;

		}

		lastVKError.clear ();
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM bool HL_NAME(hl_vk_reset_fence) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int fenceHigh,
		int fenceLow) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkFence fence = (VkFence)CombineVulkanHandle (fenceHigh, fenceLow);
		PFN_vkResetFences vkResetFences = LIME_VK_DEVICE_PROC (vkResetFences);
		if (!vkResetFences) return false;

		VkResult result = vkResetFences (device, 1, &fence);
		if (result != VK_SUCCESS) {

			lastVKError = "vkResetFences failed";
			return false;

		}

		lastVKError.clear ();
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	bool lime_vk_queue_submit (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int queueHigh, int queueLow,
		int commandBufferHigh, int commandBufferLow, int fenceHigh, int fenceLow) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkQueue queue = (VkQueue)(uintptr_t)CombineVulkanHandle (queueHigh, queueLow);
		VkCommandBuffer commandBuffer = (VkCommandBuffer)(uintptr_t)CombineVulkanHandle (commandBufferHigh, commandBufferLow);
		VkFence fence = (VkFence)CombineVulkanHandle (fenceHigh, fenceLow);
		PFN_vkQueueSubmit vkQueueSubmit = LIME_VK_DEVICE_PROC (vkQueueSubmit);
		if (!vkQueueSubmit) return false;

		VkSubmitInfo submitInfo;
		memset (&submitInfo, 0, sizeof (submitInfo));
		submitInfo.sType = VK_STRUCTURE_TYPE_SUBMIT_INFO;
		submitInfo.commandBufferCount = 1;
		submitInfo.pCommandBuffers = &commandBuffer;

		VkResult result = vkQueueSubmit (queue, 1, &submitInfo, fence);
		if (result != VK_SUCCESS) {

			char error[64];
			::snprintf (error, sizeof (error), "vkQueueSubmit failed: %d", (int)result);
			lastVKError = error;
			return false;

		}

		lastVKError.clear ();
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM bool HL_NAME(hl_vk_queue_submit) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int queueHigh,
		int queueLow, int commandBufferHigh, int commandBufferLow, int fenceHigh, int fenceLow) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkQueue queue = (VkQueue)(uintptr_t)CombineVulkanHandle (queueHigh, queueLow);
		VkCommandBuffer commandBuffer = (VkCommandBuffer)(uintptr_t)CombineVulkanHandle (commandBufferHigh, commandBufferLow);
		VkFence fence = (VkFence)CombineVulkanHandle (fenceHigh, fenceLow);
		PFN_vkQueueSubmit vkQueueSubmit = LIME_VK_DEVICE_PROC (vkQueueSubmit);
		if (!vkQueueSubmit) return false;

		VkSubmitInfo submitInfo;
		memset (&submitInfo, 0, sizeof (submitInfo));
		submitInfo.sType = VK_STRUCTURE_TYPE_SUBMIT_INFO;
		submitInfo.commandBufferCount = 1;
		submitInfo.pCommandBuffers = &commandBuffer;

		VkResult result = vkQueueSubmit (queue, 1, &submitInfo, fence);
		if (result != VK_SUCCESS) {

			char error[64];
			::snprintf (error, sizeof (error), "vkQueueSubmit failed: %d", (int)result);
			lastVKError = error;
			return false;

		}

		lastVKError.clear ();
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	value lime_vk_allocate_memory (value window, int instanceHigh, int instanceLow, int physicalDeviceHigh, int physicalDeviceLow, int deviceHigh,
		int deviceLow, int sizeHigh, int sizeLow, int memoryTypeBits, int properties) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkPhysicalDevice physicalDevice = (VkPhysicalDevice)(uintptr_t)CombineVulkanHandle (physicalDeviceHigh, physicalDeviceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		uint64_t size = CombineVulkanHandle (sizeHigh, sizeLow);
		uint32_t memoryTypeIndex = 0;
		if (!FindManagedVulkanMemoryType (targetWindow, instance, physicalDevice, (uint32_t)memoryTypeBits, (VkMemoryPropertyFlags)properties,
			&memoryTypeIndex)) {

			return alloc_null ();

		}

		PFN_vkAllocateMemory vkAllocateMemory = LIME_VK_DEVICE_PROC (vkAllocateMemory);
		if (!vkAllocateMemory) return alloc_null ();

		VkMemoryAllocateInfo allocateInfo;
		memset (&allocateInfo, 0, sizeof (allocateInfo));
		allocateInfo.sType = VK_STRUCTURE_TYPE_MEMORY_ALLOCATE_INFO;
		allocateInfo.allocationSize = (VkDeviceSize)size;
		allocateInfo.memoryTypeIndex = memoryTypeIndex;

		VkDeviceMemory memory = VK_NULL_HANDLE;
		VkResult result = vkAllocateMemory (device, &allocateInfo, 0, &memory);
		if (result == VK_SUCCESS) managedVulkanAllocationSizes[GetManagedVulkanMappedMemoryKey (device, memory)] = allocateInfo.allocationSize;
		if (result != VK_SUCCESS) {

			lastVKError = "vkAllocateMemory failed";
			return alloc_null ();

		}

		lastVKError.clear ();
		return CreateVulkanMemoryValue (memory, memoryTypeIndex);
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return alloc_null ();
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM vdynamic* HL_NAME(hl_vk_allocate_memory) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int physicalDeviceHigh,
		int physicalDeviceLow, int deviceHigh, int deviceLow, int sizeHigh, int sizeLow, int memoryTypeBits, int properties) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkPhysicalDevice physicalDevice = (VkPhysicalDevice)(uintptr_t)CombineVulkanHandle (physicalDeviceHigh, physicalDeviceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		uint64_t size = CombineVulkanHandle (sizeHigh, sizeLow);
		uint32_t memoryTypeIndex = 0;
		if (!FindManagedVulkanMemoryType (targetWindow, instance, physicalDevice, (uint32_t)memoryTypeBits, (VkMemoryPropertyFlags)properties,
			&memoryTypeIndex)) {

			return 0;

		}

		PFN_vkAllocateMemory vkAllocateMemory = LIME_VK_DEVICE_PROC (vkAllocateMemory);
		if (!vkAllocateMemory) return 0;

		VkMemoryAllocateInfo allocateInfo;
		memset (&allocateInfo, 0, sizeof (allocateInfo));
		allocateInfo.sType = VK_STRUCTURE_TYPE_MEMORY_ALLOCATE_INFO;
		allocateInfo.allocationSize = (VkDeviceSize)size;
		allocateInfo.memoryTypeIndex = memoryTypeIndex;

		VkDeviceMemory memory = VK_NULL_HANDLE;
		VkResult result = vkAllocateMemory (device, &allocateInfo, 0, &memory);
		if (result == VK_SUCCESS) managedVulkanAllocationSizes[GetManagedVulkanMappedMemoryKey (device, memory)] = allocateInfo.allocationSize;
		if (result != VK_SUCCESS) {

			lastVKError = "vkAllocateMemory failed";
			return 0;

		}

		lastVKError.clear ();
		return HLCreateVulkanMemoryValue (memory, memoryTypeIndex);
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return 0;
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	void lime_vk_free_memory (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int memoryHigh, int memoryLow) {

#ifdef LIME_VULKAN
		if (memoryHigh == 0 && memoryLow == 0) return;
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkDeviceMemory memory = (VkDeviceMemory)CombineVulkanHandle (memoryHigh, memoryLow);
		PFN_vkFreeMemory vkFreeMemory = LIME_VK_DEVICE_PROC (vkFreeMemory);
		if (vkFreeMemory) {

			ManagedVulkanMemoryKey mapKey = GetManagedVulkanMappedMemoryKey (device, memory);
			ManagedVulkanMappedMemoryMap::iterator mapped = mappedVulkanMemory.find (mapKey);
			if (mapped != mappedVulkanMemory.end ()) {

				PFN_vkUnmapMemory vkUnmapMemory = LIME_VK_DEVICE_PROC (vkUnmapMemory);
				if (vkUnmapMemory) vkUnmapMemory (device, memory);
				mappedVulkanMemory.erase (mapped);

			}

			managedVulkanAllocationSizes.erase (GetManagedVulkanMappedMemoryKey (device, memory));
			vkFreeMemory (device, memory, 0);
			lastVKError.clear ();

		}
#else
		lastVKError = "Lime was built without lime-vulkan support";
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM void HL_NAME(hl_vk_free_memory) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow,
		int memoryHigh, int memoryLow) {

#ifdef LIME_VULKAN
		if (memoryHigh == 0 && memoryLow == 0) return;
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkDeviceMemory memory = (VkDeviceMemory)CombineVulkanHandle (memoryHigh, memoryLow);
		PFN_vkFreeMemory vkFreeMemory = LIME_VK_DEVICE_PROC (vkFreeMemory);
		if (vkFreeMemory) {

			ManagedVulkanMemoryKey mapKey = GetManagedVulkanMappedMemoryKey (device, memory);
			ManagedVulkanMappedMemoryMap::iterator mapped = mappedVulkanMemory.find (mapKey);
			if (mapped != mappedVulkanMemory.end ()) {

				PFN_vkUnmapMemory vkUnmapMemory = LIME_VK_DEVICE_PROC (vkUnmapMemory);
				if (vkUnmapMemory) vkUnmapMemory (device, memory);
				mappedVulkanMemory.erase (mapped);

			}

			managedVulkanAllocationSizes.erase (GetManagedVulkanMappedMemoryKey (device, memory));
			vkFreeMemory (device, memory, 0);
			lastVKError.clear ();

		}
#else
		lastVKError = "Lime was built without lime-vulkan support";
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	bool lime_vk_upload_memory (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int memoryHigh, int memoryLow,
		int offsetHigh, int offsetLow, value bytes, int byteOffset, int byteLength) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkDeviceMemory memory = (VkDeviceMemory)CombineVulkanHandle (memoryHigh, memoryLow);
		uint64_t offset = CombineVulkanHandle (offsetHigh, offsetLow);
		Bytes data (bytes);
		if (!memory || !data.b || byteOffset < 0 || byteLength < 0 || byteOffset + byteLength > data.length) {

			lastVKError = "Invalid Vulkan memory upload range";
			return false;

		}

		void* existing = 0;
		if (!FindManagedVulkanRange (device, memory, (uint64_t)offset, (uint64_t)byteLength, &existing)) return false;

		if (existing) {

			memcpy (existing, data.b + byteOffset, byteLength);
			lastVKError.clear ();
			return true;

		}

		PFN_vkMapMemory vkMapMemory = LIME_VK_DEVICE_PROC (vkMapMemory);
		PFN_vkUnmapMemory vkUnmapMemory = LIME_VK_DEVICE_PROC (vkUnmapMemory);
		if (!vkMapMemory || !vkUnmapMemory) return false;

		void* mappedData = 0;
		VkResult result = vkMapMemory (device, memory, (VkDeviceSize)offset, (VkDeviceSize)byteLength, 0, &mappedData);
		if (result != VK_SUCCESS || !mappedData) {

			lastVKError = "vkMapMemory failed";
			return false;

		}

		memcpy (mappedData, data.b + byteOffset, byteLength);
		vkUnmapMemory (device, memory);
		lastVKError.clear ();
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM bool HL_NAME(hl_vk_upload_memory) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow,
		int memoryHigh, int memoryLow, int offsetHigh, int offsetLow, Bytes* bytes, int byteOffset, int byteLength) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkDeviceMemory memory = (VkDeviceMemory)CombineVulkanHandle (memoryHigh, memoryLow);
		uint64_t offset = CombineVulkanHandle (offsetHigh, offsetLow);
		if (!memory || !bytes || !bytes->b || byteOffset < 0 || byteLength < 0 || byteOffset + byteLength > bytes->length) {

			lastVKError = "Invalid Vulkan memory upload range";
			return false;

		}

		void* existing = 0;
		if (!FindManagedVulkanRange (device, memory, (uint64_t)offset, (uint64_t)byteLength, &existing)) return false;

		if (existing) {

			memcpy (existing, bytes->b + byteOffset, byteLength);
			lastVKError.clear ();
			return true;

		}

		PFN_vkMapMemory vkMapMemory = LIME_VK_DEVICE_PROC (vkMapMemory);
		PFN_vkUnmapMemory vkUnmapMemory = LIME_VK_DEVICE_PROC (vkUnmapMemory);
		if (!vkMapMemory || !vkUnmapMemory) return false;

		void* mappedData = 0;
		VkResult result = vkMapMemory (device, memory, (VkDeviceSize)offset, (VkDeviceSize)byteLength, 0, &mappedData);
		if (result != VK_SUCCESS || !mappedData) {

			lastVKError = "vkMapMemory failed";
			return false;

		}

		memcpy (mappedData, bytes->b + byteOffset, byteLength);
		vkUnmapMemory (device, memory);
		lastVKError.clear ();
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	bool lime_vk_download_memory (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int memoryHigh, int memoryLow,
		int offsetHigh, int offsetLow, value bytes, int byteOffset, int byteLength) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkDeviceMemory memory = (VkDeviceMemory)CombineVulkanHandle (memoryHigh, memoryLow);
		uint64_t offset = CombineVulkanHandle (offsetHigh, offsetLow);
		Bytes data (bytes);
		if (!memory || !data.b || byteOffset < 0 || byteLength < 0 || byteOffset + byteLength > data.length) {

			lastVKError = "Invalid Vulkan memory download range";
			return false;

		}

		void* existing = 0;
		if (!FindManagedVulkanRange (device, memory, (uint64_t)offset, (uint64_t)byteLength, &existing)) return false;

		if (existing) {

			memcpy (data.b + byteOffset, existing, byteLength);
			lastVKError.clear ();
			return true;

		}

		PFN_vkMapMemory vkMapMemory = LIME_VK_DEVICE_PROC (vkMapMemory);
		PFN_vkUnmapMemory vkUnmapMemory = LIME_VK_DEVICE_PROC (vkUnmapMemory);
		if (!vkMapMemory || !vkUnmapMemory) return false;

		void* mappedData = 0;
		VkResult result = vkMapMemory (device, memory, (VkDeviceSize)offset, (VkDeviceSize)byteLength, 0, &mappedData);
		if (result != VK_SUCCESS || !mappedData) {

			lastVKError = "vkMapMemory failed";
			return false;

		}

		memcpy (data.b + byteOffset, mappedData, byteLength);
		vkUnmapMemory (device, memory);
		lastVKError.clear ();
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM bool HL_NAME(hl_vk_download_memory) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow,
		int memoryHigh, int memoryLow, int offsetHigh, int offsetLow, Bytes* bytes, int byteOffset, int byteLength) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkDeviceMemory memory = (VkDeviceMemory)CombineVulkanHandle (memoryHigh, memoryLow);
		uint64_t offset = CombineVulkanHandle (offsetHigh, offsetLow);
		if (!memory || !bytes || !bytes->b || byteOffset < 0 || byteLength < 0 || byteOffset + byteLength > bytes->length) {

			lastVKError = "Invalid Vulkan memory download range";
			return false;

		}

		void* existing = 0;
		if (!FindManagedVulkanRange (device, memory, (uint64_t)offset, (uint64_t)byteLength, &existing)) return false;

		if (existing) {

			memcpy (bytes->b + byteOffset, existing, byteLength);
			lastVKError.clear ();
			return true;

		}

		PFN_vkMapMemory vkMapMemory = LIME_VK_DEVICE_PROC (vkMapMemory);
		PFN_vkUnmapMemory vkUnmapMemory = LIME_VK_DEVICE_PROC (vkUnmapMemory);
		if (!vkMapMemory || !vkUnmapMemory) return false;

		void* mappedData = 0;
		VkResult result = vkMapMemory (device, memory, (VkDeviceSize)offset, (VkDeviceSize)byteLength, 0, &mappedData);
		if (result != VK_SUCCESS || !mappedData) {

			lastVKError = "vkMapMemory failed";
			return false;

		}

		memcpy (bytes->b + byteOffset, mappedData, byteLength);
		vkUnmapMemory (device, memory);
		lastVKError.clear ();
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	bool lime_vk_map_memory (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int memoryHigh, int memoryLow,
		int offsetHigh, int offsetLow, int sizeHigh, int sizeLow, int flags) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkDeviceMemory memory = (VkDeviceMemory)CombineVulkanHandle (memoryHigh, memoryLow);
		VkDeviceSize offset = (VkDeviceSize)CombineVulkanHandle (offsetHigh, offsetLow);
		VkDeviceSize size = NormalizeVulkanRangeSize (CombineVulkanHandle (sizeHigh, sizeLow));
		if (!memory) return false;

		ManagedVulkanMemoryKey mapKey = GetManagedVulkanMappedMemoryKey (device, memory);
		if (mappedVulkanMemory.find (mapKey) != mappedVulkanMemory.end ()) {

			lastVKError.clear ();
			return true;

		}

		PFN_vkMapMemory vkMapMemory = LIME_VK_DEVICE_PROC (vkMapMemory);
		if (!vkMapMemory) return false;

		void* mappedData = 0;
		VkResult result = vkMapMemory (device, memory, offset, size, (VkMemoryMapFlags)flags, &mappedData);
		if (result != VK_SUCCESS || !mappedData) {

			lastVKError = "vkMapMemory failed";
			return false;

		}

		ManagedVulkanMappedMemory mapped;
		mapped.device = device;
		mapped.memory = memory;
		mapped.offset = offset;
		mapped.size = size;
		mapped.data = mappedData;

		if (size == VK_WHOLE_SIZE) {

			std::map<ManagedVulkanMemoryKey, VkDeviceSize>::iterator allocation = managedVulkanAllocationSizes.find (mapKey);
			if (allocation != managedVulkanAllocationSizes.end () && allocation->second >= offset) mapped.size = allocation->second - offset;

		}

		mappedVulkanMemory[mapKey] = mapped;
		lastVKError.clear ();
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM bool HL_NAME(hl_vk_map_memory) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow,
		int memoryHigh, int memoryLow, int offsetHigh, int offsetLow, int sizeHigh, int sizeLow, int flags) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkDeviceMemory memory = (VkDeviceMemory)CombineVulkanHandle (memoryHigh, memoryLow);
		VkDeviceSize offset = (VkDeviceSize)CombineVulkanHandle (offsetHigh, offsetLow);
		VkDeviceSize size = NormalizeVulkanRangeSize (CombineVulkanHandle (sizeHigh, sizeLow));
		if (!memory) return false;

		ManagedVulkanMemoryKey mapKey = GetManagedVulkanMappedMemoryKey (device, memory);
		if (mappedVulkanMemory.find (mapKey) != mappedVulkanMemory.end ()) {

			lastVKError.clear ();
			return true;

		}

		PFN_vkMapMemory vkMapMemory = LIME_VK_DEVICE_PROC (vkMapMemory);
		if (!vkMapMemory) return false;

		void* mappedData = 0;
		VkResult result = vkMapMemory (device, memory, offset, size, (VkMemoryMapFlags)flags, &mappedData);
		if (result != VK_SUCCESS || !mappedData) {

			lastVKError = "vkMapMemory failed";
			return false;

		}

		ManagedVulkanMappedMemory mapped;
		mapped.device = device;
		mapped.memory = memory;
		mapped.offset = offset;
		mapped.size = size;
		mapped.data = mappedData;

		if (size == VK_WHOLE_SIZE) {

			std::map<ManagedVulkanMemoryKey, VkDeviceSize>::iterator allocation = managedVulkanAllocationSizes.find (mapKey);
			if (allocation != managedVulkanAllocationSizes.end () && allocation->second >= offset) mapped.size = allocation->second - offset;

		}

		mappedVulkanMemory[mapKey] = mapped;
		lastVKError.clear ();
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	void lime_vk_unmap_memory (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int memoryHigh, int memoryLow) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkDeviceMemory memory = (VkDeviceMemory)CombineVulkanHandle (memoryHigh, memoryLow);
		ManagedVulkanMemoryKey mapKey = GetManagedVulkanMappedMemoryKey (device, memory);
		ManagedVulkanMappedMemoryMap::iterator mapped = mappedVulkanMemory.find (mapKey);
		if (mapped == mappedVulkanMemory.end ()) return;

		PFN_vkUnmapMemory vkUnmapMemory = LIME_VK_DEVICE_PROC (vkUnmapMemory);
		if (!vkUnmapMemory) return;

		vkUnmapMemory (device, memory);
		mappedVulkanMemory.erase (mapped);
		lastVKError.clear ();
#else
		lastVKError = "Lime was built without lime-vulkan support";
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM void HL_NAME(hl_vk_unmap_memory) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow,
		int memoryHigh, int memoryLow) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkDeviceMemory memory = (VkDeviceMemory)CombineVulkanHandle (memoryHigh, memoryLow);
		ManagedVulkanMemoryKey mapKey = GetManagedVulkanMappedMemoryKey (device, memory);
		ManagedVulkanMappedMemoryMap::iterator mapped = mappedVulkanMemory.find (mapKey);
		if (mapped == mappedVulkanMemory.end ()) return;

		PFN_vkUnmapMemory vkUnmapMemory = LIME_VK_DEVICE_PROC (vkUnmapMemory);
		if (!vkUnmapMemory) return;

		vkUnmapMemory (device, memory);
		mappedVulkanMemory.erase (mapped);
		lastVKError.clear ();
#else
		lastVKError = "Lime was built without lime-vulkan support";
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	bool lime_vk_write_mapped_memory (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int memoryHigh, int memoryLow,
		int offsetHigh, int offsetLow, value bytes, int byteOffset, int byteLength) {

#ifdef LIME_VULKAN
		Bytes data (bytes);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkDeviceMemory memory = (VkDeviceMemory)CombineVulkanHandle (memoryHigh, memoryLow);
		uint64_t offset = CombineVulkanHandle (offsetHigh, offsetLow);
		if (!memory || !data.b || byteOffset < 0 || byteLength < 0 || byteOffset + byteLength > data.length) {

			lastVKError = "Invalid mapped Vulkan memory write range";
			return false;

		}

		ManagedVulkanMappedMemoryMap::iterator mapped = mappedVulkanMemory.find (GetManagedVulkanMappedMemoryKey (device, memory));
		if (mapped == mappedVulkanMemory.end ()) {

			lastVKError = "Vulkan memory is not mapped";
			return false;

		}

		if (offset < mapped->second.offset) {

			lastVKError = "Mapped Vulkan memory write offset is outside the mapped range";
			return false;

		}

		uint64_t relativeOffset = offset - mapped->second.offset;
		if (mapped->second.size == VK_WHOLE_SIZE || relativeOffset + (uint64_t)byteLength > (uint64_t)mapped->second.size) {

			lastVKError = "Mapped Vulkan memory write exceeds the mapped range";
			return false;

		}

		memcpy ((unsigned char*)mapped->second.data + relativeOffset, data.b + byteOffset, byteLength);
		lastVKError.clear ();
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM bool HL_NAME(hl_vk_write_mapped_memory) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow,
		int memoryHigh, int memoryLow, int offsetHigh, int offsetLow, Bytes* bytes, int byteOffset, int byteLength) {

#ifdef LIME_VULKAN
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkDeviceMemory memory = (VkDeviceMemory)CombineVulkanHandle (memoryHigh, memoryLow);
		uint64_t offset = CombineVulkanHandle (offsetHigh, offsetLow);
		if (!memory || !bytes || !bytes->b || byteOffset < 0 || byteLength < 0 || byteOffset + byteLength > bytes->length) {

			lastVKError = "Invalid mapped Vulkan memory write range";
			return false;

		}

		ManagedVulkanMappedMemoryMap::iterator mapped = mappedVulkanMemory.find (GetManagedVulkanMappedMemoryKey (device, memory));
		if (mapped == mappedVulkanMemory.end ()) {

			lastVKError = "Vulkan memory is not mapped";
			return false;

		}

		if (offset < mapped->second.offset) {

			lastVKError = "Mapped Vulkan memory write offset is outside the mapped range";
			return false;

		}

		uint64_t relativeOffset = offset - mapped->second.offset;
		if (mapped->second.size == VK_WHOLE_SIZE || relativeOffset + (uint64_t)byteLength > (uint64_t)mapped->second.size) {

			lastVKError = "Mapped Vulkan memory write exceeds the mapped range";
			return false;

		}

		memcpy ((unsigned char*)mapped->second.data + relativeOffset, bytes->b + byteOffset, byteLength);
		lastVKError.clear ();
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	bool lime_vk_flush_mapped_memory (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int memoryHigh,
		int memoryLow, int offsetHigh, int offsetLow, int sizeHigh, int sizeLow) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkDeviceMemory memory = (VkDeviceMemory)CombineVulkanHandle (memoryHigh, memoryLow);
		PFN_vkFlushMappedMemoryRanges vkFlushMappedMemoryRanges =
			LIME_VK_DEVICE_PROC (vkFlushMappedMemoryRanges);
		if (!vkFlushMappedMemoryRanges || !memory) return false;

		VkMappedMemoryRange range;
		memset (&range, 0, sizeof (range));
		range.sType = VK_STRUCTURE_TYPE_MAPPED_MEMORY_RANGE;
		range.memory = memory;
		range.offset = (VkDeviceSize)CombineVulkanHandle (offsetHigh, offsetLow);
		range.size = NormalizeVulkanRangeSize (CombineVulkanHandle (sizeHigh, sizeLow));
		VkResult result = vkFlushMappedMemoryRanges (device, 1, &range);
		if (result != VK_SUCCESS) {

			lastVKError = "vkFlushMappedMemoryRanges failed";
			return false;

		}

		lastVKError.clear ();
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM bool HL_NAME(hl_vk_flush_mapped_memory) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow,
		int memoryHigh, int memoryLow, int offsetHigh, int offsetLow, int sizeHigh, int sizeLow) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkDeviceMemory memory = (VkDeviceMemory)CombineVulkanHandle (memoryHigh, memoryLow);
		PFN_vkFlushMappedMemoryRanges vkFlushMappedMemoryRanges =
			LIME_VK_DEVICE_PROC (vkFlushMappedMemoryRanges);
		if (!vkFlushMappedMemoryRanges || !memory) return false;

		VkMappedMemoryRange range;
		memset (&range, 0, sizeof (range));
		range.sType = VK_STRUCTURE_TYPE_MAPPED_MEMORY_RANGE;
		range.memory = memory;
		range.offset = (VkDeviceSize)CombineVulkanHandle (offsetHigh, offsetLow);
		range.size = NormalizeVulkanRangeSize (CombineVulkanHandle (sizeHigh, sizeLow));
		VkResult result = vkFlushMappedMemoryRanges (device, 1, &range);
		if (result != VK_SUCCESS) {

			lastVKError = "vkFlushMappedMemoryRanges failed";
			return false;

		}

		lastVKError.clear ();
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	bool lime_vk_invalidate_mapped_memory (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int memoryHigh,
		int memoryLow, int offsetHigh, int offsetLow, int sizeHigh, int sizeLow) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkDeviceMemory memory = (VkDeviceMemory)CombineVulkanHandle (memoryHigh, memoryLow);
		PFN_vkInvalidateMappedMemoryRanges vkInvalidateMappedMemoryRanges =
			LIME_VK_DEVICE_PROC (vkInvalidateMappedMemoryRanges);
		if (!vkInvalidateMappedMemoryRanges || !memory) return false;

		VkMappedMemoryRange range;
		memset (&range, 0, sizeof (range));
		range.sType = VK_STRUCTURE_TYPE_MAPPED_MEMORY_RANGE;
		range.memory = memory;
		range.offset = (VkDeviceSize)CombineVulkanHandle (offsetHigh, offsetLow);
		range.size = NormalizeVulkanRangeSize (CombineVulkanHandle (sizeHigh, sizeLow));
		VkResult result = vkInvalidateMappedMemoryRanges (device, 1, &range);
		if (result != VK_SUCCESS) {

			lastVKError = "vkInvalidateMappedMemoryRanges failed";
			return false;

		}

		lastVKError.clear ();
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM bool HL_NAME(hl_vk_invalidate_mapped_memory) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh,
		int deviceLow, int memoryHigh, int memoryLow, int offsetHigh, int offsetLow, int sizeHigh, int sizeLow) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkDeviceMemory memory = (VkDeviceMemory)CombineVulkanHandle (memoryHigh, memoryLow);
		PFN_vkInvalidateMappedMemoryRanges vkInvalidateMappedMemoryRanges =
			LIME_VK_DEVICE_PROC (vkInvalidateMappedMemoryRanges);
		if (!vkInvalidateMappedMemoryRanges || !memory) return false;

		VkMappedMemoryRange range;
		memset (&range, 0, sizeof (range));
		range.sType = VK_STRUCTURE_TYPE_MAPPED_MEMORY_RANGE;
		range.memory = memory;
		range.offset = (VkDeviceSize)CombineVulkanHandle (offsetHigh, offsetLow);
		range.size = NormalizeVulkanRangeSize (CombineVulkanHandle (sizeHigh, sizeLow));
		VkResult result = vkInvalidateMappedMemoryRanges (device, 1, &range);
		if (result != VK_SUCCESS) {

			lastVKError = "vkInvalidateMappedMemoryRanges failed";
			return false;

		}

		lastVKError.clear ();
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	value lime_vk_create_buffer (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int sizeHigh, int sizeLow, int usage) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		PFN_vkCreateBuffer vkCreateBuffer = LIME_VK_DEVICE_PROC (vkCreateBuffer);
		if (!vkCreateBuffer) return alloc_null ();

		VkBufferCreateInfo createInfo;
		memset (&createInfo, 0, sizeof (createInfo));
		createInfo.sType = VK_STRUCTURE_TYPE_BUFFER_CREATE_INFO;
		createInfo.size = (VkDeviceSize)CombineVulkanHandle (sizeHigh, sizeLow);
		createInfo.usage = (VkBufferUsageFlags)usage;
		createInfo.sharingMode = VK_SHARING_MODE_EXCLUSIVE;

		VkBuffer buffer = VK_NULL_HANDLE;
		VkResult result = vkCreateBuffer (device, &createInfo, 0, &buffer);
		if (result != VK_SUCCESS) {

			lastVKError = "vkCreateBuffer failed";
			return alloc_null ();

		}

		lastVKError.clear ();
		return CreateVulkanHandleValue ((uint64_t)buffer);
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return alloc_null ();
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM vdynamic* HL_NAME(hl_vk_create_buffer) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow,
		int sizeHigh, int sizeLow, int usage) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		PFN_vkCreateBuffer vkCreateBuffer = LIME_VK_DEVICE_PROC (vkCreateBuffer);
		if (!vkCreateBuffer) return 0;

		VkBufferCreateInfo createInfo;
		memset (&createInfo, 0, sizeof (createInfo));
		createInfo.sType = VK_STRUCTURE_TYPE_BUFFER_CREATE_INFO;
		createInfo.size = (VkDeviceSize)CombineVulkanHandle (sizeHigh, sizeLow);
		createInfo.usage = (VkBufferUsageFlags)usage;
		createInfo.sharingMode = VK_SHARING_MODE_EXCLUSIVE;

		VkBuffer buffer = VK_NULL_HANDLE;
		VkResult result = vkCreateBuffer (device, &createInfo, 0, &buffer);
		if (result != VK_SUCCESS) {

			lastVKError = "vkCreateBuffer failed";
			return 0;

		}

		lastVKError.clear ();
		return HLCreateVulkanHandleValue ((uint64_t)buffer);
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return 0;
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	void lime_vk_destroy_buffer (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int bufferHigh, int bufferLow) {

#ifdef LIME_VULKAN
		if (bufferHigh == 0 && bufferLow == 0) return;
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkBuffer buffer = (VkBuffer)CombineVulkanHandle (bufferHigh, bufferLow);
		PFN_vkDestroyBuffer vkDestroyBuffer = LIME_VK_DEVICE_PROC (vkDestroyBuffer);
		if (vkDestroyBuffer) {

			vkDestroyBuffer (device, buffer, 0);
			lastVKError.clear ();

		}
#else
		lastVKError = "Lime was built without lime-vulkan support";
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM void HL_NAME(hl_vk_destroy_buffer) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow,
		int bufferHigh, int bufferLow) {

#ifdef LIME_VULKAN
		if (bufferHigh == 0 && bufferLow == 0) return;
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkBuffer buffer = (VkBuffer)CombineVulkanHandle (bufferHigh, bufferLow);
		PFN_vkDestroyBuffer vkDestroyBuffer = LIME_VK_DEVICE_PROC (vkDestroyBuffer);
		if (vkDestroyBuffer) {

			vkDestroyBuffer (device, buffer, 0);
			lastVKError.clear ();

		}
#else
		lastVKError = "Lime was built without lime-vulkan support";
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	value lime_vk_get_buffer_memory_requirements (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int bufferHigh,
		int bufferLow) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkBuffer buffer = (VkBuffer)CombineVulkanHandle (bufferHigh, bufferLow);
		PFN_vkGetBufferMemoryRequirements vkGetBufferMemoryRequirements =
			LIME_VK_DEVICE_PROC (vkGetBufferMemoryRequirements);
		if (!vkGetBufferMemoryRequirements || !buffer) return alloc_null ();

		VkMemoryRequirements requirements;
		memset (&requirements, 0, sizeof (requirements));
		vkGetBufferMemoryRequirements (device, buffer, &requirements);
		lastVKError.clear ();
		return CreateVulkanMemoryRequirementsValue (requirements);
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return alloc_null ();
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM vdynamic* HL_NAME(hl_vk_get_buffer_memory_requirements) (HL_CFFIPointer* window, int instanceHigh, int instanceLow,
		int deviceHigh, int deviceLow, int bufferHigh, int bufferLow) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkBuffer buffer = (VkBuffer)CombineVulkanHandle (bufferHigh, bufferLow);
		PFN_vkGetBufferMemoryRequirements vkGetBufferMemoryRequirements =
			LIME_VK_DEVICE_PROC (vkGetBufferMemoryRequirements);
		if (!vkGetBufferMemoryRequirements || !buffer) return 0;

		VkMemoryRequirements requirements;
		memset (&requirements, 0, sizeof (requirements));
		vkGetBufferMemoryRequirements (device, buffer, &requirements);
		lastVKError.clear ();
		return HLCreateVulkanMemoryRequirementsValue (requirements);
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return 0;
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	bool lime_vk_bind_buffer_memory (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int bufferHigh, int bufferLow,
		int memoryHigh, int memoryLow, int offsetHigh, int offsetLow) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkBuffer buffer = (VkBuffer)CombineVulkanHandle (bufferHigh, bufferLow);
		VkDeviceMemory memory = (VkDeviceMemory)CombineVulkanHandle (memoryHigh, memoryLow);
		PFN_vkBindBufferMemory vkBindBufferMemory = LIME_VK_DEVICE_PROC (vkBindBufferMemory);
		if (!vkBindBufferMemory || !buffer || !memory) return false;

		VkResult result = vkBindBufferMemory (device, buffer, memory, (VkDeviceSize)CombineVulkanHandle (offsetHigh, offsetLow));
		if (result != VK_SUCCESS) {

			lastVKError = "vkBindBufferMemory failed";
			return false;

		}

		lastVKError.clear ();
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM bool HL_NAME(hl_vk_bind_buffer_memory) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow,
		int bufferHigh, int bufferLow, int memoryHigh, int memoryLow, int offsetHigh, int offsetLow) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkBuffer buffer = (VkBuffer)CombineVulkanHandle (bufferHigh, bufferLow);
		VkDeviceMemory memory = (VkDeviceMemory)CombineVulkanHandle (memoryHigh, memoryLow);
		PFN_vkBindBufferMemory vkBindBufferMemory = LIME_VK_DEVICE_PROC (vkBindBufferMemory);
		if (!vkBindBufferMemory || !buffer || !memory) return false;

		VkResult result = vkBindBufferMemory (device, buffer, memory, (VkDeviceSize)CombineVulkanHandle (offsetHigh, offsetLow));
		if (result != VK_SUCCESS) {

			lastVKError = "vkBindBufferMemory failed";
			return false;

		}

		lastVKError.clear ();
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	value lime_vk_create_image (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int width, int height, int depth,
		int mipLevels, int arrayLayers, int format, int imageType, int tiling, int usage, int samples) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		PFN_vkCreateImage vkCreateImage = LIME_VK_DEVICE_PROC (vkCreateImage);
		if (!vkCreateImage) return alloc_null ();

		VkImageCreateInfo createInfo;
		memset (&createInfo, 0, sizeof (createInfo));
		createInfo.sType = VK_STRUCTURE_TYPE_IMAGE_CREATE_INFO;
		createInfo.imageType = (VkImageType)imageType;
		createInfo.format = (VkFormat)format;
		createInfo.extent.width = (uint32_t)width;
		createInfo.extent.height = (uint32_t)height;
		createInfo.extent.depth = (uint32_t)depth;
		createInfo.mipLevels = (uint32_t)mipLevels;
		createInfo.arrayLayers = (uint32_t)arrayLayers;
		createInfo.samples = (VkSampleCountFlagBits)samples;
		createInfo.tiling = (VkImageTiling)tiling;
		createInfo.usage = (VkImageUsageFlags)usage;
		createInfo.sharingMode = VK_SHARING_MODE_EXCLUSIVE;
		createInfo.initialLayout = VK_IMAGE_LAYOUT_UNDEFINED;
		if ((VkImageViewType)imageType == VK_IMAGE_VIEW_TYPE_CUBE || arrayLayers == 6) {

			createInfo.flags |= VK_IMAGE_CREATE_CUBE_COMPATIBLE_BIT;

		}

		VkImage image = VK_NULL_HANDLE;
		VkResult result = vkCreateImage (device, &createInfo, 0, &image);
		if (result != VK_SUCCESS) {

			lastVKError = "vkCreateImage failed";
			return alloc_null ();

		}

		lastVKError.clear ();
		return CreateVulkanHandleValue ((uint64_t)image);
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return alloc_null ();
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM vdynamic* HL_NAME(hl_vk_create_image) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow,
		int width, int height, int depth, int mipLevels, int arrayLayers, int format, int imageType, int tiling, int usage, int samples) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		PFN_vkCreateImage vkCreateImage = LIME_VK_DEVICE_PROC (vkCreateImage);
		if (!vkCreateImage) return 0;

		VkImageCreateInfo createInfo;
		memset (&createInfo, 0, sizeof (createInfo));
		createInfo.sType = VK_STRUCTURE_TYPE_IMAGE_CREATE_INFO;
		createInfo.imageType = (VkImageType)imageType;
		createInfo.format = (VkFormat)format;
		createInfo.extent.width = (uint32_t)width;
		createInfo.extent.height = (uint32_t)height;
		createInfo.extent.depth = (uint32_t)depth;
		createInfo.mipLevels = (uint32_t)mipLevels;
		createInfo.arrayLayers = (uint32_t)arrayLayers;
		createInfo.samples = (VkSampleCountFlagBits)samples;
		createInfo.tiling = (VkImageTiling)tiling;
		createInfo.usage = (VkImageUsageFlags)usage;
		createInfo.sharingMode = VK_SHARING_MODE_EXCLUSIVE;
		createInfo.initialLayout = VK_IMAGE_LAYOUT_UNDEFINED;
		if ((VkImageViewType)imageType == VK_IMAGE_VIEW_TYPE_CUBE || arrayLayers == 6) {

			createInfo.flags |= VK_IMAGE_CREATE_CUBE_COMPATIBLE_BIT;

		}

		VkImage image = VK_NULL_HANDLE;
		VkResult result = vkCreateImage (device, &createInfo, 0, &image);
		if (result != VK_SUCCESS) {

			lastVKError = "vkCreateImage failed";
			return 0;

		}

		lastVKError.clear ();
		return HLCreateVulkanHandleValue ((uint64_t)image);
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return 0;
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	void lime_vk_destroy_image (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int imageHigh, int imageLow) {

#ifdef LIME_VULKAN
		if (imageHigh == 0 && imageLow == 0) return;
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkImage image = (VkImage)CombineVulkanHandle (imageHigh, imageLow);
		PFN_vkDestroyImage vkDestroyImage = LIME_VK_DEVICE_PROC (vkDestroyImage);
		if (vkDestroyImage) {

			vkDestroyImage (device, image, 0);
			lastVKError.clear ();

		}
#else
		lastVKError = "Lime was built without lime-vulkan support";
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM void HL_NAME(hl_vk_destroy_image) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow,
		int imageHigh, int imageLow) {

#ifdef LIME_VULKAN
		if (imageHigh == 0 && imageLow == 0) return;
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkImage image = (VkImage)CombineVulkanHandle (imageHigh, imageLow);
		PFN_vkDestroyImage vkDestroyImage = LIME_VK_DEVICE_PROC (vkDestroyImage);
		if (vkDestroyImage) {

			vkDestroyImage (device, image, 0);
			lastVKError.clear ();

		}
#else
		lastVKError = "Lime was built without lime-vulkan support";
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	value lime_vk_get_image_memory_requirements (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int imageHigh,
		int imageLow) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkImage image = (VkImage)CombineVulkanHandle (imageHigh, imageLow);
		PFN_vkGetImageMemoryRequirements vkGetImageMemoryRequirements =
			LIME_VK_DEVICE_PROC (vkGetImageMemoryRequirements);
		if (!vkGetImageMemoryRequirements || !image) return alloc_null ();

		VkMemoryRequirements requirements;
		memset (&requirements, 0, sizeof (requirements));
		vkGetImageMemoryRequirements (device, image, &requirements);
		lastVKError.clear ();
		return CreateVulkanMemoryRequirementsValue (requirements);
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return alloc_null ();
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM vdynamic* HL_NAME(hl_vk_get_image_memory_requirements) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh,
		int deviceLow, int imageHigh, int imageLow) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkImage image = (VkImage)CombineVulkanHandle (imageHigh, imageLow);
		PFN_vkGetImageMemoryRequirements vkGetImageMemoryRequirements =
			LIME_VK_DEVICE_PROC (vkGetImageMemoryRequirements);
		if (!vkGetImageMemoryRequirements || !image) return 0;

		VkMemoryRequirements requirements;
		memset (&requirements, 0, sizeof (requirements));
		vkGetImageMemoryRequirements (device, image, &requirements);
		lastVKError.clear ();
		return HLCreateVulkanMemoryRequirementsValue (requirements);
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return 0;
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	bool lime_vk_bind_image_memory (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int imageHigh, int imageLow,
		int memoryHigh, int memoryLow, int offsetHigh, int offsetLow) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkImage image = (VkImage)CombineVulkanHandle (imageHigh, imageLow);
		VkDeviceMemory memory = (VkDeviceMemory)CombineVulkanHandle (memoryHigh, memoryLow);
		PFN_vkBindImageMemory vkBindImageMemory = LIME_VK_DEVICE_PROC (vkBindImageMemory);
		if (!vkBindImageMemory || !image || !memory) return false;

		VkResult result = vkBindImageMemory (device, image, memory, (VkDeviceSize)CombineVulkanHandle (offsetHigh, offsetLow));
		if (result != VK_SUCCESS) {

			lastVKError = "vkBindImageMemory failed";
			return false;

		}

		lastVKError.clear ();
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM bool HL_NAME(hl_vk_bind_image_memory) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow,
		int imageHigh, int imageLow, int memoryHigh, int memoryLow, int offsetHigh, int offsetLow) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkImage image = (VkImage)CombineVulkanHandle (imageHigh, imageLow);
		VkDeviceMemory memory = (VkDeviceMemory)CombineVulkanHandle (memoryHigh, memoryLow);
		PFN_vkBindImageMemory vkBindImageMemory = LIME_VK_DEVICE_PROC (vkBindImageMemory);
		if (!vkBindImageMemory || !image || !memory) return false;

		VkResult result = vkBindImageMemory (device, image, memory, (VkDeviceSize)CombineVulkanHandle (offsetHigh, offsetLow));
		if (result != VK_SUCCESS) {

			lastVKError = "vkBindImageMemory failed";
			return false;

		}

		lastVKError.clear ();
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	value lime_vk_create_swapchain (value window, int instanceHigh, int instanceLow, int physicalDeviceHigh, int physicalDeviceLow, int deviceHigh,
		int deviceLow, int surfaceHigh, int surfaceLow, int queueFamilyIndex, int width, int height, int presentMode, int oldSwapchainHigh,
		int oldSwapchainLow) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkPhysicalDevice physicalDevice = (VkPhysicalDevice)(uintptr_t)CombineVulkanHandle (physicalDeviceHigh, physicalDeviceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkSurfaceKHR surface = UInt64ToVulkanSurface (CombineVulkanHandle (surfaceHigh, surfaceLow));
		VkSwapchainKHR oldSwapchain = (VkSwapchainKHR)CombineVulkanHandle (oldSwapchainHigh, oldSwapchainLow);
		ManagedVulkanSwapchain swapchain;

		if (!CreateManagedVulkanSwapchain (targetWindow, instance, physicalDevice, device, surface, (uint32_t)queueFamilyIndex, width, height,
			(VkPresentModeKHR)presentMode, oldSwapchain, &swapchain)) {

			return alloc_null ();

		}

		return CreateVulkanSwapchainValue (swapchain);
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return alloc_null ();
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM vdynamic* HL_NAME(hl_vk_create_swapchain) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int physicalDeviceHigh,
		int physicalDeviceLow, int deviceHigh, int deviceLow, int surfaceHigh, int surfaceLow, int queueFamilyIndex, int width, int height,
		int presentMode, int oldSwapchainHigh, int oldSwapchainLow) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkPhysicalDevice physicalDevice = (VkPhysicalDevice)(uintptr_t)CombineVulkanHandle (physicalDeviceHigh, physicalDeviceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkSurfaceKHR surface = UInt64ToVulkanSurface (CombineVulkanHandle (surfaceHigh, surfaceLow));
		VkSwapchainKHR oldSwapchain = (VkSwapchainKHR)CombineVulkanHandle (oldSwapchainHigh, oldSwapchainLow);
		ManagedVulkanSwapchain swapchain;

		if (!CreateManagedVulkanSwapchain (targetWindow, instance, physicalDevice, device, surface, (uint32_t)queueFamilyIndex, width, height,
			(VkPresentModeKHR)presentMode, oldSwapchain, &swapchain)) {

			return 0;

		}

		return HLCreateVulkanSwapchainValue (swapchain);
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return 0;
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	void lime_vk_destroy_swapchain (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int swapchainHigh, int swapchainLow) {

#ifdef LIME_VULKAN
		if (swapchainHigh == 0 && swapchainLow == 0) return;
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkSwapchainKHR swapchain = (VkSwapchainKHR)CombineVulkanHandle (swapchainHigh, swapchainLow);
		PFN_vkDestroySwapchainKHR vkDestroySwapchainKHR = LIME_VK_DEVICE_PROC (vkDestroySwapchainKHR);
		if (vkDestroySwapchainKHR) {

			managedVulkanSwapchainModes.erase ((uint64_t)swapchain);
			vkDestroySwapchainKHR (device, swapchain, 0);
			lastVKError.clear ();

		}
#else
		lastVKError = "Lime was built without lime-vulkan support";
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM void HL_NAME(hl_vk_destroy_swapchain) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow,
		int swapchainHigh, int swapchainLow) {

#ifdef LIME_VULKAN
		if (swapchainHigh == 0 && swapchainLow == 0) return;
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkSwapchainKHR swapchain = (VkSwapchainKHR)CombineVulkanHandle (swapchainHigh, swapchainLow);
		PFN_vkDestroySwapchainKHR vkDestroySwapchainKHR = LIME_VK_DEVICE_PROC (vkDestroySwapchainKHR);
		if (vkDestroySwapchainKHR) {

			managedVulkanSwapchainModes.erase ((uint64_t)swapchain);
			vkDestroySwapchainKHR (device, swapchain, 0);
			lastVKError.clear ();

		}
#else
		lastVKError = "Lime was built without lime-vulkan support";
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	value lime_vk_get_swapchain_images (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int swapchainHigh,
		int swapchainLow) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkSwapchainKHR swapchain = (VkSwapchainKHR)CombineVulkanHandle (swapchainHigh, swapchainLow);
		PFN_vkGetSwapchainImagesKHR vkGetSwapchainImagesKHR = LIME_VK_DEVICE_PROC (vkGetSwapchainImagesKHR);
		if (!vkGetSwapchainImagesKHR || !swapchain) return alloc_null ();

		uint32_t imageCount = 0;
		VkResult result = vkGetSwapchainImagesKHR (device, swapchain, &imageCount, 0);
		if (result != VK_SUCCESS) {

			lastVKError = "Failed to query Vulkan swapchain image count";
			return alloc_null ();

		}

		value images = alloc_array (imageCount);
		if (imageCount == 0) {

			lastVKError.clear ();
			return images;

		}

		std::vector<VkImage> swapchainImages (imageCount);
		result = vkGetSwapchainImagesKHR (device, swapchain, &imageCount, swapchainImages.data ());
		if (result != VK_SUCCESS) {

			lastVKError = "vkGetSwapchainImagesKHR failed";
			return alloc_null ();

		}

		for (uint32_t i = 0; i < imageCount; ++i) {

			val_array_set_i (images, i, CreateVulkanHandleValue ((uint64_t)swapchainImages[i]));

		}

		lastVKError.clear ();
		return images;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return alloc_array (0);
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM hl_varray* HL_NAME(hl_vk_get_swapchain_images) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow,
		int swapchainHigh, int swapchainLow) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkSwapchainKHR swapchain = (VkSwapchainKHR)CombineVulkanHandle (swapchainHigh, swapchainLow);
		PFN_vkGetSwapchainImagesKHR vkGetSwapchainImagesKHR = LIME_VK_DEVICE_PROC (vkGetSwapchainImagesKHR);
		if (!vkGetSwapchainImagesKHR || !swapchain) return 0;

		uint32_t imageCount = 0;
		VkResult result = vkGetSwapchainImagesKHR (device, swapchain, &imageCount, 0);
		if (result != VK_SUCCESS) {

			lastVKError = "Failed to query Vulkan swapchain image count";
			return 0;

		}

		hl_varray* images = (hl_varray*)hl_alloc_array (&hlt_dynobj, imageCount);
		if (imageCount == 0) {

			lastVKError.clear ();
			return images;

		}

		std::vector<VkImage> swapchainImages (imageCount);
		result = vkGetSwapchainImagesKHR (device, swapchain, &imageCount, swapchainImages.data ());
		if (result != VK_SUCCESS) {

			lastVKError = "vkGetSwapchainImagesKHR failed";
			return 0;

		}

		vdynamic** imageData = hl_aptr (images, vdynamic*);
		for (uint32_t i = 0; i < imageCount; ++i) {

			*imageData++ = HLCreateVulkanHandleValue ((uint64_t)swapchainImages[i]);

		}

		lastVKError.clear ();
		return images;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return (hl_varray*)hl_alloc_array (&hlt_dynobj, 0);
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	value lime_vk_acquire_next_image (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int swapchainHigh,
		int swapchainLow, int timeoutHigh, int timeoutLow, int semaphoreHigh, int semaphoreLow, int fenceHigh, int fenceLow) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkSwapchainKHR swapchain = (VkSwapchainKHR)CombineVulkanHandle (swapchainHigh, swapchainLow);
		uint64_t timeout = CombineVulkanHandle (timeoutHigh, timeoutLow);
		VkSemaphore semaphore = (VkSemaphore)CombineVulkanHandle (semaphoreHigh, semaphoreLow);
		VkFence fence = (VkFence)CombineVulkanHandle (fenceHigh, fenceLow);
		if (!semaphore && !fence) {

			lastVKError = "Vulkan image acquisition requires a semaphore or fence";
			return CreateVulkanAcquireValue (VK_ERROR_INITIALIZATION_FAILED, -1);

		}

		PFN_vkAcquireNextImageKHR vkAcquireNextImageKHR = LIME_VK_DEVICE_PROC (vkAcquireNextImageKHR);
		if (!vkAcquireNextImageKHR || !swapchain) return CreateVulkanAcquireValue (VK_ERROR_INITIALIZATION_FAILED, -1);

		uint32_t imageIndex = 0;
		if (targetWindow) targetWindow->EnterVulkanSwap ();
		VkResult result = vkAcquireNextImageKHR (device, swapchain, timeout, semaphore, fence, &imageIndex);
		if (targetWindow) targetWindow->ExitVulkanSwap ();
		if (result == VK_SUCCESS || result == VK_SUBOPTIMAL_KHR) {

			lastVKError.clear ();
			return CreateVulkanAcquireValue (result, (int)imageIndex);

		}

		lastVKError = "vkAcquireNextImageKHR failed";
		return CreateVulkanAcquireValue (result, -1);
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return alloc_null ();
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM vdynamic* HL_NAME(hl_vk_acquire_next_image) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow,
		int swapchainHigh, int swapchainLow, int timeoutHigh, int timeoutLow, int semaphoreHigh, int semaphoreLow, int fenceHigh, int fenceLow) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkSwapchainKHR swapchain = (VkSwapchainKHR)CombineVulkanHandle (swapchainHigh, swapchainLow);
		uint64_t timeout = CombineVulkanHandle (timeoutHigh, timeoutLow);
		VkSemaphore semaphore = (VkSemaphore)CombineVulkanHandle (semaphoreHigh, semaphoreLow);
		VkFence fence = (VkFence)CombineVulkanHandle (fenceHigh, fenceLow);
		if (!semaphore && !fence) {

			lastVKError = "Vulkan image acquisition requires a semaphore or fence";
			return HLCreateVulkanAcquireValue (VK_ERROR_INITIALIZATION_FAILED, -1);

		}

		PFN_vkAcquireNextImageKHR vkAcquireNextImageKHR = LIME_VK_DEVICE_PROC (vkAcquireNextImageKHR);
		if (!vkAcquireNextImageKHR || !swapchain) return HLCreateVulkanAcquireValue (VK_ERROR_INITIALIZATION_FAILED, -1);

		uint32_t imageIndex = 0;
		if (targetWindow) targetWindow->EnterVulkanSwap ();
		VkResult result = vkAcquireNextImageKHR (device, swapchain, timeout, semaphore, fence, &imageIndex);
		if (targetWindow) targetWindow->ExitVulkanSwap ();
		if (result == VK_SUCCESS || result == VK_SUBOPTIMAL_KHR) {

			lastVKError.clear ();
			return HLCreateVulkanAcquireValue (result, (int)imageIndex);

		}

		lastVKError = "vkAcquireNextImageKHR failed";
		return HLCreateVulkanAcquireValue (result, -1);
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return 0;
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	int lime_vk_queue_present (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int queueHigh, int queueLow,
		int swapchainHigh, int swapchainLow, int imageIndex, int waitSemaphoreHigh, int waitSemaphoreLow) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkQueue queue = (VkQueue)(uintptr_t)CombineVulkanHandle (queueHigh, queueLow);
		VkSwapchainKHR swapchain = (VkSwapchainKHR)CombineVulkanHandle (swapchainHigh, swapchainLow);
		VkSemaphore waitSemaphore = (VkSemaphore)CombineVulkanHandle (waitSemaphoreHigh, waitSemaphoreLow);
		PFN_vkQueuePresentKHR vkQueuePresentKHR = LIME_VK_DEVICE_PROC (vkQueuePresentKHR);
		if (!vkQueuePresentKHR || !queue || !swapchain) return VK_ERROR_INITIALIZATION_FAILED;

		VkPresentInfoKHR presentInfo;
		memset (&presentInfo, 0, sizeof (presentInfo));
		presentInfo.sType = VK_STRUCTURE_TYPE_PRESENT_INFO_KHR;
		presentInfo.waitSemaphoreCount = waitSemaphore ? 1 : 0;
		presentInfo.pWaitSemaphores = waitSemaphore ? &waitSemaphore : 0;
		presentInfo.swapchainCount = 1;
		presentInfo.pSwapchains = &swapchain;
		uint32_t swapchainImageIndex = (uint32_t)imageIndex;
		presentInfo.pImageIndices = &swapchainImageIndex;

		if (targetWindow) targetWindow->EnterVulkanSwap ();
		VkResult result = vkQueuePresentKHR (queue, &presentInfo);
		if (targetWindow) targetWindow->ExitVulkanSwap ();
		if (result == VK_SUCCESS || result == VK_SUBOPTIMAL_KHR) {

			// A swap for the frame loop, which waits for the next frame as it does after a swap otherwise
			std::map<uint64_t, VkPresentModeKHR>::iterator mode = managedVulkanSwapchainModes.find ((uint64_t)swapchain);
			bool paced = mode == managedVulkanSwapchainModes.end () || mode->second == VK_PRESENT_MODE_FIFO_KHR || mode->second == VK_PRESENT_MODE_FIFO_RELAXED_KHR;
			if (targetWindow) targetWindow->NoteVulkanPresent (paced);
			// The application's own frames, which readPixels can't read, are on the window now
			if (targetWindow) targetWindow->presentingVulkanRenderer = 0;
			lastVKError.clear ();

		} else {

			lastVKError = "vkQueuePresentKHR failed";

		}

		return (int)result;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return -3;
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM int HL_NAME(hl_vk_queue_present) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int queueHigh,
		int queueLow, int swapchainHigh, int swapchainLow, int imageIndex, int waitSemaphoreHigh, int waitSemaphoreLow) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkQueue queue = (VkQueue)(uintptr_t)CombineVulkanHandle (queueHigh, queueLow);
		VkSwapchainKHR swapchain = (VkSwapchainKHR)CombineVulkanHandle (swapchainHigh, swapchainLow);
		VkSemaphore waitSemaphore = (VkSemaphore)CombineVulkanHandle (waitSemaphoreHigh, waitSemaphoreLow);
		PFN_vkQueuePresentKHR vkQueuePresentKHR = LIME_VK_DEVICE_PROC (vkQueuePresentKHR);
		if (!vkQueuePresentKHR || !queue || !swapchain) return VK_ERROR_INITIALIZATION_FAILED;

		VkPresentInfoKHR presentInfo;
		memset (&presentInfo, 0, sizeof (presentInfo));
		presentInfo.sType = VK_STRUCTURE_TYPE_PRESENT_INFO_KHR;
		presentInfo.waitSemaphoreCount = waitSemaphore ? 1 : 0;
		presentInfo.pWaitSemaphores = waitSemaphore ? &waitSemaphore : 0;
		presentInfo.swapchainCount = 1;
		presentInfo.pSwapchains = &swapchain;
		uint32_t swapchainImageIndex = (uint32_t)imageIndex;
		presentInfo.pImageIndices = &swapchainImageIndex;

		if (targetWindow) targetWindow->EnterVulkanSwap ();
		VkResult result = vkQueuePresentKHR (queue, &presentInfo);
		if (targetWindow) targetWindow->ExitVulkanSwap ();
		if (result == VK_SUCCESS || result == VK_SUBOPTIMAL_KHR) {

			// A swap for the frame loop, which waits for the next frame as it does after a swap otherwise
			std::map<uint64_t, VkPresentModeKHR>::iterator mode = managedVulkanSwapchainModes.find ((uint64_t)swapchain);
			bool paced = mode == managedVulkanSwapchainModes.end () || mode->second == VK_PRESENT_MODE_FIFO_KHR || mode->second == VK_PRESENT_MODE_FIFO_RELAXED_KHR;
			if (targetWindow) targetWindow->NoteVulkanPresent (paced);
			// The application's own frames, which readPixels can't read, are on the window now
			if (targetWindow) targetWindow->presentingVulkanRenderer = 0;
			lastVKError.clear ();

		} else {

			lastVKError = "vkQueuePresentKHR failed";

		}

		return (int)result;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return -3;
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	value lime_vk_create_image_view (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int imageHigh, int imageLow,
		int format, int aspectMask, int viewType) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkImage image = (VkImage)CombineVulkanHandle (imageHigh, imageLow);
		if (!image || format == VK_FORMAT_UNDEFINED) {

			lastVKError = "Missing Vulkan image or image view format";
			return alloc_null ();

		}

		PFN_vkCreateImageView vkCreateImageView = LIME_VK_DEVICE_PROC (vkCreateImageView);
		if (!vkCreateImageView) return alloc_null ();

		VkImageViewCreateInfo createInfo;
		memset (&createInfo, 0, sizeof (createInfo));
		createInfo.sType = VK_STRUCTURE_TYPE_IMAGE_VIEW_CREATE_INFO;
		createInfo.image = image;
		createInfo.viewType = (VkImageViewType)viewType;
		createInfo.format = (VkFormat)format;
		createInfo.subresourceRange.aspectMask = (VkImageAspectFlags)aspectMask;
		createInfo.subresourceRange.baseMipLevel = 0;
		createInfo.subresourceRange.levelCount = 1;
		createInfo.subresourceRange.baseArrayLayer = 0;
		createInfo.subresourceRange.layerCount = 1;

		VkImageView imageView = VK_NULL_HANDLE;
		VkResult result = vkCreateImageView (device, &createInfo, 0, &imageView);
		if (result != VK_SUCCESS) {

			lastVKError = "vkCreateImageView failed";
			return alloc_null ();

		}

		lastVKError.clear ();
		return CreateVulkanHandleValue ((uint64_t)imageView);
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return alloc_null ();
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM vdynamic* HL_NAME(hl_vk_create_image_view) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow,
		int imageHigh, int imageLow, int format, int aspectMask, int viewType) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkImage image = (VkImage)CombineVulkanHandle (imageHigh, imageLow);
		if (!image || format == VK_FORMAT_UNDEFINED) {

			lastVKError = "Missing Vulkan image or image view format";
			return 0;

		}

		PFN_vkCreateImageView vkCreateImageView = LIME_VK_DEVICE_PROC (vkCreateImageView);
		if (!vkCreateImageView) return 0;

		VkImageViewCreateInfo createInfo;
		memset (&createInfo, 0, sizeof (createInfo));
		createInfo.sType = VK_STRUCTURE_TYPE_IMAGE_VIEW_CREATE_INFO;
		createInfo.image = image;
		createInfo.viewType = (VkImageViewType)viewType;
		createInfo.format = (VkFormat)format;
		createInfo.subresourceRange.aspectMask = (VkImageAspectFlags)aspectMask;
		createInfo.subresourceRange.baseMipLevel = 0;
		createInfo.subresourceRange.levelCount = 1;
		createInfo.subresourceRange.baseArrayLayer = 0;
		createInfo.subresourceRange.layerCount = 1;

		VkImageView imageView = VK_NULL_HANDLE;
		VkResult result = vkCreateImageView (device, &createInfo, 0, &imageView);
		if (result != VK_SUCCESS) {

			lastVKError = "vkCreateImageView failed";
			return 0;

		}

		lastVKError.clear ();
		return HLCreateVulkanHandleValue ((uint64_t)imageView);
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return 0;
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	void lime_vk_destroy_image_view (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int imageViewHigh,
		int imageViewLow) {

#ifdef LIME_VULKAN
		if (imageViewHigh == 0 && imageViewLow == 0) return;
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkImageView imageView = (VkImageView)CombineVulkanHandle (imageViewHigh, imageViewLow);
		PFN_vkDestroyImageView vkDestroyImageView = LIME_VK_DEVICE_PROC (vkDestroyImageView);
		if (vkDestroyImageView) {

			vkDestroyImageView (device, imageView, 0);
			lastVKError.clear ();

		}
#else
		lastVKError = "Lime was built without lime-vulkan support";
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM void HL_NAME(hl_vk_destroy_image_view) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow,
		int imageViewHigh, int imageViewLow) {

#ifdef LIME_VULKAN
		if (imageViewHigh == 0 && imageViewLow == 0) return;
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkImageView imageView = (VkImageView)CombineVulkanHandle (imageViewHigh, imageViewLow);
		PFN_vkDestroyImageView vkDestroyImageView = LIME_VK_DEVICE_PROC (vkDestroyImageView);
		if (vkDestroyImageView) {

			vkDestroyImageView (device, imageView, 0);
			lastVKError.clear ();

		}
#else
		lastVKError = "Lime was built without lime-vulkan support";
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	value lime_vk_create_image_view_ex (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int imageHigh, int imageLow,
		int format, int aspectMask, int viewType, int baseMipLevel, int levelCount, int baseArrayLayer, int layerCount) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkImage image = (VkImage)CombineVulkanHandle (imageHigh, imageLow);
		if (!image || format == VK_FORMAT_UNDEFINED) {

			lastVKError = "Missing Vulkan image or image view format";
			return alloc_null ();

		}

		PFN_vkCreateImageView vkCreateImageView = LIME_VK_DEVICE_PROC (vkCreateImageView);
		if (!vkCreateImageView) return alloc_null ();

		VkImageViewCreateInfo createInfo;
		memset (&createInfo, 0, sizeof (createInfo));
		createInfo.sType = VK_STRUCTURE_TYPE_IMAGE_VIEW_CREATE_INFO;
		createInfo.image = image;
		createInfo.viewType = (VkImageViewType)viewType;
		createInfo.format = (VkFormat)format;
		createInfo.subresourceRange.aspectMask = (VkImageAspectFlags)aspectMask;
		createInfo.subresourceRange.baseMipLevel = (uint32_t)baseMipLevel;
		createInfo.subresourceRange.levelCount = (uint32_t)levelCount;
		createInfo.subresourceRange.baseArrayLayer = (uint32_t)baseArrayLayer;
		createInfo.subresourceRange.layerCount = (uint32_t)layerCount;

		VkImageView imageView = VK_NULL_HANDLE;
		VkResult result = vkCreateImageView (device, &createInfo, 0, &imageView);
		if (result != VK_SUCCESS) {

			lastVKError = "vkCreateImageView failed";
			return alloc_null ();

		}

		lastVKError.clear ();
		return CreateVulkanHandleValue ((uint64_t)imageView);
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return alloc_null ();
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM vdynamic* HL_NAME(hl_vk_create_image_view_ex) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh,
		int deviceLow, int imageHigh, int imageLow, int format, int aspectMask, int viewType, int baseMipLevel, int levelCount,
		int baseArrayLayer, int layerCount) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkImage image = (VkImage)CombineVulkanHandle (imageHigh, imageLow);
		if (!image || format == VK_FORMAT_UNDEFINED) {

			lastVKError = "Missing Vulkan image or image view format";
			return 0;

		}

		PFN_vkCreateImageView vkCreateImageView = LIME_VK_DEVICE_PROC (vkCreateImageView);
		if (!vkCreateImageView) return 0;

		VkImageViewCreateInfo createInfo;
		memset (&createInfo, 0, sizeof (createInfo));
		createInfo.sType = VK_STRUCTURE_TYPE_IMAGE_VIEW_CREATE_INFO;
		createInfo.image = image;
		createInfo.viewType = (VkImageViewType)viewType;
		createInfo.format = (VkFormat)format;
		createInfo.subresourceRange.aspectMask = (VkImageAspectFlags)aspectMask;
		createInfo.subresourceRange.baseMipLevel = (uint32_t)baseMipLevel;
		createInfo.subresourceRange.levelCount = (uint32_t)levelCount;
		createInfo.subresourceRange.baseArrayLayer = (uint32_t)baseArrayLayer;
		createInfo.subresourceRange.layerCount = (uint32_t)layerCount;

		VkImageView imageView = VK_NULL_HANDLE;
		VkResult result = vkCreateImageView (device, &createInfo, 0, &imageView);
		if (result != VK_SUCCESS) {

			lastVKError = "vkCreateImageView failed";
			return 0;

		}

		lastVKError.clear ();
		return HLCreateVulkanHandleValue ((uint64_t)imageView);
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return 0;
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	value lime_vk_create_render_pass (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, value state) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		PFN_vkCreateRenderPass vkCreateRenderPass = LIME_VK_DEVICE_PROC (vkCreateRenderPass);
		if (!vkCreateRenderPass) return alloc_null ();
		std::vector<int> packed = GetVulkanIntVector (state);
		if (packed.size () < 16) return alloc_null ();

		int colorFormat = packed[0];
		int depthStencilFormat = packed[1];
		int samples = packed[2];
		int colorLoadOp = packed[3];
		int colorStoreOp = packed[4];
		int colorInitialLayout = packed[5];
		int colorFinalLayout = packed[6];
		int depthInitialLayout = packed[7];
		int depthFinalLayout = packed[8];
		int depthLoadOp = packed[9];
		int depthStoreOp = packed[10];
		int resolveFormat = packed[11];
		int resolveLoadOp = packed[12];
		int resolveStoreOp = packed[13];
		int resolveInitialLayout = packed[14];
		int resolveFinalLayout = packed[15];

		std::vector<VkAttachmentDescription> attachments;
		VkAttachmentDescription colorAttachment;
		memset (&colorAttachment, 0, sizeof (colorAttachment));
		colorAttachment.format = (VkFormat)colorFormat;
		colorAttachment.samples = (VkSampleCountFlagBits)samples;
		colorAttachment.loadOp = (VkAttachmentLoadOp)colorLoadOp;
		colorAttachment.storeOp = (VkAttachmentStoreOp)colorStoreOp;
		colorAttachment.stencilLoadOp = VK_ATTACHMENT_LOAD_OP_DONT_CARE;
		colorAttachment.stencilStoreOp = VK_ATTACHMENT_STORE_OP_DONT_CARE;
		colorAttachment.initialLayout = (VkImageLayout)colorInitialLayout;
		colorAttachment.finalLayout = (VkImageLayout)colorFinalLayout;
		attachments.push_back (colorAttachment);

		VkAttachmentReference colorReference;
		memset (&colorReference, 0, sizeof (colorReference));
		colorReference.attachment = 0;
		colorReference.layout = VK_IMAGE_LAYOUT_COLOR_ATTACHMENT_OPTIMAL;

		VkAttachmentReference depthReference;
		memset (&depthReference, 0, sizeof (depthReference));
		bool hasDepth = depthStencilFormat != VK_FORMAT_UNDEFINED;
		bool hasResolve = resolveFormat != VK_FORMAT_UNDEFINED;
		if (hasDepth) {

			VkAttachmentDescription depthAttachment;
			memset (&depthAttachment, 0, sizeof (depthAttachment));
			depthAttachment.format = (VkFormat)depthStencilFormat;
			depthAttachment.samples = (VkSampleCountFlagBits)samples;
			depthAttachment.loadOp = (VkAttachmentLoadOp)depthLoadOp;
			depthAttachment.storeOp = (VkAttachmentStoreOp)depthStoreOp;
			depthAttachment.stencilLoadOp = (VkAttachmentLoadOp)depthLoadOp;
			depthAttachment.stencilStoreOp = (VkAttachmentStoreOp)depthStoreOp;
			depthAttachment.initialLayout = (VkImageLayout)depthInitialLayout;
			depthAttachment.finalLayout = (VkImageLayout)depthFinalLayout;
			attachments.push_back (depthAttachment);
			depthReference.attachment = 1;
			depthReference.layout = VK_IMAGE_LAYOUT_DEPTH_STENCIL_ATTACHMENT_OPTIMAL;

		}

		VkAttachmentReference resolveReference;
		memset (&resolveReference, 0, sizeof (resolveReference));
		if (hasResolve) {

			VkAttachmentDescription resolveAttachment;
			memset (&resolveAttachment, 0, sizeof (resolveAttachment));
			resolveAttachment.format = (VkFormat)resolveFormat;
			resolveAttachment.samples = VK_SAMPLE_COUNT_1_BIT;
			resolveAttachment.loadOp = (VkAttachmentLoadOp)resolveLoadOp;
			resolveAttachment.storeOp = (VkAttachmentStoreOp)resolveStoreOp;
			resolveAttachment.stencilLoadOp = VK_ATTACHMENT_LOAD_OP_DONT_CARE;
			resolveAttachment.stencilStoreOp = VK_ATTACHMENT_STORE_OP_DONT_CARE;
			resolveAttachment.initialLayout = (VkImageLayout)resolveInitialLayout;
			resolveAttachment.finalLayout = (VkImageLayout)resolveFinalLayout;
			attachments.push_back (resolveAttachment);
			resolveReference.attachment = (uint32_t)(attachments.size () - 1);
			resolveReference.layout = VK_IMAGE_LAYOUT_COLOR_ATTACHMENT_OPTIMAL;

		}

		VkSubpassDescription subpass;
		memset (&subpass, 0, sizeof (subpass));
		subpass.pipelineBindPoint = VK_PIPELINE_BIND_POINT_GRAPHICS;
		subpass.colorAttachmentCount = 1;
		subpass.pColorAttachments = &colorReference;
		subpass.pResolveAttachments = hasResolve ? &resolveReference : 0;
		subpass.pDepthStencilAttachment = hasDepth ? &depthReference : 0;

		VkSubpassDependency dependency;
		memset (&dependency, 0, sizeof (dependency));
		dependency.srcSubpass = VK_SUBPASS_EXTERNAL;
		dependency.dstSubpass = 0;
		dependency.srcStageMask = VK_PIPELINE_STAGE_COLOR_ATTACHMENT_OUTPUT_BIT | VK_PIPELINE_STAGE_EARLY_FRAGMENT_TESTS_BIT;
		dependency.dstStageMask = VK_PIPELINE_STAGE_COLOR_ATTACHMENT_OUTPUT_BIT | VK_PIPELINE_STAGE_EARLY_FRAGMENT_TESTS_BIT;
		dependency.dstAccessMask = VK_ACCESS_COLOR_ATTACHMENT_WRITE_BIT | VK_ACCESS_DEPTH_STENCIL_ATTACHMENT_WRITE_BIT;

		VkRenderPassCreateInfo createInfo;
		memset (&createInfo, 0, sizeof (createInfo));
		createInfo.sType = VK_STRUCTURE_TYPE_RENDER_PASS_CREATE_INFO;
		createInfo.attachmentCount = (uint32_t)attachments.size ();
		createInfo.pAttachments = attachments.data ();
		createInfo.subpassCount = 1;
		createInfo.pSubpasses = &subpass;
		createInfo.dependencyCount = 1;
		createInfo.pDependencies = &dependency;

		VkRenderPass renderPass = VK_NULL_HANDLE;
		VkResult result = vkCreateRenderPass (device, &createInfo, 0, &renderPass);
		if (result != VK_SUCCESS) {

			lastVKError = "vkCreateRenderPass failed";
			return alloc_null ();

		}

		lastVKError.clear ();
		return CreateVulkanHandleValue ((uint64_t)renderPass);
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return alloc_null ();
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM vdynamic* HL_NAME(hl_vk_create_render_pass) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh,
		int deviceLow, hl_varray* state) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		PFN_vkCreateRenderPass vkCreateRenderPass = LIME_VK_DEVICE_PROC (vkCreateRenderPass);
		if (!vkCreateRenderPass) return 0;
		std::vector<int> packed = GetHLVulkanIntVector (state);
		if (packed.size () < 16) return 0;

		int colorFormat = packed[0];
		int depthStencilFormat = packed[1];
		int samples = packed[2];
		int colorLoadOp = packed[3];
		int colorStoreOp = packed[4];
		int colorInitialLayout = packed[5];
		int colorFinalLayout = packed[6];
		int depthInitialLayout = packed[7];
		int depthFinalLayout = packed[8];
		int depthLoadOp = packed[9];
		int depthStoreOp = packed[10];
		int resolveFormat = packed[11];
		int resolveLoadOp = packed[12];
		int resolveStoreOp = packed[13];
		int resolveInitialLayout = packed[14];
		int resolveFinalLayout = packed[15];

		std::vector<VkAttachmentDescription> attachments;
		VkAttachmentDescription colorAttachment;
		memset (&colorAttachment, 0, sizeof (colorAttachment));
		colorAttachment.format = (VkFormat)colorFormat;
		colorAttachment.samples = (VkSampleCountFlagBits)samples;
		colorAttachment.loadOp = (VkAttachmentLoadOp)colorLoadOp;
		colorAttachment.storeOp = (VkAttachmentStoreOp)colorStoreOp;
		colorAttachment.stencilLoadOp = VK_ATTACHMENT_LOAD_OP_DONT_CARE;
		colorAttachment.stencilStoreOp = VK_ATTACHMENT_STORE_OP_DONT_CARE;
		colorAttachment.initialLayout = (VkImageLayout)colorInitialLayout;
		colorAttachment.finalLayout = (VkImageLayout)colorFinalLayout;
		attachments.push_back (colorAttachment);

		VkAttachmentReference colorReference;
		memset (&colorReference, 0, sizeof (colorReference));
		colorReference.attachment = 0;
		colorReference.layout = VK_IMAGE_LAYOUT_COLOR_ATTACHMENT_OPTIMAL;

		VkAttachmentReference depthReference;
		memset (&depthReference, 0, sizeof (depthReference));
		bool hasDepth = depthStencilFormat != VK_FORMAT_UNDEFINED;
		bool hasResolve = resolveFormat != VK_FORMAT_UNDEFINED;
		if (hasDepth) {

			VkAttachmentDescription depthAttachment;
			memset (&depthAttachment, 0, sizeof (depthAttachment));
			depthAttachment.format = (VkFormat)depthStencilFormat;
			depthAttachment.samples = (VkSampleCountFlagBits)samples;
			depthAttachment.loadOp = (VkAttachmentLoadOp)depthLoadOp;
			depthAttachment.storeOp = (VkAttachmentStoreOp)depthStoreOp;
			depthAttachment.stencilLoadOp = (VkAttachmentLoadOp)depthLoadOp;
			depthAttachment.stencilStoreOp = (VkAttachmentStoreOp)depthStoreOp;
			depthAttachment.initialLayout = (VkImageLayout)depthInitialLayout;
			depthAttachment.finalLayout = (VkImageLayout)depthFinalLayout;
			attachments.push_back (depthAttachment);
			depthReference.attachment = 1;
			depthReference.layout = VK_IMAGE_LAYOUT_DEPTH_STENCIL_ATTACHMENT_OPTIMAL;

		}

		VkAttachmentReference resolveReference;
		memset (&resolveReference, 0, sizeof (resolveReference));
		if (hasResolve) {

			VkAttachmentDescription resolveAttachment;
			memset (&resolveAttachment, 0, sizeof (resolveAttachment));
			resolveAttachment.format = (VkFormat)resolveFormat;
			resolveAttachment.samples = VK_SAMPLE_COUNT_1_BIT;
			resolveAttachment.loadOp = (VkAttachmentLoadOp)resolveLoadOp;
			resolveAttachment.storeOp = (VkAttachmentStoreOp)resolveStoreOp;
			resolveAttachment.stencilLoadOp = VK_ATTACHMENT_LOAD_OP_DONT_CARE;
			resolveAttachment.stencilStoreOp = VK_ATTACHMENT_STORE_OP_DONT_CARE;
			resolveAttachment.initialLayout = (VkImageLayout)resolveInitialLayout;
			resolveAttachment.finalLayout = (VkImageLayout)resolveFinalLayout;
			attachments.push_back (resolveAttachment);
			resolveReference.attachment = (uint32_t)(attachments.size () - 1);
			resolveReference.layout = VK_IMAGE_LAYOUT_COLOR_ATTACHMENT_OPTIMAL;

		}

		VkSubpassDescription subpass;
		memset (&subpass, 0, sizeof (subpass));
		subpass.pipelineBindPoint = VK_PIPELINE_BIND_POINT_GRAPHICS;
		subpass.colorAttachmentCount = 1;
		subpass.pColorAttachments = &colorReference;
		subpass.pResolveAttachments = hasResolve ? &resolveReference : 0;
		subpass.pDepthStencilAttachment = hasDepth ? &depthReference : 0;

		VkSubpassDependency dependency;
		memset (&dependency, 0, sizeof (dependency));
		dependency.srcSubpass = VK_SUBPASS_EXTERNAL;
		dependency.dstSubpass = 0;
		dependency.srcStageMask = VK_PIPELINE_STAGE_COLOR_ATTACHMENT_OUTPUT_BIT | VK_PIPELINE_STAGE_EARLY_FRAGMENT_TESTS_BIT;
		dependency.dstStageMask = VK_PIPELINE_STAGE_COLOR_ATTACHMENT_OUTPUT_BIT | VK_PIPELINE_STAGE_EARLY_FRAGMENT_TESTS_BIT;
		dependency.dstAccessMask = VK_ACCESS_COLOR_ATTACHMENT_WRITE_BIT | VK_ACCESS_DEPTH_STENCIL_ATTACHMENT_WRITE_BIT;

		VkRenderPassCreateInfo createInfo;
		memset (&createInfo, 0, sizeof (createInfo));
		createInfo.sType = VK_STRUCTURE_TYPE_RENDER_PASS_CREATE_INFO;
		createInfo.attachmentCount = (uint32_t)attachments.size ();
		createInfo.pAttachments = attachments.data ();
		createInfo.subpassCount = 1;
		createInfo.pSubpasses = &subpass;
		createInfo.dependencyCount = 1;
		createInfo.pDependencies = &dependency;

		VkRenderPass renderPass = VK_NULL_HANDLE;
		VkResult result = vkCreateRenderPass (device, &createInfo, 0, &renderPass);
		if (result != VK_SUCCESS) {

			lastVKError = "vkCreateRenderPass failed";
			return 0;

		}

		lastVKError.clear ();
		return HLCreateVulkanHandleValue ((uint64_t)renderPass);
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return 0;
#endif

	}
#endif

#ifndef OPENFL_HASHLINK
	value lime_vk_get_last_error () {

		return alloc_string (lastVKError.c_str ());

	}
#endif


#ifndef OPENFL_HASHLINK
	void lime_vk_destroy_render_pass (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int renderPassHigh,
		int renderPassLow) {

#ifdef LIME_VULKAN
		if (renderPassHigh == 0 && renderPassLow == 0) return;
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkRenderPass renderPass = (VkRenderPass)CombineVulkanHandle (renderPassHigh, renderPassLow);
		PFN_vkDestroyRenderPass vkDestroyRenderPass = LIME_VK_DEVICE_PROC (vkDestroyRenderPass);
		if (vkDestroyRenderPass) {

			vkDestroyRenderPass (device, renderPass, 0);
			lastVKError.clear ();

		}
#else
		lastVKError = "Lime was built without lime-vulkan support";
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM void HL_NAME(hl_vk_destroy_render_pass) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh,
		int deviceLow, int renderPassHigh, int renderPassLow) {

#ifdef LIME_VULKAN
		if (renderPassHigh == 0 && renderPassLow == 0) return;
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkRenderPass renderPass = (VkRenderPass)CombineVulkanHandle (renderPassHigh, renderPassLow);
		PFN_vkDestroyRenderPass vkDestroyRenderPass = LIME_VK_DEVICE_PROC (vkDestroyRenderPass);
		if (vkDestroyRenderPass) {

			vkDestroyRenderPass (device, renderPass, 0);
			lastVKError.clear ();

		}
#else
		lastVKError = "Lime was built without lime-vulkan support";
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	value lime_vk_create_framebuffer (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int renderPassHigh,
		int renderPassLow, value attachments, int width, int height, int layers) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkRenderPass renderPass = (VkRenderPass)CombineVulkanHandle (renderPassHigh, renderPassLow);
		std::vector<int> packed = GetVulkanIntVector (attachments);
		if (packed.empty () || packed.size () < (size_t)(1 + packed[0] * 2)) {

			lastVKError = "Invalid Vulkan framebuffer attachment list";
			return alloc_null ();

		}

		std::vector<VkImageView> imageViews;
		imageViews.reserve ((size_t)packed[0]);
		for (int i = 0; i < packed[0]; ++i) {

			imageViews.push_back ((VkImageView)CombineVulkanHandle (packed[1 + i * 2], packed[2 + i * 2]));

		}

		PFN_vkCreateFramebuffer vkCreateFramebuffer = LIME_VK_DEVICE_PROC (vkCreateFramebuffer);
		if (!vkCreateFramebuffer || !renderPass) return alloc_null ();

		VkFramebufferCreateInfo createInfo;
		memset (&createInfo, 0, sizeof (createInfo));
		createInfo.sType = VK_STRUCTURE_TYPE_FRAMEBUFFER_CREATE_INFO;
		createInfo.renderPass = renderPass;
		createInfo.attachmentCount = (uint32_t)imageViews.size ();
		createInfo.pAttachments = imageViews.data ();
		createInfo.width = (uint32_t)width;
		createInfo.height = (uint32_t)height;
		createInfo.layers = (uint32_t)layers;

		VkFramebuffer framebuffer = VK_NULL_HANDLE;
		VkResult result = vkCreateFramebuffer (device, &createInfo, 0, &framebuffer);
		if (result != VK_SUCCESS) {

			lastVKError = "vkCreateFramebuffer failed";
			return alloc_null ();

		}

		lastVKError.clear ();
		return CreateVulkanHandleValue ((uint64_t)framebuffer);
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return alloc_null ();
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM vdynamic* HL_NAME(hl_vk_create_framebuffer) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh,
		int deviceLow, int renderPassHigh, int renderPassLow, hl_varray* attachments, int width, int height, int layers) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkRenderPass renderPass = (VkRenderPass)CombineVulkanHandle (renderPassHigh, renderPassLow);
		std::vector<int> packed = GetHLVulkanIntVector (attachments);
		if (packed.empty () || packed.size () < (size_t)(1 + packed[0] * 2)) {

			lastVKError = "Invalid Vulkan framebuffer attachment list";
			return 0;

		}

		std::vector<VkImageView> imageViews;
		imageViews.reserve ((size_t)packed[0]);
		for (int i = 0; i < packed[0]; ++i) {

			imageViews.push_back ((VkImageView)CombineVulkanHandle (packed[1 + i * 2], packed[2 + i * 2]));

		}

		PFN_vkCreateFramebuffer vkCreateFramebuffer = LIME_VK_DEVICE_PROC (vkCreateFramebuffer);
		if (!vkCreateFramebuffer || !renderPass) return 0;

		VkFramebufferCreateInfo createInfo;
		memset (&createInfo, 0, sizeof (createInfo));
		createInfo.sType = VK_STRUCTURE_TYPE_FRAMEBUFFER_CREATE_INFO;
		createInfo.renderPass = renderPass;
		createInfo.attachmentCount = (uint32_t)imageViews.size ();
		createInfo.pAttachments = imageViews.data ();
		createInfo.width = (uint32_t)width;
		createInfo.height = (uint32_t)height;
		createInfo.layers = (uint32_t)layers;

		VkFramebuffer framebuffer = VK_NULL_HANDLE;
		VkResult result = vkCreateFramebuffer (device, &createInfo, 0, &framebuffer);
		if (result != VK_SUCCESS) {

			lastVKError = "vkCreateFramebuffer failed";
			return 0;

		}

		lastVKError.clear ();
		return HLCreateVulkanHandleValue ((uint64_t)framebuffer);
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return 0;
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	void lime_vk_destroy_framebuffer (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int framebufferHigh,
		int framebufferLow) {

#ifdef LIME_VULKAN
		if (framebufferHigh == 0 && framebufferLow == 0) return;
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkFramebuffer framebuffer = (VkFramebuffer)CombineVulkanHandle (framebufferHigh, framebufferLow);
		PFN_vkDestroyFramebuffer vkDestroyFramebuffer = LIME_VK_DEVICE_PROC (vkDestroyFramebuffer);
		if (vkDestroyFramebuffer) {

			vkDestroyFramebuffer (device, framebuffer, 0);
			lastVKError.clear ();

		}
#else
		lastVKError = "Lime was built without lime-vulkan support";
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM void HL_NAME(hl_vk_destroy_framebuffer) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh,
		int deviceLow, int framebufferHigh, int framebufferLow) {

#ifdef LIME_VULKAN
		if (framebufferHigh == 0 && framebufferLow == 0) return;
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkFramebuffer framebuffer = (VkFramebuffer)CombineVulkanHandle (framebufferHigh, framebufferLow);
		PFN_vkDestroyFramebuffer vkDestroyFramebuffer = LIME_VK_DEVICE_PROC (vkDestroyFramebuffer);
		if (vkDestroyFramebuffer) {

			vkDestroyFramebuffer (device, framebuffer, 0);
			lastVKError.clear ();

		}
#else
		lastVKError = "Lime was built without lime-vulkan support";
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	value lime_vk_create_shader_module (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, value bytes, int byteOffset,
		int byteLength) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		Bytes data (bytes);
		if (!data.b || byteOffset < 0 || byteLength <= 0 || byteOffset + byteLength > data.length || (byteLength % 4) != 0) {

			lastVKError = "Invalid Vulkan shader module bytes";
			return alloc_null ();

		}

		PFN_vkCreateShaderModule vkCreateShaderModule = LIME_VK_DEVICE_PROC (vkCreateShaderModule);
		if (!vkCreateShaderModule) return alloc_null ();

		VkShaderModuleCreateInfo createInfo;
		memset (&createInfo, 0, sizeof (createInfo));
		createInfo.sType = VK_STRUCTURE_TYPE_SHADER_MODULE_CREATE_INFO;
		createInfo.codeSize = (size_t)byteLength;
		createInfo.pCode = (const uint32_t*)(data.b + byteOffset);

		VkShaderModule shaderModule = VK_NULL_HANDLE;
		VkResult result = vkCreateShaderModule (device, &createInfo, 0, &shaderModule);
		if (result != VK_SUCCESS) {

			lastVKError = "vkCreateShaderModule failed";
			return alloc_null ();

		}

		lastVKError.clear ();
		return CreateVulkanHandleValue ((uint64_t)shaderModule);
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return alloc_null ();
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM vdynamic* HL_NAME(hl_vk_create_shader_module) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh,
		int deviceLow, Bytes* bytes, int byteOffset, int byteLength) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		if (!bytes || !bytes->b || byteOffset < 0 || byteLength <= 0 || byteOffset + byteLength > bytes->length || (byteLength % 4) != 0) {

			lastVKError = "Invalid Vulkan shader module bytes";
			return 0;

		}

		PFN_vkCreateShaderModule vkCreateShaderModule = LIME_VK_DEVICE_PROC (vkCreateShaderModule);
		if (!vkCreateShaderModule) return 0;

		VkShaderModuleCreateInfo createInfo;
		memset (&createInfo, 0, sizeof (createInfo));
		createInfo.sType = VK_STRUCTURE_TYPE_SHADER_MODULE_CREATE_INFO;
		createInfo.codeSize = (size_t)byteLength;
		createInfo.pCode = (const uint32_t*)(bytes->b + byteOffset);

		VkShaderModule shaderModule = VK_NULL_HANDLE;
		VkResult result = vkCreateShaderModule (device, &createInfo, 0, &shaderModule);
		if (result != VK_SUCCESS) {

			lastVKError = "vkCreateShaderModule failed";
			return 0;

		}

		lastVKError.clear ();
		return HLCreateVulkanHandleValue ((uint64_t)shaderModule);
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return 0;
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	void lime_vk_destroy_shader_module (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int shaderModuleHigh,
		int shaderModuleLow) {

#ifdef LIME_VULKAN
		if (shaderModuleHigh == 0 && shaderModuleLow == 0) return;
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkShaderModule shaderModule = (VkShaderModule)CombineVulkanHandle (shaderModuleHigh, shaderModuleLow);
		PFN_vkDestroyShaderModule vkDestroyShaderModule = LIME_VK_DEVICE_PROC (vkDestroyShaderModule);
		if (vkDestroyShaderModule) {

			vkDestroyShaderModule (device, shaderModule, 0);
			lastVKError.clear ();

		}
#else
		lastVKError = "Lime was built without lime-vulkan support";
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM void HL_NAME(hl_vk_destroy_shader_module) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh,
		int deviceLow, int shaderModuleHigh, int shaderModuleLow) {

#ifdef LIME_VULKAN
		if (shaderModuleHigh == 0 && shaderModuleLow == 0) return;
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkShaderModule shaderModule = (VkShaderModule)CombineVulkanHandle (shaderModuleHigh, shaderModuleLow);
		PFN_vkDestroyShaderModule vkDestroyShaderModule = LIME_VK_DEVICE_PROC (vkDestroyShaderModule);
		if (vkDestroyShaderModule) {

			vkDestroyShaderModule (device, shaderModule, 0);
			lastVKError.clear ();

		}
#else
		lastVKError = "Lime was built without lime-vulkan support";
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	value lime_vk_create_sampler (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int filter, int addressMode,
		int mipmapMode, bool anisotropyEnable, double maxAnisotropy, int compareOp, double minLod, double maxLod) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		PFN_vkCreateSampler vkCreateSampler = LIME_VK_DEVICE_PROC (vkCreateSampler);
		if (!vkCreateSampler) return alloc_null ();

		VkSamplerCreateInfo createInfo;
		memset (&createInfo, 0, sizeof (createInfo));
		createInfo.sType = VK_STRUCTURE_TYPE_SAMPLER_CREATE_INFO;
		createInfo.magFilter = (VkFilter)filter;
		createInfo.minFilter = (VkFilter)filter;
		createInfo.mipmapMode = (VkSamplerMipmapMode)mipmapMode;
		createInfo.addressModeU = (VkSamplerAddressMode)addressMode;
		createInfo.addressModeV = (VkSamplerAddressMode)addressMode;
		createInfo.addressModeW = (VkSamplerAddressMode)addressMode;
		createInfo.anisotropyEnable = anisotropyEnable ? VK_TRUE : VK_FALSE;
		createInfo.maxAnisotropy = (float)maxAnisotropy;
		createInfo.compareEnable = compareOp >= 0 ? VK_TRUE : VK_FALSE;
		createInfo.compareOp = compareOp >= 0 ? (VkCompareOp)compareOp : VK_COMPARE_OP_ALWAYS;
		createInfo.minLod = (float)minLod;
		createInfo.maxLod = (float)maxLod;
		createInfo.borderColor = VK_BORDER_COLOR_INT_OPAQUE_BLACK;

		VkSampler sampler = VK_NULL_HANDLE;
		VkResult result = vkCreateSampler (device, &createInfo, 0, &sampler);
		if (result != VK_SUCCESS) {

			lastVKError = "vkCreateSampler failed";
			return alloc_null ();

		}

		lastVKError.clear ();
		return CreateVulkanHandleValue ((uint64_t)sampler);
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return alloc_null ();
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM vdynamic* HL_NAME(hl_vk_create_sampler) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow,
		int filter, int addressMode, int mipmapMode, bool anisotropyEnable, double maxAnisotropy, int compareOp, double minLod, double maxLod) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		PFN_vkCreateSampler vkCreateSampler = LIME_VK_DEVICE_PROC (vkCreateSampler);
		if (!vkCreateSampler) return 0;

		VkSamplerCreateInfo createInfo;
		memset (&createInfo, 0, sizeof (createInfo));
		createInfo.sType = VK_STRUCTURE_TYPE_SAMPLER_CREATE_INFO;
		createInfo.magFilter = (VkFilter)filter;
		createInfo.minFilter = (VkFilter)filter;
		createInfo.mipmapMode = (VkSamplerMipmapMode)mipmapMode;
		createInfo.addressModeU = (VkSamplerAddressMode)addressMode;
		createInfo.addressModeV = (VkSamplerAddressMode)addressMode;
		createInfo.addressModeW = (VkSamplerAddressMode)addressMode;
		createInfo.anisotropyEnable = anisotropyEnable ? VK_TRUE : VK_FALSE;
		createInfo.maxAnisotropy = (float)maxAnisotropy;
		createInfo.compareEnable = compareOp >= 0 ? VK_TRUE : VK_FALSE;
		createInfo.compareOp = compareOp >= 0 ? (VkCompareOp)compareOp : VK_COMPARE_OP_ALWAYS;
		createInfo.minLod = (float)minLod;
		createInfo.maxLod = (float)maxLod;
		createInfo.borderColor = VK_BORDER_COLOR_INT_OPAQUE_BLACK;

		VkSampler sampler = VK_NULL_HANDLE;
		VkResult result = vkCreateSampler (device, &createInfo, 0, &sampler);
		if (result != VK_SUCCESS) {

			lastVKError = "vkCreateSampler failed";
			return 0;

		}

		lastVKError.clear ();
		return HLCreateVulkanHandleValue ((uint64_t)sampler);
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return 0;
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	void lime_vk_destroy_sampler (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int samplerHigh, int samplerLow) {

#ifdef LIME_VULKAN
		if (samplerHigh == 0 && samplerLow == 0) return;
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkSampler sampler = (VkSampler)CombineVulkanHandle (samplerHigh, samplerLow);
		PFN_vkDestroySampler vkDestroySampler = LIME_VK_DEVICE_PROC (vkDestroySampler);
		if (vkDestroySampler) {

			vkDestroySampler (device, sampler, 0);
			lastVKError.clear ();

		}
#else
		lastVKError = "Lime was built without lime-vulkan support";
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM void HL_NAME(hl_vk_destroy_sampler) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow,
		int samplerHigh, int samplerLow) {

#ifdef LIME_VULKAN
		if (samplerHigh == 0 && samplerLow == 0) return;
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkSampler sampler = (VkSampler)CombineVulkanHandle (samplerHigh, samplerLow);
		PFN_vkDestroySampler vkDestroySampler = LIME_VK_DEVICE_PROC (vkDestroySampler);
		if (vkDestroySampler) {

			vkDestroySampler (device, sampler, 0);
			lastVKError.clear ();

		}
#else
		lastVKError = "Lime was built without lime-vulkan support";
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	value lime_vk_create_descriptor_set_layout (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, value bindings) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		std::vector<int> packed = GetVulkanIntVector (bindings);
		if (packed.size () < 2 || packed.size () < (size_t)(2 + packed[1] * 4)) return alloc_null ();

		std::vector<VkDescriptorSetLayoutBinding> nativeBindings;
		nativeBindings.reserve ((size_t)packed[1]);
		for (int i = 0; i < packed[1]; ++i) {

			int base = 2 + i * 4;
			VkDescriptorSetLayoutBinding binding;
			memset (&binding, 0, sizeof (binding));
			binding.binding = (uint32_t)packed[base];
			binding.descriptorType = (VkDescriptorType)packed[base + 1];
			binding.descriptorCount = (uint32_t)packed[base + 2];
			binding.stageFlags = (VkShaderStageFlags)packed[base + 3];
			nativeBindings.push_back (binding);

		}

		PFN_vkCreateDescriptorSetLayout vkCreateDescriptorSetLayout =
			LIME_VK_DEVICE_PROC (vkCreateDescriptorSetLayout);
		if (!vkCreateDescriptorSetLayout) return alloc_null ();

		VkDescriptorSetLayoutCreateInfo createInfo;
		memset (&createInfo, 0, sizeof (createInfo));
		createInfo.sType = VK_STRUCTURE_TYPE_DESCRIPTOR_SET_LAYOUT_CREATE_INFO;
		createInfo.flags = (VkDescriptorSetLayoutCreateFlags)packed[0];
		createInfo.bindingCount = (uint32_t)nativeBindings.size ();
		createInfo.pBindings = nativeBindings.empty () ? 0 : nativeBindings.data ();

		VkDescriptorSetLayout layout = VK_NULL_HANDLE;
		VkResult result = vkCreateDescriptorSetLayout (device, &createInfo, 0, &layout);
		if (result != VK_SUCCESS) {

			lastVKError = "vkCreateDescriptorSetLayout failed";
			return alloc_null ();

		}

		lastVKError.clear ();
		return CreateVulkanHandleValue ((uint64_t)layout);
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return alloc_null ();
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM vdynamic* HL_NAME(hl_vk_create_descriptor_set_layout) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh,
		int deviceLow, hl_varray* bindings) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		std::vector<int> packed = GetHLVulkanIntVector (bindings);
		if (packed.size () < 2 || packed.size () < (size_t)(2 + packed[1] * 4)) return 0;

		std::vector<VkDescriptorSetLayoutBinding> nativeBindings;
		nativeBindings.reserve ((size_t)packed[1]);
		for (int i = 0; i < packed[1]; ++i) {

			int base = 2 + i * 4;
			VkDescriptorSetLayoutBinding binding;
			memset (&binding, 0, sizeof (binding));
			binding.binding = (uint32_t)packed[base];
			binding.descriptorType = (VkDescriptorType)packed[base + 1];
			binding.descriptorCount = (uint32_t)packed[base + 2];
			binding.stageFlags = (VkShaderStageFlags)packed[base + 3];
			nativeBindings.push_back (binding);

		}

		PFN_vkCreateDescriptorSetLayout vkCreateDescriptorSetLayout =
			LIME_VK_DEVICE_PROC (vkCreateDescriptorSetLayout);
		if (!vkCreateDescriptorSetLayout) return 0;

		VkDescriptorSetLayoutCreateInfo createInfo;
		memset (&createInfo, 0, sizeof (createInfo));
		createInfo.sType = VK_STRUCTURE_TYPE_DESCRIPTOR_SET_LAYOUT_CREATE_INFO;
		createInfo.flags = (VkDescriptorSetLayoutCreateFlags)packed[0];
		createInfo.bindingCount = (uint32_t)nativeBindings.size ();
		createInfo.pBindings = nativeBindings.empty () ? 0 : nativeBindings.data ();

		VkDescriptorSetLayout layout = VK_NULL_HANDLE;
		VkResult result = vkCreateDescriptorSetLayout (device, &createInfo, 0, &layout);
		if (result != VK_SUCCESS) {

			lastVKError = "vkCreateDescriptorSetLayout failed";
			return 0;

		}

		lastVKError.clear ();
		return HLCreateVulkanHandleValue ((uint64_t)layout);
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return 0;
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	void lime_vk_destroy_descriptor_set_layout (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int layoutHigh,
		int layoutLow) {

#ifdef LIME_VULKAN
		if (layoutHigh == 0 && layoutLow == 0) return;
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkDescriptorSetLayout layout = (VkDescriptorSetLayout)CombineVulkanHandle (layoutHigh, layoutLow);
		PFN_vkDestroyDescriptorSetLayout vkDestroyDescriptorSetLayout =
			LIME_VK_DEVICE_PROC (vkDestroyDescriptorSetLayout);
		if (vkDestroyDescriptorSetLayout) {

			vkDestroyDescriptorSetLayout (device, layout, 0);
			lastVKError.clear ();

		}
#else
		lastVKError = "Lime was built without lime-vulkan support";
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM void HL_NAME(hl_vk_destroy_descriptor_set_layout) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh,
		int deviceLow, int layoutHigh, int layoutLow) {

#ifdef LIME_VULKAN
		if (layoutHigh == 0 && layoutLow == 0) return;
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkDescriptorSetLayout layout = (VkDescriptorSetLayout)CombineVulkanHandle (layoutHigh, layoutLow);
		PFN_vkDestroyDescriptorSetLayout vkDestroyDescriptorSetLayout =
			LIME_VK_DEVICE_PROC (vkDestroyDescriptorSetLayout);
		if (vkDestroyDescriptorSetLayout) {

			vkDestroyDescriptorSetLayout (device, layout, 0);
			lastVKError.clear ();

		}
#else
		lastVKError = "Lime was built without lime-vulkan support";
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	value lime_vk_create_descriptor_pool (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, value poolSizes) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		std::vector<int> packed = GetVulkanIntVector (poolSizes);
		if (packed.size () < 3 || packed.size () < (size_t)(3 + packed[2] * 2)) return alloc_null ();

		std::vector<VkDescriptorPoolSize> nativeSizes;
		nativeSizes.reserve ((size_t)packed[2]);
		for (int i = 0; i < packed[2]; ++i) {

			int base = 3 + i * 2;
			VkDescriptorPoolSize size;
			size.type = (VkDescriptorType)packed[base];
			size.descriptorCount = (uint32_t)packed[base + 1];
			nativeSizes.push_back (size);

		}

		PFN_vkCreateDescriptorPool vkCreateDescriptorPool =
			LIME_VK_DEVICE_PROC (vkCreateDescriptorPool);
		if (!vkCreateDescriptorPool) return alloc_null ();

		VkDescriptorPoolCreateInfo createInfo;
		memset (&createInfo, 0, sizeof (createInfo));
		createInfo.sType = VK_STRUCTURE_TYPE_DESCRIPTOR_POOL_CREATE_INFO;
		createInfo.flags = (VkDescriptorPoolCreateFlags)packed[0];
		createInfo.maxSets = (uint32_t)packed[1];
		createInfo.poolSizeCount = (uint32_t)nativeSizes.size ();
		createInfo.pPoolSizes = nativeSizes.empty () ? 0 : nativeSizes.data ();

		VkDescriptorPool pool = VK_NULL_HANDLE;
		VkResult result = vkCreateDescriptorPool (device, &createInfo, 0, &pool);
		if (result != VK_SUCCESS) {

			lastVKError = "vkCreateDescriptorPool failed";
			return alloc_null ();

		}

		lastVKError.clear ();
		return CreateVulkanHandleValue ((uint64_t)pool);
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return alloc_null ();
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM vdynamic* HL_NAME(hl_vk_create_descriptor_pool) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh,
		int deviceLow, hl_varray* poolSizes) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		std::vector<int> packed = GetHLVulkanIntVector (poolSizes);
		if (packed.size () < 3 || packed.size () < (size_t)(3 + packed[2] * 2)) return 0;

		std::vector<VkDescriptorPoolSize> nativeSizes;
		nativeSizes.reserve ((size_t)packed[2]);
		for (int i = 0; i < packed[2]; ++i) {

			int base = 3 + i * 2;
			VkDescriptorPoolSize size;
			size.type = (VkDescriptorType)packed[base];
			size.descriptorCount = (uint32_t)packed[base + 1];
			nativeSizes.push_back (size);

		}

		PFN_vkCreateDescriptorPool vkCreateDescriptorPool =
			LIME_VK_DEVICE_PROC (vkCreateDescriptorPool);
		if (!vkCreateDescriptorPool) return 0;

		VkDescriptorPoolCreateInfo createInfo;
		memset (&createInfo, 0, sizeof (createInfo));
		createInfo.sType = VK_STRUCTURE_TYPE_DESCRIPTOR_POOL_CREATE_INFO;
		createInfo.flags = (VkDescriptorPoolCreateFlags)packed[0];
		createInfo.maxSets = (uint32_t)packed[1];
		createInfo.poolSizeCount = (uint32_t)nativeSizes.size ();
		createInfo.pPoolSizes = nativeSizes.empty () ? 0 : nativeSizes.data ();

		VkDescriptorPool pool = VK_NULL_HANDLE;
		VkResult result = vkCreateDescriptorPool (device, &createInfo, 0, &pool);
		if (result != VK_SUCCESS) {

			lastVKError = "vkCreateDescriptorPool failed";
			return 0;

		}

		lastVKError.clear ();
		return HLCreateVulkanHandleValue ((uint64_t)pool);
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return 0;
#endif

	}
#endif

#ifdef OPENFL_HASHLINK
	HL_PRIM vbyte* HL_NAME(hl_vk_get_last_error) () {

		return hl_copy_bytes ((const vbyte*)lastVKError.c_str (), (int)lastVKError.size () + 1);

	}
#endif


#ifndef OPENFL_HASHLINK
	void lime_vk_destroy_descriptor_pool (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int poolHigh, int poolLow) {

#ifdef LIME_VULKAN
		if (poolHigh == 0 && poolLow == 0) return;
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkDescriptorPool pool = (VkDescriptorPool)CombineVulkanHandle (poolHigh, poolLow);
		PFN_vkDestroyDescriptorPool vkDestroyDescriptorPool =
			LIME_VK_DEVICE_PROC (vkDestroyDescriptorPool);
		if (vkDestroyDescriptorPool) {

			vkDestroyDescriptorPool (device, pool, 0);
			lastVKError.clear ();

		}
#else
		lastVKError = "Lime was built without lime-vulkan support";
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM void HL_NAME(hl_vk_destroy_descriptor_pool) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh,
		int deviceLow, int poolHigh, int poolLow) {

#ifdef LIME_VULKAN
		if (poolHigh == 0 && poolLow == 0) return;
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkDescriptorPool pool = (VkDescriptorPool)CombineVulkanHandle (poolHigh, poolLow);
		PFN_vkDestroyDescriptorPool vkDestroyDescriptorPool =
			LIME_VK_DEVICE_PROC (vkDestroyDescriptorPool);
		if (vkDestroyDescriptorPool) {

			vkDestroyDescriptorPool (device, pool, 0);
			lastVKError.clear ();

		}
#else
		lastVKError = "Lime was built without lime-vulkan support";
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	bool lime_vk_reset_descriptor_pool (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int poolHigh, int poolLow,
		int flags) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkDescriptorPool pool = (VkDescriptorPool)CombineVulkanHandle (poolHigh, poolLow);
		PFN_vkResetDescriptorPool vkResetDescriptorPool =
			LIME_VK_DEVICE_PROC (vkResetDescriptorPool);
		if (!vkResetDescriptorPool || !pool) return false;

		VkResult result = vkResetDescriptorPool (device, pool, (VkDescriptorPoolResetFlags)flags);
		if (result != VK_SUCCESS) {

			lastVKError = "vkResetDescriptorPool failed";
			return false;

		}

		lastVKError.clear ();
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM bool HL_NAME(hl_vk_reset_descriptor_pool) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow,
		int poolHigh, int poolLow, int flags) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkDescriptorPool pool = (VkDescriptorPool)CombineVulkanHandle (poolHigh, poolLow);
		PFN_vkResetDescriptorPool vkResetDescriptorPool =
			LIME_VK_DEVICE_PROC (vkResetDescriptorPool);
		if (!vkResetDescriptorPool || !pool) return false;

		VkResult result = vkResetDescriptorPool (device, pool, (VkDescriptorPoolResetFlags)flags);
		if (result != VK_SUCCESS) {

			lastVKError = "vkResetDescriptorPool failed";
			return false;

		}

		lastVKError.clear ();
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	value lime_vk_allocate_descriptor_set (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int poolHigh,
		int poolLow, int layoutHigh, int layoutLow) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkDescriptorPool pool = (VkDescriptorPool)CombineVulkanHandle (poolHigh, poolLow);
		VkDescriptorSetLayout layout = (VkDescriptorSetLayout)CombineVulkanHandle (layoutHigh, layoutLow);
		PFN_vkAllocateDescriptorSets vkAllocateDescriptorSets =
			LIME_VK_DEVICE_PROC (vkAllocateDescriptorSets);
		if (!vkAllocateDescriptorSets || !pool || !layout) return alloc_null ();

		VkDescriptorSetAllocateInfo allocateInfo;
		memset (&allocateInfo, 0, sizeof (allocateInfo));
		allocateInfo.sType = VK_STRUCTURE_TYPE_DESCRIPTOR_SET_ALLOCATE_INFO;
		allocateInfo.descriptorPool = pool;
		allocateInfo.descriptorSetCount = 1;
		allocateInfo.pSetLayouts = &layout;

		VkDescriptorSet descriptorSet = VK_NULL_HANDLE;
		VkResult result = vkAllocateDescriptorSets (device, &allocateInfo, &descriptorSet);
		if (result != VK_SUCCESS) {

			lastVKError = "vkAllocateDescriptorSets failed";
			return alloc_null ();

		}

		lastVKError.clear ();
		return CreateVulkanHandleValue ((uint64_t)descriptorSet);
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return alloc_null ();
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM vdynamic* HL_NAME(hl_vk_allocate_descriptor_set) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh,
		int deviceLow, int poolHigh, int poolLow, int layoutHigh, int layoutLow) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkDescriptorPool pool = (VkDescriptorPool)CombineVulkanHandle (poolHigh, poolLow);
		VkDescriptorSetLayout layout = (VkDescriptorSetLayout)CombineVulkanHandle (layoutHigh, layoutLow);
		PFN_vkAllocateDescriptorSets vkAllocateDescriptorSets =
			LIME_VK_DEVICE_PROC (vkAllocateDescriptorSets);
		if (!vkAllocateDescriptorSets || !pool || !layout) return 0;

		VkDescriptorSetAllocateInfo allocateInfo;
		memset (&allocateInfo, 0, sizeof (allocateInfo));
		allocateInfo.sType = VK_STRUCTURE_TYPE_DESCRIPTOR_SET_ALLOCATE_INFO;
		allocateInfo.descriptorPool = pool;
		allocateInfo.descriptorSetCount = 1;
		allocateInfo.pSetLayouts = &layout;

		VkDescriptorSet descriptorSet = VK_NULL_HANDLE;
		VkResult result = vkAllocateDescriptorSets (device, &allocateInfo, &descriptorSet);
		if (result != VK_SUCCESS) {

			lastVKError = "vkAllocateDescriptorSets failed";
			return 0;

		}

		lastVKError.clear ();
		return HLCreateVulkanHandleValue ((uint64_t)descriptorSet);
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return 0;
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	bool lime_vk_update_descriptor_set_image (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int setHigh,
		int setLow, int binding, int descriptorType, int imageViewHigh, int imageViewLow, int samplerHigh, int samplerLow, int imageLayout) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkDescriptorSet descriptorSet = (VkDescriptorSet)CombineVulkanHandle (setHigh, setLow);
		PFN_vkUpdateDescriptorSets vkUpdateDescriptorSets =
			LIME_VK_DEVICE_PROC (vkUpdateDescriptorSets);
		if (!vkUpdateDescriptorSets || !descriptorSet) return false;

		VkDescriptorImageInfo imageInfo;
		memset (&imageInfo, 0, sizeof (imageInfo));
		imageInfo.sampler = (VkSampler)CombineVulkanHandle (samplerHigh, samplerLow);
		imageInfo.imageView = (VkImageView)CombineVulkanHandle (imageViewHigh, imageViewLow);
		imageInfo.imageLayout = (VkImageLayout)imageLayout;

		VkWriteDescriptorSet write;
		memset (&write, 0, sizeof (write));
		write.sType = VK_STRUCTURE_TYPE_WRITE_DESCRIPTOR_SET;
		write.dstSet = descriptorSet;
		write.dstBinding = (uint32_t)binding;
		write.descriptorCount = 1;
		write.descriptorType = (VkDescriptorType)descriptorType;
		write.pImageInfo = &imageInfo;
		vkUpdateDescriptorSets (device, 1, &write, 0, 0);
		lastVKError.clear ();
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM bool HL_NAME(hl_vk_update_descriptor_set_image) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh,
		int deviceLow, int setHigh, int setLow, int binding, int descriptorType, int imageViewHigh, int imageViewLow, int samplerHigh,
		int samplerLow, int imageLayout) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkDescriptorSet descriptorSet = (VkDescriptorSet)CombineVulkanHandle (setHigh, setLow);
		PFN_vkUpdateDescriptorSets vkUpdateDescriptorSets =
			LIME_VK_DEVICE_PROC (vkUpdateDescriptorSets);
		if (!vkUpdateDescriptorSets || !descriptorSet) return false;

		VkDescriptorImageInfo imageInfo;
		memset (&imageInfo, 0, sizeof (imageInfo));
		imageInfo.sampler = (VkSampler)CombineVulkanHandle (samplerHigh, samplerLow);
		imageInfo.imageView = (VkImageView)CombineVulkanHandle (imageViewHigh, imageViewLow);
		imageInfo.imageLayout = (VkImageLayout)imageLayout;

		VkWriteDescriptorSet write;
		memset (&write, 0, sizeof (write));
		write.sType = VK_STRUCTURE_TYPE_WRITE_DESCRIPTOR_SET;
		write.dstSet = descriptorSet;
		write.dstBinding = (uint32_t)binding;
		write.descriptorCount = 1;
		write.descriptorType = (VkDescriptorType)descriptorType;
		write.pImageInfo = &imageInfo;
		vkUpdateDescriptorSets (device, 1, &write, 0, 0);
		lastVKError.clear ();
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif

#ifdef LIME_VULKAN
#ifndef OPENFL_HASHLINK
	value lime_vulkan_renderer_create (value window, HxString applicationName) {

		Window* targetWindow = (Window*)val_data (window);
		VulkanRenderer* renderer = new VulkanRenderer (targetWindow);

		if (!renderer->Create (applicationName.c_str () ? hxs_utf8 (applicationName, nullptr) : 0)) {

			lastVulkanRendererError = renderer->GetLastError ();
			delete renderer;
			return alloc_null ();

		}

		lastVulkanRendererError.clear ();
		return CFFIPointer (renderer);

	}
#endif


#ifndef OPENFL_HASHLINK
	bool lime_vk_update_descriptor_set_buffer (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int setHigh,
		int setLow, int binding, int descriptorType, int bufferHigh, int bufferLow, int offset, int range) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkDescriptorSet descriptorSet = (VkDescriptorSet)CombineVulkanHandle (setHigh, setLow);
		PFN_vkUpdateDescriptorSets vkUpdateDescriptorSets =
			LIME_VK_DEVICE_PROC (vkUpdateDescriptorSets);
		if (!vkUpdateDescriptorSets || !descriptorSet) return false;

		VkDescriptorBufferInfo bufferInfo;
		memset (&bufferInfo, 0, sizeof (bufferInfo));
		bufferInfo.buffer = (VkBuffer)CombineVulkanHandle (bufferHigh, bufferLow);
		bufferInfo.offset = (VkDeviceSize)(uint32_t)offset;
		bufferInfo.range = range > 0 ? (VkDeviceSize)(uint32_t)range : VK_WHOLE_SIZE;

		VkWriteDescriptorSet write;
		memset (&write, 0, sizeof (write));
		write.sType = VK_STRUCTURE_TYPE_WRITE_DESCRIPTOR_SET;
		write.dstSet = descriptorSet;
		write.dstBinding = (uint32_t)binding;
		write.descriptorCount = 1;
		write.descriptorType = (VkDescriptorType)descriptorType;
		write.pBufferInfo = &bufferInfo;
		vkUpdateDescriptorSets (device, 1, &write, 0, 0);
		lastVKError.clear ();
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM bool HL_NAME(hl_vk_update_descriptor_set_buffer) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh,
		int deviceLow, int setHigh, int setLow, int binding, int descriptorType, int bufferHigh, int bufferLow, int offset, int range) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkDescriptorSet descriptorSet = (VkDescriptorSet)CombineVulkanHandle (setHigh, setLow);
		PFN_vkUpdateDescriptorSets vkUpdateDescriptorSets =
			LIME_VK_DEVICE_PROC (vkUpdateDescriptorSets);
		if (!vkUpdateDescriptorSets || !descriptorSet) return false;

		VkDescriptorBufferInfo bufferInfo;
		memset (&bufferInfo, 0, sizeof (bufferInfo));
		bufferInfo.buffer = (VkBuffer)CombineVulkanHandle (bufferHigh, bufferLow);
		bufferInfo.offset = (VkDeviceSize)(uint32_t)offset;
		bufferInfo.range = range > 0 ? (VkDeviceSize)(uint32_t)range : VK_WHOLE_SIZE;

		VkWriteDescriptorSet write;
		memset (&write, 0, sizeof (write));
		write.sType = VK_STRUCTURE_TYPE_WRITE_DESCRIPTOR_SET;
		write.dstSet = descriptorSet;
		write.dstBinding = (uint32_t)binding;
		write.descriptorCount = 1;
		write.descriptorType = (VkDescriptorType)descriptorType;
		write.pBufferInfo = &bufferInfo;
		vkUpdateDescriptorSets (device, 1, &write, 0, 0);
		lastVKError.clear ();
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	bool lime_vk_update_descriptor_sets (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, value writes) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		return UpdateManagedVulkanDescriptorSets (targetWindow, instance, device, GetVulkanIntVector (writes));
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM bool HL_NAME(hl_vk_update_descriptor_sets) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh,
		int deviceLow, hl_varray* writes) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		return UpdateManagedVulkanDescriptorSets (targetWindow, instance, device, GetHLVulkanIntVector (writes));
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	value lime_vk_create_pipeline_layout (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, value setLayouts,
		int pushConstantStages, int pushConstantSize) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		std::vector<int> packed = GetVulkanIntVector (setLayouts);
		if (packed.empty () || packed.size () < (size_t)(1 + packed[0] * 2)) return alloc_null ();

		std::vector<VkDescriptorSetLayout> layouts;
		layouts.reserve ((size_t)packed[0]);
		for (int i = 0; i < packed[0]; ++i) {

			layouts.push_back ((VkDescriptorSetLayout)CombineVulkanHandle (packed[1 + i * 2], packed[2 + i * 2]));

		}

		VkPushConstantRange pushRange;
		memset (&pushRange, 0, sizeof (pushRange));
		pushRange.stageFlags = (VkShaderStageFlags)pushConstantStages;
		pushRange.offset = 0;
		pushRange.size = (uint32_t)pushConstantSize;

		PFN_vkCreatePipelineLayout vkCreatePipelineLayout =
			LIME_VK_DEVICE_PROC (vkCreatePipelineLayout);
		if (!vkCreatePipelineLayout) return alloc_null ();

		VkPipelineLayoutCreateInfo createInfo;
		memset (&createInfo, 0, sizeof (createInfo));
		createInfo.sType = VK_STRUCTURE_TYPE_PIPELINE_LAYOUT_CREATE_INFO;
		createInfo.setLayoutCount = (uint32_t)layouts.size ();
		createInfo.pSetLayouts = layouts.empty () ? 0 : layouts.data ();
		createInfo.pushConstantRangeCount = pushConstantSize > 0 ? 1 : 0;
		createInfo.pPushConstantRanges = pushConstantSize > 0 ? &pushRange : 0;

		VkPipelineLayout layout = VK_NULL_HANDLE;
		VkResult result = vkCreatePipelineLayout (device, &createInfo, 0, &layout);
		if (result != VK_SUCCESS) {

			lastVKError = "vkCreatePipelineLayout failed";
			return alloc_null ();

		}

		lastVKError.clear ();
		return CreateVulkanHandleValue ((uint64_t)layout);
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return alloc_null ();
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM vdynamic* HL_NAME(hl_vk_create_pipeline_layout) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh,
		int deviceLow, hl_varray* setLayouts, int pushConstantStages, int pushConstantSize) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		std::vector<int> packed = GetHLVulkanIntVector (setLayouts);
		if (packed.empty () || packed.size () < (size_t)(1 + packed[0] * 2)) return 0;

		std::vector<VkDescriptorSetLayout> layouts;
		layouts.reserve ((size_t)packed[0]);
		for (int i = 0; i < packed[0]; ++i) {

			layouts.push_back ((VkDescriptorSetLayout)CombineVulkanHandle (packed[1 + i * 2], packed[2 + i * 2]));

		}

		VkPushConstantRange pushRange;
		memset (&pushRange, 0, sizeof (pushRange));
		pushRange.stageFlags = (VkShaderStageFlags)pushConstantStages;
		pushRange.offset = 0;
		pushRange.size = (uint32_t)pushConstantSize;

		PFN_vkCreatePipelineLayout vkCreatePipelineLayout =
			LIME_VK_DEVICE_PROC (vkCreatePipelineLayout);
		if (!vkCreatePipelineLayout) return 0;

		VkPipelineLayoutCreateInfo createInfo;
		memset (&createInfo, 0, sizeof (createInfo));
		createInfo.sType = VK_STRUCTURE_TYPE_PIPELINE_LAYOUT_CREATE_INFO;
		createInfo.setLayoutCount = (uint32_t)layouts.size ();
		createInfo.pSetLayouts = layouts.empty () ? 0 : layouts.data ();
		createInfo.pushConstantRangeCount = pushConstantSize > 0 ? 1 : 0;
		createInfo.pPushConstantRanges = pushConstantSize > 0 ? &pushRange : 0;

		VkPipelineLayout layout = VK_NULL_HANDLE;
		VkResult result = vkCreatePipelineLayout (device, &createInfo, 0, &layout);
		if (result != VK_SUCCESS) {

			lastVKError = "vkCreatePipelineLayout failed";
			return 0;

		}

		lastVKError.clear ();
		return HLCreateVulkanHandleValue ((uint64_t)layout);
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return 0;
#endif

	}
#endif

#ifdef OPENFL_HASHLINK
	HL_PRIM HL_CFFIPointer* HL_NAME(hl_vulkan_renderer_create) (HL_CFFIPointer* window, hl_vstring* applicationName) {

		Window* targetWindow = (Window*)window->ptr;
		VulkanRenderer* renderer = new VulkanRenderer (targetWindow);
		const char* applicationNameUTF8 = applicationName ? (const char*)hl_to_utf8 ((const uchar*)applicationName->bytes) : 0;

		if (!renderer->Create (applicationNameUTF8)) {

			lastVulkanRendererError = renderer->GetLastError ();
			delete renderer;
			return 0;

		}

		lastVulkanRendererError.clear ();
		return HLCFFIPointer (renderer);

	}
#endif


#ifndef OPENFL_HASHLINK
	void lime_vk_destroy_pipeline_layout (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int layoutHigh,
		int layoutLow) {

#ifdef LIME_VULKAN
		if (layoutHigh == 0 && layoutLow == 0) return;
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkPipelineLayout layout = (VkPipelineLayout)CombineVulkanHandle (layoutHigh, layoutLow);
		PFN_vkDestroyPipelineLayout vkDestroyPipelineLayout =
			LIME_VK_DEVICE_PROC (vkDestroyPipelineLayout);
		if (vkDestroyPipelineLayout) {

			vkDestroyPipelineLayout (device, layout, 0);
			lastVKError.clear ();

		}
#else
		lastVKError = "Lime was built without lime-vulkan support";
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM void HL_NAME(hl_vk_destroy_pipeline_layout) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh,
		int deviceLow, int layoutHigh, int layoutLow) {

#ifdef LIME_VULKAN
		if (layoutHigh == 0 && layoutLow == 0) return;
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkPipelineLayout layout = (VkPipelineLayout)CombineVulkanHandle (layoutHigh, layoutLow);
		PFN_vkDestroyPipelineLayout vkDestroyPipelineLayout =
			LIME_VK_DEVICE_PROC (vkDestroyPipelineLayout);
		if (vkDestroyPipelineLayout) {

			vkDestroyPipelineLayout (device, layout, 0);
			lastVKError.clear ();

		}
#else
		lastVKError = "Lime was built without lime-vulkan support";
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	value lime_vk_create_pipeline_cache (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, value bytes, int byteOffset,
		int byteLength) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		PFN_vkCreatePipelineCache vkCreatePipelineCache =
			LIME_VK_DEVICE_PROC (vkCreatePipelineCache);
		if (!vkCreatePipelineCache) return alloc_null ();

		VkPipelineCacheCreateInfo createInfo;
		memset (&createInfo, 0, sizeof (createInfo));
		createInfo.sType = VK_STRUCTURE_TYPE_PIPELINE_CACHE_CREATE_INFO;
		Bytes initialData (bytes);
		if (initialData.b && byteLength > 0) {

			if (byteOffset < 0 || byteOffset + byteLength > initialData.length) {

				lastVKError = "Invalid Vulkan pipeline cache data range";
				return alloc_null ();

			}

			createInfo.initialDataSize = (size_t)byteLength;
			createInfo.pInitialData = initialData.b + byteOffset;

		}

		VkPipelineCache cache = VK_NULL_HANDLE;
		VkResult result = vkCreatePipelineCache (device, &createInfo, 0, &cache);
		if (result != VK_SUCCESS) {

			lastVKError = "vkCreatePipelineCache failed";
			return alloc_null ();

		}

		lastVKError.clear ();
		return CreateVulkanHandleValue ((uint64_t)cache);
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return alloc_null ();
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM vdynamic* HL_NAME(hl_vk_create_pipeline_cache) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh,
		int deviceLow, Bytes* bytes, int byteOffset, int byteLength) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		PFN_vkCreatePipelineCache vkCreatePipelineCache =
			LIME_VK_DEVICE_PROC (vkCreatePipelineCache);
		if (!vkCreatePipelineCache) return 0;

		VkPipelineCacheCreateInfo createInfo;
		memset (&createInfo, 0, sizeof (createInfo));
		createInfo.sType = VK_STRUCTURE_TYPE_PIPELINE_CACHE_CREATE_INFO;
		if (bytes && bytes->b && byteLength > 0) {

			if (byteOffset < 0 || byteOffset + byteLength > bytes->length) {

				lastVKError = "Invalid Vulkan pipeline cache data range";
				return 0;

			}

			createInfo.initialDataSize = (size_t)byteLength;
			createInfo.pInitialData = bytes->b + byteOffset;

		}

		VkPipelineCache cache = VK_NULL_HANDLE;
		VkResult result = vkCreatePipelineCache (device, &createInfo, 0, &cache);
		if (result != VK_SUCCESS) {

			lastVKError = "vkCreatePipelineCache failed";
			return 0;

		}

		lastVKError.clear ();
		return HLCreateVulkanHandleValue ((uint64_t)cache);
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return 0;
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	bool lime_vk_get_pipeline_cache_data (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int cacheHigh,
		int cacheLow, value bytes) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkPipelineCache cache = (VkPipelineCache)CombineVulkanHandle (cacheHigh, cacheLow);
		PFN_vkGetPipelineCacheData vkGetPipelineCacheData =
			LIME_VK_DEVICE_PROC (vkGetPipelineCacheData);
		if (!vkGetPipelineCacheData || !cache) return false;

		size_t size = 0;
		VkResult result = vkGetPipelineCacheData (device, cache, &size, 0);
		if (result != VK_SUCCESS) {

			lastVKError = "vkGetPipelineCacheData failed";
			return false;

		}

		Bytes data (bytes);
		data.Resize ((int)size);
		if (size > 0 && !data.b) return false;

		result = vkGetPipelineCacheData (device, cache, &size, data.b);
		if (result != VK_SUCCESS) {

			lastVKError = "vkGetPipelineCacheData failed";
			return false;

		}

		data.Value (bytes);
		lastVKError.clear ();
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM bool HL_NAME(hl_vk_get_pipeline_cache_data) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow,
		int cacheHigh, int cacheLow, Bytes* bytes) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkPipelineCache cache = (VkPipelineCache)CombineVulkanHandle (cacheHigh, cacheLow);
		PFN_vkGetPipelineCacheData vkGetPipelineCacheData =
			LIME_VK_DEVICE_PROC (vkGetPipelineCacheData);
		if (!vkGetPipelineCacheData || !cache || !bytes) return false;

		size_t size = 0;
		VkResult result = vkGetPipelineCacheData (device, cache, &size, 0);
		if (result != VK_SUCCESS) {

			lastVKError = "vkGetPipelineCacheData failed";
			return false;

		}

		bytes->Resize ((int)size);
		if (size > 0 && !bytes->b) return false;

		result = vkGetPipelineCacheData (device, cache, &size, bytes->b);
		if (result != VK_SUCCESS) {

			lastVKError = "vkGetPipelineCacheData failed";
			return false;

		}

		lastVKError.clear ();
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	void lime_vk_destroy_pipeline_cache (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int cacheHigh,
		int cacheLow) {

#ifdef LIME_VULKAN
		if (cacheHigh == 0 && cacheLow == 0) return;
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkPipelineCache cache = (VkPipelineCache)CombineVulkanHandle (cacheHigh, cacheLow);
		PFN_vkDestroyPipelineCache vkDestroyPipelineCache =
			LIME_VK_DEVICE_PROC (vkDestroyPipelineCache);
		if (vkDestroyPipelineCache) {

			vkDestroyPipelineCache (device, cache, 0);
			lastVKError.clear ();

		}
#else
		lastVKError = "Lime was built without lime-vulkan support";
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM void HL_NAME(hl_vk_destroy_pipeline_cache) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh,
		int deviceLow, int cacheHigh, int cacheLow) {

#ifdef LIME_VULKAN
		if (cacheHigh == 0 && cacheLow == 0) return;
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkPipelineCache cache = (VkPipelineCache)CombineVulkanHandle (cacheHigh, cacheLow);
		PFN_vkDestroyPipelineCache vkDestroyPipelineCache =
			LIME_VK_DEVICE_PROC (vkDestroyPipelineCache);
		if (vkDestroyPipelineCache) {

			vkDestroyPipelineCache (device, cache, 0);
			lastVKError.clear ();

		}
#else
		lastVKError = "Lime was built without lime-vulkan support";
#endif

	}
#endif

#ifndef OPENFL_HASHLINK
	void lime_vulkan_renderer_destroy (value handle) {

		if (val_is_null (handle)) return;
		VulkanRenderer* renderer = (VulkanRenderer*)val_data (handle);
		delete renderer;

	}
#endif


#ifdef LIME_VULKAN
	static VkPipeline CreateManagedVulkanGraphicsPipeline (Window* targetWindow, VkInstance instance, VkDevice device, VkRenderPass renderPass,
		VkPipelineLayout layout, VkShaderModule vertexShader, VkShaderModule fragmentShader, const std::vector<int>& state) {

		if (state.size () < 41 || !renderPass || !layout || !vertexShader || !fragmentShader) {

			lastVKError = "Invalid Vulkan graphics pipeline state";
			return VK_NULL_HANDLE;

		}

		int cursor = 0;
		VkPipelineCache cache = (VkPipelineCache)CombineVulkanHandle (state[cursor], state[cursor + 1]);
		cursor += 2;
		int topology = state[cursor++];
		bool primitiveRestart = state[cursor++] != 0;
		int polygonMode = state[cursor++];
		int cullMode = state[cursor++];
		int frontFace = state[cursor++];
		bool depthTest = state[cursor++] != 0;
		bool depthWrite = state[cursor++] != 0;
		int depthCompareOp = state[cursor++];
		bool blend = state[cursor++] != 0;
		int srcColorBlendFactor = state[cursor++];
		int dstColorBlendFactor = state[cursor++];
		int colorBlendOp = state[cursor++];
		int srcAlphaBlendFactor = state[cursor++];
		int dstAlphaBlendFactor = state[cursor++];
		int alphaBlendOp = state[cursor++];
		int dynamicStateFlags = state[cursor++];
		int colorWriteMask = state[cursor++];
		bool stencilTest = state[cursor++] != 0;
		int frontFailOp = state[cursor++];
		int frontPassOp = state[cursor++];
		int frontDepthFailOp = state[cursor++];
		int frontCompareOp = state[cursor++];
		int frontCompareMask = state[cursor++];
		int frontWriteMask = state[cursor++];
		int frontReference = state[cursor++];
		int backFailOp = state[cursor++];
		int backPassOp = state[cursor++];
		int backDepthFailOp = state[cursor++];
		int backCompareOp = state[cursor++];
		int backCompareMask = state[cursor++];
		int backWriteMask = state[cursor++];
		int backReference = state[cursor++];
		int rasterizationSamples = state[cursor++];
		bool sampleShading = state[cursor++] != 0;
		int minSampleShading = state[cursor++];
		int sampleMask = state[cursor++];
		bool alphaToCoverage = state[cursor++] != 0;
		bool alphaToOne = state[cursor++] != 0;
		int bindingCount = state[cursor++];

		if ((int)state.size () < cursor + bindingCount * 3 + 1) {

			lastVKError = "Invalid Vulkan vertex binding state";
			return VK_NULL_HANDLE;

		}

		std::vector<VkVertexInputBindingDescription> bindings;
		bindings.reserve ((size_t)bindingCount);
		for (int i = 0; i < bindingCount; ++i) {

			VkVertexInputBindingDescription binding;
			binding.binding = (uint32_t)state[cursor++];
			binding.stride = (uint32_t)state[cursor++];
			binding.inputRate = (VkVertexInputRate)state[cursor++];
			bindings.push_back (binding);

		}

		int attributeCount = state[cursor++];
		if ((int)state.size () < cursor + attributeCount * 4) {

			lastVKError = "Invalid Vulkan vertex attribute state";
			return VK_NULL_HANDLE;

		}

		std::vector<VkVertexInputAttributeDescription> attributes;
		attributes.reserve ((size_t)attributeCount);
		for (int i = 0; i < attributeCount; ++i) {

			VkVertexInputAttributeDescription attribute;
			attribute.location = (uint32_t)state[cursor++];
			attribute.binding = (uint32_t)state[cursor++];
			attribute.format = (VkFormat)state[cursor++];
			attribute.offset = (uint32_t)state[cursor++];
			attributes.push_back (attribute);

		}

		PFN_vkCreateGraphicsPipelines vkCreateGraphicsPipelines =
			LIME_VK_DEVICE_PROC (vkCreateGraphicsPipelines);
		if (!vkCreateGraphicsPipelines) return VK_NULL_HANDLE;

		VkPipelineShaderStageCreateInfo stages[2];
		memset (stages, 0, sizeof (stages));
		stages[0].sType = VK_STRUCTURE_TYPE_PIPELINE_SHADER_STAGE_CREATE_INFO;
		stages[0].stage = VK_SHADER_STAGE_VERTEX_BIT;
		stages[0].module = vertexShader;
		stages[0].pName = "main";
		stages[1].sType = VK_STRUCTURE_TYPE_PIPELINE_SHADER_STAGE_CREATE_INFO;
		stages[1].stage = VK_SHADER_STAGE_FRAGMENT_BIT;
		stages[1].module = fragmentShader;
		stages[1].pName = "main";

		VkPipelineVertexInputStateCreateInfo vertexInput;
		memset (&vertexInput, 0, sizeof (vertexInput));
		vertexInput.sType = VK_STRUCTURE_TYPE_PIPELINE_VERTEX_INPUT_STATE_CREATE_INFO;
		vertexInput.vertexBindingDescriptionCount = (uint32_t)bindings.size ();
		vertexInput.pVertexBindingDescriptions = bindings.empty () ? 0 : bindings.data ();
		vertexInput.vertexAttributeDescriptionCount = (uint32_t)attributes.size ();
		vertexInput.pVertexAttributeDescriptions = attributes.empty () ? 0 : attributes.data ();

		VkPipelineInputAssemblyStateCreateInfo inputAssembly;
		memset (&inputAssembly, 0, sizeof (inputAssembly));
		inputAssembly.sType = VK_STRUCTURE_TYPE_PIPELINE_INPUT_ASSEMBLY_STATE_CREATE_INFO;
		inputAssembly.topology = (VkPrimitiveTopology)topology;
		inputAssembly.primitiveRestartEnable = primitiveRestart ? VK_TRUE : VK_FALSE;

		VkViewport viewport;
		memset (&viewport, 0, sizeof (viewport));
		viewport.width = 1.0f;
		viewport.height = 1.0f;
		viewport.maxDepth = 1.0f;

		VkRect2D scissor;
		memset (&scissor, 0, sizeof (scissor));
		scissor.extent.width = 1;
		scissor.extent.height = 1;

		VkPipelineViewportStateCreateInfo viewportState;
		memset (&viewportState, 0, sizeof (viewportState));
		viewportState.sType = VK_STRUCTURE_TYPE_PIPELINE_VIEWPORT_STATE_CREATE_INFO;
		viewportState.viewportCount = 1;
		viewportState.pViewports = &viewport;
		viewportState.scissorCount = 1;
		viewportState.pScissors = &scissor;

		VkPipelineRasterizationStateCreateInfo rasterization;
		memset (&rasterization, 0, sizeof (rasterization));
		rasterization.sType = VK_STRUCTURE_TYPE_PIPELINE_RASTERIZATION_STATE_CREATE_INFO;
		rasterization.polygonMode = (VkPolygonMode)polygonMode;
		rasterization.cullMode = (VkCullModeFlags)cullMode;
		rasterization.frontFace = (VkFrontFace)frontFace;
		rasterization.lineWidth = 1.0f;

		VkPipelineMultisampleStateCreateInfo multisample;
		memset (&multisample, 0, sizeof (multisample));
		multisample.sType = VK_STRUCTURE_TYPE_PIPELINE_MULTISAMPLE_STATE_CREATE_INFO;
		multisample.rasterizationSamples = (VkSampleCountFlagBits)rasterizationSamples;
		multisample.sampleShadingEnable = sampleShading ? VK_TRUE : VK_FALSE;
		multisample.minSampleShading = (float)minSampleShading / 1000000.0f;
		VkSampleMask sampleMaskValue = (VkSampleMask)sampleMask;
		multisample.pSampleMask = sampleMask != 0 ? &sampleMaskValue : 0;
		multisample.alphaToCoverageEnable = alphaToCoverage ? VK_TRUE : VK_FALSE;
		multisample.alphaToOneEnable = alphaToOne ? VK_TRUE : VK_FALSE;

		VkPipelineDepthStencilStateCreateInfo depthStencil;
		memset (&depthStencil, 0, sizeof (depthStencil));
		depthStencil.sType = VK_STRUCTURE_TYPE_PIPELINE_DEPTH_STENCIL_STATE_CREATE_INFO;
		depthStencil.depthTestEnable = depthTest ? VK_TRUE : VK_FALSE;
		depthStencil.depthWriteEnable = depthWrite ? VK_TRUE : VK_FALSE;
		depthStencil.depthCompareOp = (VkCompareOp)depthCompareOp;
		depthStencil.stencilTestEnable = stencilTest ? VK_TRUE : VK_FALSE;
		depthStencil.front.failOp = (VkStencilOp)frontFailOp;
		depthStencil.front.passOp = (VkStencilOp)frontPassOp;
		depthStencil.front.depthFailOp = (VkStencilOp)frontDepthFailOp;
		depthStencil.front.compareOp = (VkCompareOp)frontCompareOp;
		depthStencil.front.compareMask = (uint32_t)frontCompareMask;
		depthStencil.front.writeMask = (uint32_t)frontWriteMask;
		depthStencil.front.reference = (uint32_t)frontReference;
		depthStencil.back.failOp = (VkStencilOp)backFailOp;
		depthStencil.back.passOp = (VkStencilOp)backPassOp;
		depthStencil.back.depthFailOp = (VkStencilOp)backDepthFailOp;
		depthStencil.back.compareOp = (VkCompareOp)backCompareOp;
		depthStencil.back.compareMask = (uint32_t)backCompareMask;
		depthStencil.back.writeMask = (uint32_t)backWriteMask;
		depthStencil.back.reference = (uint32_t)backReference;

		VkPipelineColorBlendAttachmentState colorAttachment;
		memset (&colorAttachment, 0, sizeof (colorAttachment));
		colorAttachment.colorWriteMask = (VkColorComponentFlags)colorWriteMask;
		colorAttachment.blendEnable = blend ? VK_TRUE : VK_FALSE;
		colorAttachment.srcColorBlendFactor = (VkBlendFactor)srcColorBlendFactor;
		colorAttachment.dstColorBlendFactor = (VkBlendFactor)dstColorBlendFactor;
		colorAttachment.colorBlendOp = (VkBlendOp)colorBlendOp;
		colorAttachment.srcAlphaBlendFactor = (VkBlendFactor)srcAlphaBlendFactor;
		colorAttachment.dstAlphaBlendFactor = (VkBlendFactor)dstAlphaBlendFactor;
		colorAttachment.alphaBlendOp = (VkBlendOp)alphaBlendOp;

		VkPipelineColorBlendStateCreateInfo colorBlend;
		memset (&colorBlend, 0, sizeof (colorBlend));
		colorBlend.sType = VK_STRUCTURE_TYPE_PIPELINE_COLOR_BLEND_STATE_CREATE_INFO;
		colorBlend.attachmentCount = 1;
		colorBlend.pAttachments = &colorAttachment;

		std::vector<VkDynamicState> dynamicStates;
		if (dynamicStateFlags & 0x1) dynamicStates.push_back (VK_DYNAMIC_STATE_VIEWPORT);
		if (dynamicStateFlags & 0x2) dynamicStates.push_back (VK_DYNAMIC_STATE_SCISSOR);
		VkPipelineDynamicStateCreateInfo dynamicState;
		memset (&dynamicState, 0, sizeof (dynamicState));
		dynamicState.sType = VK_STRUCTURE_TYPE_PIPELINE_DYNAMIC_STATE_CREATE_INFO;
		dynamicState.dynamicStateCount = (uint32_t)dynamicStates.size ();
		dynamicState.pDynamicStates = dynamicStates.empty () ? 0 : dynamicStates.data ();

		VkGraphicsPipelineCreateInfo createInfo;
		memset (&createInfo, 0, sizeof (createInfo));
		createInfo.sType = VK_STRUCTURE_TYPE_GRAPHICS_PIPELINE_CREATE_INFO;
		createInfo.stageCount = 2;
		createInfo.pStages = stages;
		createInfo.pVertexInputState = &vertexInput;
		createInfo.pInputAssemblyState = &inputAssembly;
		createInfo.pViewportState = &viewportState;
		createInfo.pRasterizationState = &rasterization;
		createInfo.pMultisampleState = &multisample;
		createInfo.pDepthStencilState = &depthStencil;
		createInfo.pColorBlendState = &colorBlend;
		createInfo.pDynamicState = dynamicStates.empty () ? 0 : &dynamicState;
		createInfo.layout = layout;
		createInfo.renderPass = renderPass;
		createInfo.subpass = 0;

		VkPipeline pipeline = VK_NULL_HANDLE;
		VkResult result = vkCreateGraphicsPipelines (device, cache, 1, &createInfo, 0, &pipeline);
		if (result != VK_SUCCESS) {

			lastVKError = "vkCreateGraphicsPipelines failed";
			return VK_NULL_HANDLE;

		}

		lastVKError.clear ();
		return pipeline;

	}

#endif


#ifndef OPENFL_HASHLINK
	value lime_vk_create_graphics_pipeline (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int renderPassHigh,
		int renderPassLow, int layoutHigh, int layoutLow, int vertexShaderHigh, int vertexShaderLow, int fragmentShaderHigh, int fragmentShaderLow,
		value state) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkPipeline pipeline = CreateManagedVulkanGraphicsPipeline (targetWindow, instance, device,
			(VkRenderPass)CombineVulkanHandle (renderPassHigh, renderPassLow),
			(VkPipelineLayout)CombineVulkanHandle (layoutHigh, layoutLow),
			(VkShaderModule)CombineVulkanHandle (vertexShaderHigh, vertexShaderLow),
			(VkShaderModule)CombineVulkanHandle (fragmentShaderHigh, fragmentShaderLow),
			GetVulkanIntVector (state));
		return pipeline ? CreateVulkanHandleValue ((uint64_t)pipeline) : alloc_null ();
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return alloc_null ();
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM vdynamic* HL_NAME(hl_vk_create_graphics_pipeline) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh,
		int deviceLow, int renderPassHigh, int renderPassLow, int layoutHigh, int layoutLow, int vertexShaderHigh, int vertexShaderLow,
		int fragmentShaderHigh, int fragmentShaderLow, hl_varray* state) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkPipeline pipeline = CreateManagedVulkanGraphicsPipeline (targetWindow, instance, device,
			(VkRenderPass)CombineVulkanHandle (renderPassHigh, renderPassLow),
			(VkPipelineLayout)CombineVulkanHandle (layoutHigh, layoutLow),
			(VkShaderModule)CombineVulkanHandle (vertexShaderHigh, vertexShaderLow),
			(VkShaderModule)CombineVulkanHandle (fragmentShaderHigh, fragmentShaderLow),
			GetHLVulkanIntVector (state));
		return pipeline ? HLCreateVulkanHandleValue ((uint64_t)pipeline) : 0;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return 0;
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	void lime_vk_destroy_pipeline (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int pipelineHigh, int pipelineLow) {

#ifdef LIME_VULKAN
		if (pipelineHigh == 0 && pipelineLow == 0) return;
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkPipeline pipeline = (VkPipeline)CombineVulkanHandle (pipelineHigh, pipelineLow);
		PFN_vkDestroyPipeline vkDestroyPipeline = LIME_VK_DEVICE_PROC (vkDestroyPipeline);
		if (vkDestroyPipeline) {

			vkDestroyPipeline (device, pipeline, 0);
			lastVKError.clear ();

		}
#else
		lastVKError = "Lime was built without lime-vulkan support";
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM void HL_NAME(hl_vk_destroy_pipeline) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow,
		int pipelineHigh, int pipelineLow) {

#ifdef LIME_VULKAN
		if (pipelineHigh == 0 && pipelineLow == 0) return;
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkPipeline pipeline = (VkPipeline)CombineVulkanHandle (pipelineHigh, pipelineLow);
		PFN_vkDestroyPipeline vkDestroyPipeline = LIME_VK_DEVICE_PROC (vkDestroyPipeline);
		if (vkDestroyPipeline) {

			vkDestroyPipeline (device, pipeline, 0);
			lastVKError.clear ();

		}
#else
		lastVKError = "Lime was built without lime-vulkan support";
#endif

	}
#endif

#ifdef OPENFL_HASHLINK
	HL_PRIM void HL_NAME(hl_vulkan_renderer_destroy) (HL_CFFIPointer* handle) {

		if (!handle || !handle->ptr) return;
		VulkanRenderer* renderer = (VulkanRenderer*)handle->ptr;
		handle->ptr = 0;
		delete renderer;

	}
#endif


#ifndef OPENFL_HASHLINK
	bool lime_vk_queue_submit_synced (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int queueHigh,
		int queueLow, int commandBufferHigh, int commandBufferLow, value state) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkQueue queue = (VkQueue)(uintptr_t)CombineVulkanHandle (queueHigh, queueLow);
		VkCommandBuffer commandBuffer = (VkCommandBuffer)(uintptr_t)CombineVulkanHandle (commandBufferHigh, commandBufferLow);
		std::vector<int> packed = GetVulkanIntVector (state);
		if (packed.size () < 7) return false;

		VkSemaphore waitSemaphore = (VkSemaphore)CombineVulkanHandle (packed[0], packed[1]);
		VkPipelineStageFlags waitStage = (VkPipelineStageFlags)packed[2];
		VkSemaphore signalSemaphore = (VkSemaphore)CombineVulkanHandle (packed[3], packed[4]);
		VkFence fence = (VkFence)CombineVulkanHandle (packed[5], packed[6]);
		PFN_vkQueueSubmit vkQueueSubmit = LIME_VK_DEVICE_PROC (vkQueueSubmit);
		if (!vkQueueSubmit || !queue || !commandBuffer) return false;

		VkSubmitInfo submitInfo;
		memset (&submitInfo, 0, sizeof (submitInfo));
		submitInfo.sType = VK_STRUCTURE_TYPE_SUBMIT_INFO;
		submitInfo.waitSemaphoreCount = waitSemaphore ? 1 : 0;
		submitInfo.pWaitSemaphores = waitSemaphore ? &waitSemaphore : 0;
		submitInfo.pWaitDstStageMask = waitSemaphore ? &waitStage : 0;
		submitInfo.commandBufferCount = 1;
		submitInfo.pCommandBuffers = &commandBuffer;
		submitInfo.signalSemaphoreCount = signalSemaphore ? 1 : 0;
		submitInfo.pSignalSemaphores = signalSemaphore ? &signalSemaphore : 0;

		VkResult result = vkQueueSubmit (queue, 1, &submitInfo, fence);
		if (result != VK_SUCCESS) {

			char error[64];
			::snprintf (error, sizeof (error), "vkQueueSubmit failed: %d", (int)result);
			lastVKError = error;
			return false;

		}

		lastVKError.clear ();
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM bool HL_NAME(hl_vk_queue_submit_synced) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow,
		int queueHigh, int queueLow, int commandBufferHigh, int commandBufferLow, hl_varray* state) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		VkQueue queue = (VkQueue)(uintptr_t)CombineVulkanHandle (queueHigh, queueLow);
		VkCommandBuffer commandBuffer = (VkCommandBuffer)(uintptr_t)CombineVulkanHandle (commandBufferHigh, commandBufferLow);
		std::vector<int> packed = GetHLVulkanIntVector (state);
		if (packed.size () < 7) return false;

		VkSemaphore waitSemaphore = (VkSemaphore)CombineVulkanHandle (packed[0], packed[1]);
		VkPipelineStageFlags waitStage = (VkPipelineStageFlags)packed[2];
		VkSemaphore signalSemaphore = (VkSemaphore)CombineVulkanHandle (packed[3], packed[4]);
		VkFence fence = (VkFence)CombineVulkanHandle (packed[5], packed[6]);
		PFN_vkQueueSubmit vkQueueSubmit = LIME_VK_DEVICE_PROC (vkQueueSubmit);
		if (!vkQueueSubmit || !queue || !commandBuffer) return false;

		VkSubmitInfo submitInfo;
		memset (&submitInfo, 0, sizeof (submitInfo));
		submitInfo.sType = VK_STRUCTURE_TYPE_SUBMIT_INFO;
		submitInfo.waitSemaphoreCount = waitSemaphore ? 1 : 0;
		submitInfo.pWaitSemaphores = waitSemaphore ? &waitSemaphore : 0;
		submitInfo.pWaitDstStageMask = waitSemaphore ? &waitStage : 0;
		submitInfo.commandBufferCount = 1;
		submitInfo.pCommandBuffers = &commandBuffer;
		submitInfo.signalSemaphoreCount = signalSemaphore ? 1 : 0;
		submitInfo.pSignalSemaphores = signalSemaphore ? &signalSemaphore : 0;

		VkResult result = vkQueueSubmit (queue, 1, &submitInfo, fence);
		if (result != VK_SUCCESS) {

			char error[64];
			::snprintf (error, sizeof (error), "vkQueueSubmit failed: %d", (int)result);
			lastVKError = error;
			return false;

		}

		lastVKError.clear ();
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	bool lime_vk_cmd_begin_render_pass (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int commandBufferHigh,
		int commandBufferLow, int renderPassHigh, int renderPassLow, int framebufferHigh, int framebufferLow, value state, value clear) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		PFN_vkCmdBeginRenderPass vkCmdBeginRenderPass = LIME_VK_DEVICE_PROC (vkCmdBeginRenderPass);
		VkCommandBuffer commandBuffer = (VkCommandBuffer)(uintptr_t)CombineVulkanHandle (commandBufferHigh, commandBufferLow);
		std::vector<int> packed = GetVulkanIntVector (state);
		std::vector<double> clearValues = GetVulkanDoubleVector (clear);
		if (!vkCmdBeginRenderPass || !commandBuffer || packed.size () < 5 || clearValues.size () < 5) return false;
		uint32_t clearValueCount = packed.size () > 5 ? (uint32_t)packed[5] : 2;
		if (clearValueCount < 1) clearValueCount = 1;
		if (clearValueCount > 2) clearValueCount = 2;

		VkClearValue clears[2];
		memset (clears, 0, sizeof (clears));
		clears[0].color.float32[0] = (float)clearValues[0];
		clears[0].color.float32[1] = (float)clearValues[1];
		clears[0].color.float32[2] = (float)clearValues[2];
		clears[0].color.float32[3] = (float)clearValues[3];
		clears[1].depthStencil.depth = (float)clearValues[4];
		clears[1].depthStencil.stencil = (uint32_t)packed[4];

		VkRenderPassBeginInfo beginInfo;
		memset (&beginInfo, 0, sizeof (beginInfo));
		beginInfo.sType = VK_STRUCTURE_TYPE_RENDER_PASS_BEGIN_INFO;
		beginInfo.renderPass = (VkRenderPass)CombineVulkanHandle (renderPassHigh, renderPassLow);
		beginInfo.framebuffer = (VkFramebuffer)CombineVulkanHandle (framebufferHigh, framebufferLow);
		beginInfo.renderArea.offset.x = packed[0];
		beginInfo.renderArea.offset.y = packed[1];
		beginInfo.renderArea.extent.width = (uint32_t)packed[2];
		beginInfo.renderArea.extent.height = (uint32_t)packed[3];
		beginInfo.clearValueCount = clearValueCount;
		beginInfo.pClearValues = clears;

		vkCmdBeginRenderPass (commandBuffer, &beginInfo, VK_SUBPASS_CONTENTS_INLINE);
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM bool HL_NAME(hl_vk_cmd_begin_render_pass) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh,
		int deviceLow, int commandBufferHigh, int commandBufferLow, int renderPassHigh, int renderPassLow, int framebufferHigh, int framebufferLow,
		hl_varray* state, hl_varray* clear) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		PFN_vkCmdBeginRenderPass vkCmdBeginRenderPass = LIME_VK_DEVICE_PROC (vkCmdBeginRenderPass);
		VkCommandBuffer commandBuffer = (VkCommandBuffer)(uintptr_t)CombineVulkanHandle (commandBufferHigh, commandBufferLow);
		std::vector<int> packed = GetHLVulkanIntVector (state);
		std::vector<double> clearValues = GetHLVulkanDoubleVector (clear);
		if (!vkCmdBeginRenderPass || !commandBuffer || packed.size () < 5 || clearValues.size () < 5) return false;
		uint32_t clearValueCount = packed.size () > 5 ? (uint32_t)packed[5] : 2;
		if (clearValueCount < 1) clearValueCount = 1;
		if (clearValueCount > 2) clearValueCount = 2;

		VkClearValue clears[2];
		memset (clears, 0, sizeof (clears));
		clears[0].color.float32[0] = (float)clearValues[0];
		clears[0].color.float32[1] = (float)clearValues[1];
		clears[0].color.float32[2] = (float)clearValues[2];
		clears[0].color.float32[3] = (float)clearValues[3];
		clears[1].depthStencil.depth = (float)clearValues[4];
		clears[1].depthStencil.stencil = (uint32_t)packed[4];

		VkRenderPassBeginInfo beginInfo;
		memset (&beginInfo, 0, sizeof (beginInfo));
		beginInfo.sType = VK_STRUCTURE_TYPE_RENDER_PASS_BEGIN_INFO;
		beginInfo.renderPass = (VkRenderPass)CombineVulkanHandle (renderPassHigh, renderPassLow);
		beginInfo.framebuffer = (VkFramebuffer)CombineVulkanHandle (framebufferHigh, framebufferLow);
		beginInfo.renderArea.offset.x = packed[0];
		beginInfo.renderArea.offset.y = packed[1];
		beginInfo.renderArea.extent.width = (uint32_t)packed[2];
		beginInfo.renderArea.extent.height = (uint32_t)packed[3];
		beginInfo.clearValueCount = clearValueCount;
		beginInfo.pClearValues = clears;

		vkCmdBeginRenderPass (commandBuffer, &beginInfo, VK_SUBPASS_CONTENTS_INLINE);
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	bool lime_vk_cmd_end_render_pass (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int commandBufferHigh,
		int commandBufferLow) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		PFN_vkCmdEndRenderPass vkCmdEndRenderPass = LIME_VK_DEVICE_PROC (vkCmdEndRenderPass);
		VkCommandBuffer commandBuffer = (VkCommandBuffer)(uintptr_t)CombineVulkanHandle (commandBufferHigh, commandBufferLow);
		if (!vkCmdEndRenderPass || !commandBuffer) return false;
		vkCmdEndRenderPass (commandBuffer);
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM bool HL_NAME(hl_vk_cmd_end_render_pass) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh,
		int deviceLow, int commandBufferHigh, int commandBufferLow) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		PFN_vkCmdEndRenderPass vkCmdEndRenderPass = LIME_VK_DEVICE_PROC (vkCmdEndRenderPass);
		VkCommandBuffer commandBuffer = (VkCommandBuffer)(uintptr_t)CombineVulkanHandle (commandBufferHigh, commandBufferLow);
		if (!vkCmdEndRenderPass || !commandBuffer) return false;
		vkCmdEndRenderPass (commandBuffer);
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	bool lime_vk_cmd_bind_pipeline (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int commandBufferHigh,
		int commandBufferLow, int pipelineHigh, int pipelineLow, int bindPoint) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		PFN_vkCmdBindPipeline vkCmdBindPipeline = LIME_VK_DEVICE_PROC (vkCmdBindPipeline);
		VkCommandBuffer commandBuffer = (VkCommandBuffer)(uintptr_t)CombineVulkanHandle (commandBufferHigh, commandBufferLow);
		VkPipeline pipeline = (VkPipeline)CombineVulkanHandle (pipelineHigh, pipelineLow);
		if (!vkCmdBindPipeline || !commandBuffer || !pipeline) return false;
		vkCmdBindPipeline (commandBuffer, (VkPipelineBindPoint)bindPoint, pipeline);
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM bool HL_NAME(hl_vk_cmd_bind_pipeline) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow,
		int commandBufferHigh, int commandBufferLow, int pipelineHigh, int pipelineLow, int bindPoint) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		PFN_vkCmdBindPipeline vkCmdBindPipeline = LIME_VK_DEVICE_PROC (vkCmdBindPipeline);
		VkCommandBuffer commandBuffer = (VkCommandBuffer)(uintptr_t)CombineVulkanHandle (commandBufferHigh, commandBufferLow);
		VkPipeline pipeline = (VkPipeline)CombineVulkanHandle (pipelineHigh, pipelineLow);
		if (!vkCmdBindPipeline || !commandBuffer || !pipeline) return false;
		vkCmdBindPipeline (commandBuffer, (VkPipelineBindPoint)bindPoint, pipeline);
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	bool lime_vk_cmd_bind_descriptor_set (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int commandBufferHigh,
		int commandBufferLow, int layoutHigh, int layoutLow, int setHigh, int setLow, int bindPoint, int firstSet) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		PFN_vkCmdBindDescriptorSets vkCmdBindDescriptorSets =
			LIME_VK_DEVICE_PROC (vkCmdBindDescriptorSets);
		VkCommandBuffer commandBuffer = (VkCommandBuffer)(uintptr_t)CombineVulkanHandle (commandBufferHigh, commandBufferLow);
		VkPipelineLayout layout = (VkPipelineLayout)CombineVulkanHandle (layoutHigh, layoutLow);
		VkDescriptorSet descriptorSet = (VkDescriptorSet)CombineVulkanHandle (setHigh, setLow);
		if (!vkCmdBindDescriptorSets || !commandBuffer || !layout || !descriptorSet) return false;
		vkCmdBindDescriptorSets (commandBuffer, (VkPipelineBindPoint)bindPoint, layout, (uint32_t)firstSet, 1, &descriptorSet, 0, 0);
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM bool HL_NAME(hl_vk_cmd_bind_descriptor_set) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh,
		int deviceLow, int commandBufferHigh, int commandBufferLow, int layoutHigh, int layoutLow, int setHigh, int setLow, int bindPoint,
		int firstSet) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		PFN_vkCmdBindDescriptorSets vkCmdBindDescriptorSets =
			LIME_VK_DEVICE_PROC (vkCmdBindDescriptorSets);
		VkCommandBuffer commandBuffer = (VkCommandBuffer)(uintptr_t)CombineVulkanHandle (commandBufferHigh, commandBufferLow);
		VkPipelineLayout layout = (VkPipelineLayout)CombineVulkanHandle (layoutHigh, layoutLow);
		VkDescriptorSet descriptorSet = (VkDescriptorSet)CombineVulkanHandle (setHigh, setLow);
		if (!vkCmdBindDescriptorSets || !commandBuffer || !layout || !descriptorSet) return false;
		vkCmdBindDescriptorSets (commandBuffer, (VkPipelineBindPoint)bindPoint, layout, (uint32_t)firstSet, 1, &descriptorSet, 0, 0);
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif

#ifndef OPENFL_HASHLINK
	bool lime_vk_cmd_bind_descriptor_set_ex (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int commandBufferHigh,
		int commandBufferLow, int layoutHigh, int layoutLow, int setHigh, int setLow, value state) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		PFN_vkCmdBindDescriptorSets vkCmdBindDescriptorSets =
			LIME_VK_DEVICE_PROC (vkCmdBindDescriptorSets);
		VkCommandBuffer commandBuffer = (VkCommandBuffer)(uintptr_t)CombineVulkanHandle (commandBufferHigh, commandBufferLow);
		VkPipelineLayout layout = (VkPipelineLayout)CombineVulkanHandle (layoutHigh, layoutLow);
		VkDescriptorSet descriptorSet = (VkDescriptorSet)CombineVulkanHandle (setHigh, setLow);
		std::vector<int> packed = GetVulkanIntVector (state);
		if (!vkCmdBindDescriptorSets || !commandBuffer || !layout || !descriptorSet || packed.size () < 3) return false;

		int dynamicOffsetCount = packed[2];
		if ((int)packed.size () < 3 + dynamicOffsetCount) return false;
		std::vector<uint32_t> dynamicOffsets;
		dynamicOffsets.reserve ((size_t)dynamicOffsetCount);
		for (int i = 0; i < dynamicOffsetCount; ++i) dynamicOffsets.push_back ((uint32_t)packed[3 + i]);

		vkCmdBindDescriptorSets (commandBuffer, (VkPipelineBindPoint)packed[0], layout, (uint32_t)packed[1], 1, &descriptorSet,
			(uint32_t)dynamicOffsets.size (), dynamicOffsets.empty () ? 0 : dynamicOffsets.data ());
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM bool HL_NAME(hl_vk_cmd_bind_descriptor_set_ex) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh,
		int deviceLow, int commandBufferHigh, int commandBufferLow, int layoutHigh, int layoutLow, int setHigh, int setLow, hl_varray* state) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		PFN_vkCmdBindDescriptorSets vkCmdBindDescriptorSets =
			LIME_VK_DEVICE_PROC (vkCmdBindDescriptorSets);
		VkCommandBuffer commandBuffer = (VkCommandBuffer)(uintptr_t)CombineVulkanHandle (commandBufferHigh, commandBufferLow);
		VkPipelineLayout layout = (VkPipelineLayout)CombineVulkanHandle (layoutHigh, layoutLow);
		VkDescriptorSet descriptorSet = (VkDescriptorSet)CombineVulkanHandle (setHigh, setLow);
		std::vector<int> packed = GetHLVulkanIntVector (state);
		if (!vkCmdBindDescriptorSets || !commandBuffer || !layout || !descriptorSet || packed.size () < 3) return false;

		int dynamicOffsetCount = packed[2];
		if ((int)packed.size () < 3 + dynamicOffsetCount) return false;
		std::vector<uint32_t> dynamicOffsets;
		dynamicOffsets.reserve ((size_t)dynamicOffsetCount);
		for (int i = 0; i < dynamicOffsetCount; ++i) dynamicOffsets.push_back ((uint32_t)packed[3 + i]);

		vkCmdBindDescriptorSets (commandBuffer, (VkPipelineBindPoint)packed[0], layout, (uint32_t)packed[1], 1, &descriptorSet,
			(uint32_t)dynamicOffsets.size (), dynamicOffsets.empty () ? 0 : dynamicOffsets.data ());
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	bool lime_vk_cmd_bind_descriptor_set_dynamic_offset (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow,
		int commandBufferHigh, int commandBufferLow, int layoutHigh, int layoutLow, int setHigh, int setLow, int dynamicOffset, int firstSet,
		int bindPoint) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		PFN_vkCmdBindDescriptorSets vkCmdBindDescriptorSets =
			LIME_VK_DEVICE_PROC (vkCmdBindDescriptorSets);
		VkCommandBuffer commandBuffer = (VkCommandBuffer)(uintptr_t)CombineVulkanHandle (commandBufferHigh, commandBufferLow);
		VkPipelineLayout layout = (VkPipelineLayout)CombineVulkanHandle (layoutHigh, layoutLow);
		VkDescriptorSet descriptorSet = (VkDescriptorSet)CombineVulkanHandle (setHigh, setLow);
		uint32_t offset = (uint32_t)dynamicOffset;
		if (!vkCmdBindDescriptorSets || !commandBuffer || !layout || !descriptorSet) return false;
		vkCmdBindDescriptorSets (commandBuffer, (VkPipelineBindPoint)bindPoint, layout, (uint32_t)firstSet, 1, &descriptorSet, 1, &offset);
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM bool HL_NAME(hl_vk_cmd_bind_descriptor_set_dynamic_offset) (HL_CFFIPointer* window, int instanceHigh, int instanceLow,
		int deviceHigh, int deviceLow, int commandBufferHigh, int commandBufferLow, int layoutHigh, int layoutLow, int setHigh, int setLow,
		int dynamicOffset, int firstSet, int bindPoint) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		PFN_vkCmdBindDescriptorSets vkCmdBindDescriptorSets =
			LIME_VK_DEVICE_PROC (vkCmdBindDescriptorSets);
		VkCommandBuffer commandBuffer = (VkCommandBuffer)(uintptr_t)CombineVulkanHandle (commandBufferHigh, commandBufferLow);
		VkPipelineLayout layout = (VkPipelineLayout)CombineVulkanHandle (layoutHigh, layoutLow);
		VkDescriptorSet descriptorSet = (VkDescriptorSet)CombineVulkanHandle (setHigh, setLow);
		uint32_t offset = (uint32_t)dynamicOffset;
		if (!vkCmdBindDescriptorSets || !commandBuffer || !layout || !descriptorSet) return false;
		vkCmdBindDescriptorSets (commandBuffer, (VkPipelineBindPoint)bindPoint, layout, (uint32_t)firstSet, 1, &descriptorSet, 1, &offset);
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	value lime_vulkan_renderer_get_info (value handle) {

		if (val_is_null (handle)) return alloc_string ("");
		VulkanRenderer* renderer = (VulkanRenderer*)val_data (handle);
		return alloc_string (renderer->GetInfo ().c_str ());

	}
#endif


#ifndef OPENFL_HASHLINK
	bool lime_vk_cmd_bind_vertex_buffer (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int commandBufferHigh,
		int commandBufferLow, int bufferHigh, int bufferLow, int binding, int offsetHigh, int offsetLow) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		PFN_vkCmdBindVertexBuffers vkCmdBindVertexBuffers =
			LIME_VK_DEVICE_PROC (vkCmdBindVertexBuffers);
		VkCommandBuffer commandBuffer = (VkCommandBuffer)(uintptr_t)CombineVulkanHandle (commandBufferHigh, commandBufferLow);
		VkBuffer buffer = (VkBuffer)CombineVulkanHandle (bufferHigh, bufferLow);
		VkDeviceSize offset = (VkDeviceSize)CombineVulkanHandle (offsetHigh, offsetLow);
		if (!vkCmdBindVertexBuffers || !commandBuffer || !buffer) return false;
		vkCmdBindVertexBuffers (commandBuffer, (uint32_t)binding, 1, &buffer, &offset);
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM bool HL_NAME(hl_vk_cmd_bind_vertex_buffer) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh,
		int deviceLow, int commandBufferHigh, int commandBufferLow, int bufferHigh, int bufferLow, int binding, int offsetHigh, int offsetLow) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		PFN_vkCmdBindVertexBuffers vkCmdBindVertexBuffers =
			LIME_VK_DEVICE_PROC (vkCmdBindVertexBuffers);
		VkCommandBuffer commandBuffer = (VkCommandBuffer)(uintptr_t)CombineVulkanHandle (commandBufferHigh, commandBufferLow);
		VkBuffer buffer = (VkBuffer)CombineVulkanHandle (bufferHigh, bufferLow);
		VkDeviceSize offset = (VkDeviceSize)CombineVulkanHandle (offsetHigh, offsetLow);
		if (!vkCmdBindVertexBuffers || !commandBuffer || !buffer) return false;
		vkCmdBindVertexBuffers (commandBuffer, (uint32_t)binding, 1, &buffer, &offset);
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	bool lime_vk_cmd_bind_index_buffer (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int commandBufferHigh,
		int commandBufferLow, int bufferHigh, int bufferLow, int offsetHigh, int offsetLow, int indexType) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		PFN_vkCmdBindIndexBuffer vkCmdBindIndexBuffer =
			LIME_VK_DEVICE_PROC (vkCmdBindIndexBuffer);
		VkCommandBuffer commandBuffer = (VkCommandBuffer)(uintptr_t)CombineVulkanHandle (commandBufferHigh, commandBufferLow);
		VkBuffer buffer = (VkBuffer)CombineVulkanHandle (bufferHigh, bufferLow);
		if (!vkCmdBindIndexBuffer || !commandBuffer || !buffer) return false;
		vkCmdBindIndexBuffer (commandBuffer, buffer, (VkDeviceSize)CombineVulkanHandle (offsetHigh, offsetLow), (VkIndexType)indexType);
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM bool HL_NAME(hl_vk_cmd_bind_index_buffer) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh,
		int deviceLow, int commandBufferHigh, int commandBufferLow, int bufferHigh, int bufferLow, int offsetHigh, int offsetLow, int indexType) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		PFN_vkCmdBindIndexBuffer vkCmdBindIndexBuffer =
			LIME_VK_DEVICE_PROC (vkCmdBindIndexBuffer);
		VkCommandBuffer commandBuffer = (VkCommandBuffer)(uintptr_t)CombineVulkanHandle (commandBufferHigh, commandBufferLow);
		VkBuffer buffer = (VkBuffer)CombineVulkanHandle (bufferHigh, bufferLow);
		if (!vkCmdBindIndexBuffer || !commandBuffer || !buffer) return false;
		vkCmdBindIndexBuffer (commandBuffer, buffer, (VkDeviceSize)CombineVulkanHandle (offsetHigh, offsetLow), (VkIndexType)indexType);
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	bool lime_vk_cmd_set_viewport (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int commandBufferHigh,
		int commandBufferLow, double x, double y, double width, double height, double minDepth, double maxDepth) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		PFN_vkCmdSetViewport vkCmdSetViewport = LIME_VK_DEVICE_PROC (vkCmdSetViewport);
		VkCommandBuffer commandBuffer = (VkCommandBuffer)(uintptr_t)CombineVulkanHandle (commandBufferHigh, commandBufferLow);
		if (!vkCmdSetViewport || !commandBuffer) return false;
		VkViewport viewport;
		viewport.x = (float)x;
		viewport.y = (float)y;
		viewport.width = (float)width;
		viewport.height = (float)height;
		viewport.minDepth = (float)minDepth;
		viewport.maxDepth = (float)maxDepth;
		vkCmdSetViewport (commandBuffer, 0, 1, &viewport);
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM bool HL_NAME(hl_vk_cmd_set_viewport) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow,
		int commandBufferHigh, int commandBufferLow, double x, double y, double width, double height, double minDepth, double maxDepth) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		PFN_vkCmdSetViewport vkCmdSetViewport = LIME_VK_DEVICE_PROC (vkCmdSetViewport);
		VkCommandBuffer commandBuffer = (VkCommandBuffer)(uintptr_t)CombineVulkanHandle (commandBufferHigh, commandBufferLow);
		if (!vkCmdSetViewport || !commandBuffer) return false;
		VkViewport viewport;
		viewport.x = (float)x;
		viewport.y = (float)y;
		viewport.width = (float)width;
		viewport.height = (float)height;
		viewport.minDepth = (float)minDepth;
		viewport.maxDepth = (float)maxDepth;
		vkCmdSetViewport (commandBuffer, 0, 1, &viewport);
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif

#ifdef OPENFL_HASHLINK
	HL_PRIM vbyte* HL_NAME(hl_vulkan_renderer_get_info) (HL_CFFIPointer* handle) {

		if (!handle || !handle->ptr) return 0;
		VulkanRenderer* renderer = (VulkanRenderer*)handle->ptr;
		return hl_copy_bytes ((const vbyte*)renderer->GetInfo ().c_str (), (int)renderer->GetInfo ().size () + 1);

	}
#endif


#ifndef OPENFL_HASHLINK
	bool lime_vk_cmd_set_scissor (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int commandBufferHigh,
		int commandBufferLow, int x, int y, int width, int height) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		PFN_vkCmdSetScissor vkCmdSetScissor = LIME_VK_DEVICE_PROC (vkCmdSetScissor);
		VkCommandBuffer commandBuffer = (VkCommandBuffer)(uintptr_t)CombineVulkanHandle (commandBufferHigh, commandBufferLow);
		if (!vkCmdSetScissor || !commandBuffer) return false;
		VkRect2D scissor;
		scissor.offset.x = x;
		scissor.offset.y = y;
		scissor.extent.width = (uint32_t)width;
		scissor.extent.height = (uint32_t)height;
		vkCmdSetScissor (commandBuffer, 0, 1, &scissor);
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM bool HL_NAME(hl_vk_cmd_set_scissor) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow,
		int commandBufferHigh, int commandBufferLow, int x, int y, int width, int height) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		PFN_vkCmdSetScissor vkCmdSetScissor = LIME_VK_DEVICE_PROC (vkCmdSetScissor);
		VkCommandBuffer commandBuffer = (VkCommandBuffer)(uintptr_t)CombineVulkanHandle (commandBufferHigh, commandBufferLow);
		if (!vkCmdSetScissor || !commandBuffer) return false;
		VkRect2D scissor;
		scissor.offset.x = x;
		scissor.offset.y = y;
		scissor.extent.width = (uint32_t)width;
		scissor.extent.height = (uint32_t)height;
		vkCmdSetScissor (commandBuffer, 0, 1, &scissor);
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	bool lime_vk_cmd_draw (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int commandBufferHigh,
		int commandBufferLow, int vertexCount, int instanceCount, int firstVertex, int firstInstance) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		PFN_vkCmdDraw vkCmdDraw = LIME_VK_DEVICE_PROC (vkCmdDraw);
		VkCommandBuffer commandBuffer = (VkCommandBuffer)(uintptr_t)CombineVulkanHandle (commandBufferHigh, commandBufferLow);
		if (!vkCmdDraw || !commandBuffer) return false;
		vkCmdDraw (commandBuffer, (uint32_t)vertexCount, (uint32_t)instanceCount, (uint32_t)firstVertex, (uint32_t)firstInstance);
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM bool HL_NAME(hl_vk_cmd_draw) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow,
		int commandBufferHigh, int commandBufferLow, int vertexCount, int instanceCount, int firstVertex, int firstInstance) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		PFN_vkCmdDraw vkCmdDraw = LIME_VK_DEVICE_PROC (vkCmdDraw);
		VkCommandBuffer commandBuffer = (VkCommandBuffer)(uintptr_t)CombineVulkanHandle (commandBufferHigh, commandBufferLow);
		if (!vkCmdDraw || !commandBuffer) return false;
		vkCmdDraw (commandBuffer, (uint32_t)vertexCount, (uint32_t)instanceCount, (uint32_t)firstVertex, (uint32_t)firstInstance);
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	bool lime_vk_cmd_draw_indexed (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int commandBufferHigh,
		int commandBufferLow, int indexCount, int instanceCount, int firstIndex, int vertexOffset, int firstInstance) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		PFN_vkCmdDrawIndexed vkCmdDrawIndexed = LIME_VK_DEVICE_PROC (vkCmdDrawIndexed);
		VkCommandBuffer commandBuffer = (VkCommandBuffer)(uintptr_t)CombineVulkanHandle (commandBufferHigh, commandBufferLow);
		if (!vkCmdDrawIndexed || !commandBuffer) return false;
		vkCmdDrawIndexed (commandBuffer, (uint32_t)indexCount, (uint32_t)instanceCount, (uint32_t)firstIndex, vertexOffset, (uint32_t)firstInstance);
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM bool HL_NAME(hl_vk_cmd_draw_indexed) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow,
		int commandBufferHigh, int commandBufferLow, int indexCount, int instanceCount, int firstIndex, int vertexOffset, int firstInstance) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		PFN_vkCmdDrawIndexed vkCmdDrawIndexed = LIME_VK_DEVICE_PROC (vkCmdDrawIndexed);
		VkCommandBuffer commandBuffer = (VkCommandBuffer)(uintptr_t)CombineVulkanHandle (commandBufferHigh, commandBufferLow);
		if (!vkCmdDrawIndexed || !commandBuffer) return false;
		vkCmdDrawIndexed (commandBuffer, (uint32_t)indexCount, (uint32_t)instanceCount, (uint32_t)firstIndex, vertexOffset, (uint32_t)firstInstance);
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	bool lime_vk_cmd_draw_indirect (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int commandBufferHigh,
		int commandBufferLow, int bufferHigh, int bufferLow, int offsetHigh, int offsetLow, int drawCount, int stride) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		PFN_vkCmdDrawIndirect vkCmdDrawIndirect = LIME_VK_DEVICE_PROC (vkCmdDrawIndirect);
		VkCommandBuffer commandBuffer = (VkCommandBuffer)(uintptr_t)CombineVulkanHandle (commandBufferHigh, commandBufferLow);
		VkBuffer buffer = (VkBuffer)CombineVulkanHandle (bufferHigh, bufferLow);
		if (!vkCmdDrawIndirect || !commandBuffer || !buffer) return false;
		vkCmdDrawIndirect (commandBuffer, buffer, (VkDeviceSize)CombineVulkanHandle (offsetHigh, offsetLow), (uint32_t)drawCount,
			(uint32_t)stride);
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM bool HL_NAME(hl_vk_cmd_draw_indirect) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow,
		int commandBufferHigh, int commandBufferLow, int bufferHigh, int bufferLow, int offsetHigh, int offsetLow, int drawCount, int stride) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		PFN_vkCmdDrawIndirect vkCmdDrawIndirect = LIME_VK_DEVICE_PROC (vkCmdDrawIndirect);
		VkCommandBuffer commandBuffer = (VkCommandBuffer)(uintptr_t)CombineVulkanHandle (commandBufferHigh, commandBufferLow);
		VkBuffer buffer = (VkBuffer)CombineVulkanHandle (bufferHigh, bufferLow);
		if (!vkCmdDrawIndirect || !commandBuffer || !buffer) return false;
		vkCmdDrawIndirect (commandBuffer, buffer, (VkDeviceSize)CombineVulkanHandle (offsetHigh, offsetLow), (uint32_t)drawCount,
			(uint32_t)stride);
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	bool lime_vk_cmd_draw_indexed_indirect (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow,
		int commandBufferHigh, int commandBufferLow, int bufferHigh, int bufferLow, int offsetHigh, int offsetLow, int drawCount, int stride) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		PFN_vkCmdDrawIndexedIndirect vkCmdDrawIndexedIndirect =
			LIME_VK_DEVICE_PROC (vkCmdDrawIndexedIndirect);
		VkCommandBuffer commandBuffer = (VkCommandBuffer)(uintptr_t)CombineVulkanHandle (commandBufferHigh, commandBufferLow);
		VkBuffer buffer = (VkBuffer)CombineVulkanHandle (bufferHigh, bufferLow);
		if (!vkCmdDrawIndexedIndirect || !commandBuffer || !buffer) return false;
		vkCmdDrawIndexedIndirect (commandBuffer, buffer, (VkDeviceSize)CombineVulkanHandle (offsetHigh, offsetLow), (uint32_t)drawCount,
			(uint32_t)stride);
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM bool HL_NAME(hl_vk_cmd_draw_indexed_indirect) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh,
		int deviceLow, int commandBufferHigh, int commandBufferLow, int bufferHigh, int bufferLow, int offsetHigh, int offsetLow, int drawCount,
		int stride) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		PFN_vkCmdDrawIndexedIndirect vkCmdDrawIndexedIndirect =
			LIME_VK_DEVICE_PROC (vkCmdDrawIndexedIndirect);
		VkCommandBuffer commandBuffer = (VkCommandBuffer)(uintptr_t)CombineVulkanHandle (commandBufferHigh, commandBufferLow);
		VkBuffer buffer = (VkBuffer)CombineVulkanHandle (bufferHigh, bufferLow);
		if (!vkCmdDrawIndexedIndirect || !commandBuffer || !buffer) return false;
		vkCmdDrawIndexedIndirect (commandBuffer, buffer, (VkDeviceSize)CombineVulkanHandle (offsetHigh, offsetLow), (uint32_t)drawCount,
			(uint32_t)stride);
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif

#ifndef OPENFL_HASHLINK
	value lime_vulkan_renderer_get_last_error () {

		return alloc_string (lastVulkanRendererError.c_str ());

	}
#endif


#ifndef OPENFL_HASHLINK
	bool lime_vk_cmd_copy_buffer (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int commandBufferHigh,
		int commandBufferLow, int sourceHigh, int sourceLow, int destinationHigh, int destinationLow, value state) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		PFN_vkCmdCopyBuffer vkCmdCopyBuffer = LIME_VK_DEVICE_PROC (vkCmdCopyBuffer);
		VkCommandBuffer commandBuffer = (VkCommandBuffer)(uintptr_t)CombineVulkanHandle (commandBufferHigh, commandBufferLow);
		std::vector<int> packed = GetVulkanIntVector (state);
		if (!vkCmdCopyBuffer || !commandBuffer || packed.size () < 6) return false;

		VkBufferCopy region;
		region.size = (VkDeviceSize)CombineVulkanHandle (packed[0], packed[1]);
		region.srcOffset = (VkDeviceSize)CombineVulkanHandle (packed[2], packed[3]);
		region.dstOffset = (VkDeviceSize)CombineVulkanHandle (packed[4], packed[5]);
		vkCmdCopyBuffer (commandBuffer, (VkBuffer)CombineVulkanHandle (sourceHigh, sourceLow),
			(VkBuffer)CombineVulkanHandle (destinationHigh, destinationLow), 1, &region);
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM bool HL_NAME(hl_vk_cmd_copy_buffer) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow,
		int commandBufferHigh, int commandBufferLow, int sourceHigh, int sourceLow, int destinationHigh, int destinationLow, hl_varray* state) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		PFN_vkCmdCopyBuffer vkCmdCopyBuffer = LIME_VK_DEVICE_PROC (vkCmdCopyBuffer);
		VkCommandBuffer commandBuffer = (VkCommandBuffer)(uintptr_t)CombineVulkanHandle (commandBufferHigh, commandBufferLow);
		std::vector<int> packed = GetHLVulkanIntVector (state);
		if (!vkCmdCopyBuffer || !commandBuffer || packed.size () < 6) return false;

		VkBufferCopy region;
		region.size = (VkDeviceSize)CombineVulkanHandle (packed[0], packed[1]);
		region.srcOffset = (VkDeviceSize)CombineVulkanHandle (packed[2], packed[3]);
		region.dstOffset = (VkDeviceSize)CombineVulkanHandle (packed[4], packed[5]);
		vkCmdCopyBuffer (commandBuffer, (VkBuffer)CombineVulkanHandle (sourceHigh, sourceLow),
			(VkBuffer)CombineVulkanHandle (destinationHigh, destinationLow), 1, &region);
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif

#ifndef OPENFL_HASHLINK
	bool lime_vk_cmd_copy_buffer_to_image_region (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow,
		int commandBufferHigh, int commandBufferLow, int bufferHigh, int bufferLow, int imageHigh, int imageLow, value state) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		PFN_vkCmdCopyBufferToImage vkCmdCopyBufferToImage =
			LIME_VK_DEVICE_PROC (vkCmdCopyBufferToImage);
		VkCommandBuffer commandBuffer = (VkCommandBuffer)(uintptr_t)CombineVulkanHandle (commandBufferHigh, commandBufferLow);
		std::vector<int> packed = GetVulkanIntVector (state);
		if (!vkCmdCopyBufferToImage || !commandBuffer || packed.size () < 15) return false;

		VkBufferImageCopy region;
		memset (&region, 0, sizeof (region));
		region.bufferOffset = (VkDeviceSize)CombineVulkanHandle (packed[4], packed[5]);
		region.bufferRowLength = (uint32_t)packed[6];
		region.bufferImageHeight = (uint32_t)packed[7];
		region.imageSubresource.aspectMask = (VkImageAspectFlags)packed[14];
		region.imageSubresource.mipLevel = (uint32_t)packed[11];
		region.imageSubresource.baseArrayLayer = (uint32_t)packed[12];
		region.imageSubresource.layerCount = (uint32_t)packed[13];
		region.imageOffset.x = packed[8];
		region.imageOffset.y = packed[9];
		region.imageOffset.z = packed[10];
		region.imageExtent.width = (uint32_t)packed[0];
		region.imageExtent.height = (uint32_t)packed[1];
		region.imageExtent.depth = (uint32_t)packed[2];
		vkCmdCopyBufferToImage (commandBuffer, (VkBuffer)CombineVulkanHandle (bufferHigh, bufferLow),
			(VkImage)CombineVulkanHandle (imageHigh, imageLow), (VkImageLayout)packed[3], 1, &region);
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM bool HL_NAME(hl_vk_cmd_copy_buffer_to_image_region) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh,
		int deviceLow, int commandBufferHigh, int commandBufferLow, int bufferHigh, int bufferLow, int imageHigh, int imageLow, hl_varray* state) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		PFN_vkCmdCopyBufferToImage vkCmdCopyBufferToImage =
			LIME_VK_DEVICE_PROC (vkCmdCopyBufferToImage);
		VkCommandBuffer commandBuffer = (VkCommandBuffer)(uintptr_t)CombineVulkanHandle (commandBufferHigh, commandBufferLow);
		std::vector<int> packed = GetHLVulkanIntVector (state);
		if (!vkCmdCopyBufferToImage || !commandBuffer || packed.size () < 15) return false;

		VkBufferImageCopy region;
		memset (&region, 0, sizeof (region));
		region.bufferOffset = (VkDeviceSize)CombineVulkanHandle (packed[4], packed[5]);
		region.bufferRowLength = (uint32_t)packed[6];
		region.bufferImageHeight = (uint32_t)packed[7];
		region.imageSubresource.aspectMask = (VkImageAspectFlags)packed[14];
		region.imageSubresource.mipLevel = (uint32_t)packed[11];
		region.imageSubresource.baseArrayLayer = (uint32_t)packed[12];
		region.imageSubresource.layerCount = (uint32_t)packed[13];
		region.imageOffset.x = packed[8];
		region.imageOffset.y = packed[9];
		region.imageOffset.z = packed[10];
		region.imageExtent.width = (uint32_t)packed[0];
		region.imageExtent.height = (uint32_t)packed[1];
		region.imageExtent.depth = (uint32_t)packed[2];
		vkCmdCopyBufferToImage (commandBuffer, (VkBuffer)CombineVulkanHandle (bufferHigh, bufferLow),
			(VkImage)CombineVulkanHandle (imageHigh, imageLow), (VkImageLayout)packed[3], 1, &region);
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	bool lime_vk_cmd_copy_image_to_buffer_region (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow,
		int commandBufferHigh, int commandBufferLow, int imageHigh, int imageLow, int bufferHigh, int bufferLow, value state) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		PFN_vkCmdCopyImageToBuffer vkCmdCopyImageToBuffer =
			LIME_VK_DEVICE_PROC (vkCmdCopyImageToBuffer);
		VkCommandBuffer commandBuffer = (VkCommandBuffer)(uintptr_t)CombineVulkanHandle (commandBufferHigh, commandBufferLow);
		std::vector<int> packed = GetVulkanIntVector (state);
		if (!vkCmdCopyImageToBuffer || !commandBuffer || packed.size () < 15) return false;

		VkBufferImageCopy region;
		memset (&region, 0, sizeof (region));
		region.bufferOffset = (VkDeviceSize)CombineVulkanHandle (packed[4], packed[5]);
		region.bufferRowLength = (uint32_t)packed[6];
		region.bufferImageHeight = (uint32_t)packed[7];
		region.imageSubresource.aspectMask = (VkImageAspectFlags)packed[14];
		region.imageSubresource.mipLevel = (uint32_t)packed[11];
		region.imageSubresource.baseArrayLayer = (uint32_t)packed[12];
		region.imageSubresource.layerCount = (uint32_t)packed[13];
		region.imageOffset.x = packed[8];
		region.imageOffset.y = packed[9];
		region.imageOffset.z = packed[10];
		region.imageExtent.width = (uint32_t)packed[0];
		region.imageExtent.height = (uint32_t)packed[1];
		region.imageExtent.depth = (uint32_t)packed[2];
		vkCmdCopyImageToBuffer (commandBuffer, (VkImage)CombineVulkanHandle (imageHigh, imageLow), (VkImageLayout)packed[3],
			(VkBuffer)CombineVulkanHandle (bufferHigh, bufferLow), 1, &region);
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM bool HL_NAME(hl_vk_cmd_copy_image_to_buffer_region) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh,
		int deviceLow, int commandBufferHigh, int commandBufferLow, int imageHigh, int imageLow, int bufferHigh, int bufferLow, hl_varray* state) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		PFN_vkCmdCopyImageToBuffer vkCmdCopyImageToBuffer =
			LIME_VK_DEVICE_PROC (vkCmdCopyImageToBuffer);
		VkCommandBuffer commandBuffer = (VkCommandBuffer)(uintptr_t)CombineVulkanHandle (commandBufferHigh, commandBufferLow);
		std::vector<int> packed = GetHLVulkanIntVector (state);
		if (!vkCmdCopyImageToBuffer || !commandBuffer || packed.size () < 15) return false;

		VkBufferImageCopy region;
		memset (&region, 0, sizeof (region));
		region.bufferOffset = (VkDeviceSize)CombineVulkanHandle (packed[4], packed[5]);
		region.bufferRowLength = (uint32_t)packed[6];
		region.bufferImageHeight = (uint32_t)packed[7];
		region.imageSubresource.aspectMask = (VkImageAspectFlags)packed[14];
		region.imageSubresource.mipLevel = (uint32_t)packed[11];
		region.imageSubresource.baseArrayLayer = (uint32_t)packed[12];
		region.imageSubresource.layerCount = (uint32_t)packed[13];
		region.imageOffset.x = packed[8];
		region.imageOffset.y = packed[9];
		region.imageOffset.z = packed[10];
		region.imageExtent.width = (uint32_t)packed[0];
		region.imageExtent.height = (uint32_t)packed[1];
		region.imageExtent.depth = (uint32_t)packed[2];
		vkCmdCopyImageToBuffer (commandBuffer, (VkImage)CombineVulkanHandle (imageHigh, imageLow), (VkImageLayout)packed[3],
			(VkBuffer)CombineVulkanHandle (bufferHigh, bufferLow), 1, &region);
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif

#ifdef OPENFL_HASHLINK
	HL_PRIM vbyte* HL_NAME(hl_vulkan_renderer_get_last_error) () {

		return hl_copy_bytes ((const vbyte*)lastVulkanRendererError.c_str (), (int)lastVulkanRendererError.size () + 1);

	}
#endif


#ifndef OPENFL_HASHLINK
	bool lime_vk_cmd_pipeline_barrier_image (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow,
		int commandBufferHigh, int commandBufferLow, int imageHigh, int imageLow, value state) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		PFN_vkCmdPipelineBarrier vkCmdPipelineBarrier =
			LIME_VK_DEVICE_PROC (vkCmdPipelineBarrier);
		VkCommandBuffer commandBuffer = (VkCommandBuffer)(uintptr_t)CombineVulkanHandle (commandBufferHigh, commandBufferLow);
		std::vector<int> packed = GetVulkanIntVector (state);
		if (!vkCmdPipelineBarrier || !commandBuffer || packed.size () < 11) return false;

		VkImageMemoryBarrier barrier;
		memset (&barrier, 0, sizeof (barrier));
		barrier.sType = VK_STRUCTURE_TYPE_IMAGE_MEMORY_BARRIER;
		barrier.oldLayout = (VkImageLayout)packed[0];
		barrier.newLayout = (VkImageLayout)packed[1];
		barrier.srcQueueFamilyIndex = VK_QUEUE_FAMILY_IGNORED;
		barrier.dstQueueFamilyIndex = VK_QUEUE_FAMILY_IGNORED;
		barrier.image = (VkImage)CombineVulkanHandle (imageHigh, imageLow);
		barrier.srcAccessMask = (VkAccessFlags)packed[4];
		barrier.dstAccessMask = (VkAccessFlags)packed[5];
		barrier.subresourceRange.aspectMask = (VkImageAspectFlags)packed[6];
		barrier.subresourceRange.baseMipLevel = (uint32_t)packed[7];
		barrier.subresourceRange.levelCount = (uint32_t)packed[8];
		barrier.subresourceRange.baseArrayLayer = (uint32_t)packed[9];
		barrier.subresourceRange.layerCount = (uint32_t)packed[10];

		vkCmdPipelineBarrier (commandBuffer, (VkPipelineStageFlags)packed[2], (VkPipelineStageFlags)packed[3], 0, 0, 0, 0, 0, 1, &barrier);
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM bool HL_NAME(hl_vk_cmd_pipeline_barrier_image) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh,
		int deviceLow, int commandBufferHigh, int commandBufferLow, int imageHigh, int imageLow, hl_varray* state) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		PFN_vkCmdPipelineBarrier vkCmdPipelineBarrier =
			LIME_VK_DEVICE_PROC (vkCmdPipelineBarrier);
		VkCommandBuffer commandBuffer = (VkCommandBuffer)(uintptr_t)CombineVulkanHandle (commandBufferHigh, commandBufferLow);
		std::vector<int> packed = GetHLVulkanIntVector (state);
		if (!vkCmdPipelineBarrier || !commandBuffer || packed.size () < 11) return false;

		VkImageMemoryBarrier barrier;
		memset (&barrier, 0, sizeof (barrier));
		barrier.sType = VK_STRUCTURE_TYPE_IMAGE_MEMORY_BARRIER;
		barrier.oldLayout = (VkImageLayout)packed[0];
		barrier.newLayout = (VkImageLayout)packed[1];
		barrier.srcQueueFamilyIndex = VK_QUEUE_FAMILY_IGNORED;
		barrier.dstQueueFamilyIndex = VK_QUEUE_FAMILY_IGNORED;
		barrier.image = (VkImage)CombineVulkanHandle (imageHigh, imageLow);
		barrier.srcAccessMask = (VkAccessFlags)packed[4];
		barrier.dstAccessMask = (VkAccessFlags)packed[5];
		barrier.subresourceRange.aspectMask = (VkImageAspectFlags)packed[6];
		barrier.subresourceRange.baseMipLevel = (uint32_t)packed[7];
		barrier.subresourceRange.levelCount = (uint32_t)packed[8];
		barrier.subresourceRange.baseArrayLayer = (uint32_t)packed[9];
		barrier.subresourceRange.layerCount = (uint32_t)packed[10];

		vkCmdPipelineBarrier (commandBuffer, (VkPipelineStageFlags)packed[2], (VkPipelineStageFlags)packed[3], 0, 0, 0, 0, 0, 1, &barrier);
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	bool lime_vk_cmd_clear_color_image (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int commandBufferHigh,
		int commandBufferLow, int imageHigh, int imageLow, int layout, int aspectMask, value clear) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		PFN_vkCmdClearColorImage vkCmdClearColorImage =
			LIME_VK_DEVICE_PROC (vkCmdClearColorImage);
		VkCommandBuffer commandBuffer = (VkCommandBuffer)(uintptr_t)CombineVulkanHandle (commandBufferHigh, commandBufferLow);
		std::vector<double> clearValues = GetVulkanDoubleVector (clear);
		if (!vkCmdClearColorImage || !commandBuffer || clearValues.size () < 4) return false;

		VkClearColorValue color;
		color.float32[0] = (float)clearValues[0];
		color.float32[1] = (float)clearValues[1];
		color.float32[2] = (float)clearValues[2];
		color.float32[3] = (float)clearValues[3];
		VkImageSubresourceRange range;
		memset (&range, 0, sizeof (range));
		range.aspectMask = (VkImageAspectFlags)aspectMask;
		range.levelCount = 1;
		range.layerCount = 1;
		vkCmdClearColorImage (commandBuffer, (VkImage)CombineVulkanHandle (imageHigh, imageLow), (VkImageLayout)layout, &color, 1, &range);
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM bool HL_NAME(hl_vk_cmd_clear_color_image) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh,
		int deviceLow, int commandBufferHigh, int commandBufferLow, int imageHigh, int imageLow, int layout, int aspectMask, hl_varray* clear) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		PFN_vkCmdClearColorImage vkCmdClearColorImage =
			LIME_VK_DEVICE_PROC (vkCmdClearColorImage);
		VkCommandBuffer commandBuffer = (VkCommandBuffer)(uintptr_t)CombineVulkanHandle (commandBufferHigh, commandBufferLow);
		std::vector<double> clearValues = GetHLVulkanDoubleVector (clear);
		if (!vkCmdClearColorImage || !commandBuffer || clearValues.size () < 4) return false;

		VkClearColorValue color;
		color.float32[0] = (float)clearValues[0];
		color.float32[1] = (float)clearValues[1];
		color.float32[2] = (float)clearValues[2];
		color.float32[3] = (float)clearValues[3];
		VkImageSubresourceRange range;
		memset (&range, 0, sizeof (range));
		range.aspectMask = (VkImageAspectFlags)aspectMask;
		range.levelCount = 1;
		range.layerCount = 1;
		vkCmdClearColorImage (commandBuffer, (VkImage)CombineVulkanHandle (imageHigh, imageLow), (VkImageLayout)layout, &color, 1, &range);
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	bool lime_vk_cmd_clear_depth_stencil_image (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow,
		int commandBufferHigh, int commandBufferLow, int imageHigh, int imageLow, value state, value clear) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		PFN_vkCmdClearDepthStencilImage vkCmdClearDepthStencilImage =
			LIME_VK_DEVICE_PROC (vkCmdClearDepthStencilImage);
		VkCommandBuffer commandBuffer = (VkCommandBuffer)(uintptr_t)CombineVulkanHandle (commandBufferHigh, commandBufferLow);
		std::vector<int> packed = GetVulkanIntVector (state);
		std::vector<double> clearValues = GetVulkanDoubleVector (clear);
		if (!vkCmdClearDepthStencilImage || !commandBuffer || packed.size () < 7 || clearValues.size () < 1) return false;

		VkClearDepthStencilValue depthStencil;
		depthStencil.depth = (float)clearValues[0];
		depthStencil.stencil = (uint32_t)packed[1];
		VkImageSubresourceRange range;
		memset (&range, 0, sizeof (range));
		range.aspectMask = (VkImageAspectFlags)packed[2];
		range.baseMipLevel = (uint32_t)packed[3];
		range.levelCount = (uint32_t)packed[4];
		range.baseArrayLayer = (uint32_t)packed[5];
		range.layerCount = (uint32_t)packed[6];
		vkCmdClearDepthStencilImage (commandBuffer, (VkImage)CombineVulkanHandle (imageHigh, imageLow), (VkImageLayout)packed[0],
			&depthStencil, 1, &range);
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM bool HL_NAME(hl_vk_cmd_clear_depth_stencil_image) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh,
		int deviceLow, int commandBufferHigh, int commandBufferLow, int imageHigh, int imageLow, hl_varray* state, hl_varray* clear) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		PFN_vkCmdClearDepthStencilImage vkCmdClearDepthStencilImage =
			LIME_VK_DEVICE_PROC (vkCmdClearDepthStencilImage);
		VkCommandBuffer commandBuffer = (VkCommandBuffer)(uintptr_t)CombineVulkanHandle (commandBufferHigh, commandBufferLow);
		std::vector<int> packed = GetHLVulkanIntVector (state);
		std::vector<double> clearValues = GetHLVulkanDoubleVector (clear);
		if (!vkCmdClearDepthStencilImage || !commandBuffer || packed.size () < 7 || clearValues.size () < 1) return false;

		VkClearDepthStencilValue depthStencil;
		depthStencil.depth = (float)clearValues[0];
		depthStencil.stencil = (uint32_t)packed[1];
		VkImageSubresourceRange range;
		memset (&range, 0, sizeof (range));
		range.aspectMask = (VkImageAspectFlags)packed[2];
		range.baseMipLevel = (uint32_t)packed[3];
		range.levelCount = (uint32_t)packed[4];
		range.baseArrayLayer = (uint32_t)packed[5];
		range.layerCount = (uint32_t)packed[6];
		vkCmdClearDepthStencilImage (commandBuffer, (VkImage)CombineVulkanHandle (imageHigh, imageLow), (VkImageLayout)packed[0],
			&depthStencil, 1, &range);
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	bool lime_vk_cmd_clear_attachments (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int commandBufferHigh,
		int commandBufferLow, value state, value clear) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		PFN_vkCmdClearAttachments vkCmdClearAttachments =
			LIME_VK_DEVICE_PROC (vkCmdClearAttachments);
		VkCommandBuffer commandBuffer = (VkCommandBuffer)(uintptr_t)CombineVulkanHandle (commandBufferHigh, commandBufferLow);
		std::vector<int> packed = GetVulkanIntVector (state);
		std::vector<double> clearValues = GetVulkanDoubleVector (clear);
		if (!vkCmdClearAttachments || !commandBuffer || packed.size () < 8 || clearValues.size () < 5) return false;

		VkClearAttachment attachments[2];
		memset (attachments, 0, sizeof (attachments));
		uint32_t attachmentCount = 0;

		if (packed[0] != 0) {

			attachments[attachmentCount].aspectMask = VK_IMAGE_ASPECT_COLOR_BIT;
			attachments[attachmentCount].colorAttachment = 0;
			attachments[attachmentCount].clearValue.color.float32[0] = (float)clearValues[0];
			attachments[attachmentCount].clearValue.color.float32[1] = (float)clearValues[1];
			attachments[attachmentCount].clearValue.color.float32[2] = (float)clearValues[2];
			attachments[attachmentCount].clearValue.color.float32[3] = (float)clearValues[3];
			attachmentCount++;

		}

		if (packed[1] != 0 || packed[2] != 0) {

			attachments[attachmentCount].aspectMask = 0;
			if (packed[1] != 0) attachments[attachmentCount].aspectMask |= VK_IMAGE_ASPECT_DEPTH_BIT;
			if (packed[2] != 0) attachments[attachmentCount].aspectMask |= VK_IMAGE_ASPECT_STENCIL_BIT;
			attachments[attachmentCount].clearValue.depthStencil.depth = (float)clearValues[4];
			attachments[attachmentCount].clearValue.depthStencil.stencil = (uint32_t)packed[7];
			attachmentCount++;

		}

		if (attachmentCount == 0) return true;

		VkClearRect rect;
		memset (&rect, 0, sizeof (rect));
		rect.rect.offset.x = packed[3];
		rect.rect.offset.y = packed[4];
		rect.rect.extent.width = (uint32_t)packed[5];
		rect.rect.extent.height = (uint32_t)packed[6];
		rect.baseArrayLayer = 0;
		rect.layerCount = 1;
		vkCmdClearAttachments (commandBuffer, attachmentCount, attachments, 1, &rect);
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM bool HL_NAME(hl_vk_cmd_clear_attachments) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow,
		int commandBufferHigh, int commandBufferLow, hl_varray* state, hl_varray* clear) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		PFN_vkCmdClearAttachments vkCmdClearAttachments =
			LIME_VK_DEVICE_PROC (vkCmdClearAttachments);
		VkCommandBuffer commandBuffer = (VkCommandBuffer)(uintptr_t)CombineVulkanHandle (commandBufferHigh, commandBufferLow);
		std::vector<int> packed = GetHLVulkanIntVector (state);
		std::vector<double> clearValues = GetHLVulkanDoubleVector (clear);
		if (!vkCmdClearAttachments || !commandBuffer || packed.size () < 8 || clearValues.size () < 5) return false;

		VkClearAttachment attachments[2];
		memset (attachments, 0, sizeof (attachments));
		uint32_t attachmentCount = 0;

		if (packed[0] != 0) {

			attachments[attachmentCount].aspectMask = VK_IMAGE_ASPECT_COLOR_BIT;
			attachments[attachmentCount].colorAttachment = 0;
			attachments[attachmentCount].clearValue.color.float32[0] = (float)clearValues[0];
			attachments[attachmentCount].clearValue.color.float32[1] = (float)clearValues[1];
			attachments[attachmentCount].clearValue.color.float32[2] = (float)clearValues[2];
			attachments[attachmentCount].clearValue.color.float32[3] = (float)clearValues[3];
			attachmentCount++;

		}

		if (packed[1] != 0 || packed[2] != 0) {

			attachments[attachmentCount].aspectMask = 0;
			if (packed[1] != 0) attachments[attachmentCount].aspectMask |= VK_IMAGE_ASPECT_DEPTH_BIT;
			if (packed[2] != 0) attachments[attachmentCount].aspectMask |= VK_IMAGE_ASPECT_STENCIL_BIT;
			attachments[attachmentCount].clearValue.depthStencil.depth = (float)clearValues[4];
			attachments[attachmentCount].clearValue.depthStencil.stencil = (uint32_t)packed[7];
			attachmentCount++;

		}

		if (attachmentCount == 0) return true;

		VkClearRect rect;
		memset (&rect, 0, sizeof (rect));
		rect.rect.offset.x = packed[3];
		rect.rect.offset.y = packed[4];
		rect.rect.extent.width = (uint32_t)packed[5];
		rect.rect.extent.height = (uint32_t)packed[6];
		rect.baseArrayLayer = 0;
		rect.layerCount = 1;
		vkCmdClearAttachments (commandBuffer, attachmentCount, attachments, 1, &rect);
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	bool lime_vk_cmd_blit_image (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int commandBufferHigh,
		int commandBufferLow, int sourceHigh, int sourceLow, int destinationHigh, int destinationLow, value state) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		PFN_vkCmdBlitImage vkCmdBlitImage = LIME_VK_DEVICE_PROC (vkCmdBlitImage);
		VkCommandBuffer commandBuffer = (VkCommandBuffer)(uintptr_t)CombineVulkanHandle (commandBufferHigh, commandBufferLow);
		std::vector<int> packed = GetVulkanIntVector (state);
		if (!vkCmdBlitImage || !commandBuffer || packed.size () < 21) return false;

		VkImageBlit blit;
		memset (&blit, 0, sizeof (blit));
		blit.srcOffsets[0].x = packed[0];
		blit.srcOffsets[0].y = packed[1];
		blit.srcOffsets[0].z = packed[2];
		blit.srcOffsets[1].x = packed[3];
		blit.srcOffsets[1].y = packed[4];
		blit.srcOffsets[1].z = packed[5];
		blit.dstOffsets[0].x = packed[6];
		blit.dstOffsets[0].y = packed[7];
		blit.dstOffsets[0].z = packed[8];
		blit.dstOffsets[1].x = packed[9];
		blit.dstOffsets[1].y = packed[10];
		blit.dstOffsets[1].z = packed[11];
		int sourceLayout = packed[12];
		int destinationLayout = packed[13];
		int filter = packed[14];
		blit.srcSubresource.mipLevel = (uint32_t)packed[15];
		blit.dstSubresource.mipLevel = (uint32_t)packed[16];
		blit.srcSubresource.baseArrayLayer = (uint32_t)packed[17];
		blit.dstSubresource.baseArrayLayer = (uint32_t)packed[18];
		blit.srcSubresource.layerCount = (uint32_t)packed[19];
		blit.dstSubresource.layerCount = (uint32_t)packed[19];
		blit.srcSubresource.aspectMask = (VkImageAspectFlags)packed[20];
		blit.dstSubresource.aspectMask = (VkImageAspectFlags)packed[20];
		vkCmdBlitImage (commandBuffer, (VkImage)CombineVulkanHandle (sourceHigh, sourceLow), (VkImageLayout)sourceLayout,
			(VkImage)CombineVulkanHandle (destinationHigh, destinationLow), (VkImageLayout)destinationLayout, 1, &blit,
			(VkFilter)filter);
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM bool HL_NAME(hl_vk_cmd_blit_image) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow,
		int commandBufferHigh, int commandBufferLow, int sourceHigh, int sourceLow, int destinationHigh, int destinationLow, hl_varray* state) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		PFN_vkCmdBlitImage vkCmdBlitImage = LIME_VK_DEVICE_PROC (vkCmdBlitImage);
		VkCommandBuffer commandBuffer = (VkCommandBuffer)(uintptr_t)CombineVulkanHandle (commandBufferHigh, commandBufferLow);
		std::vector<int> packed = GetHLVulkanIntVector (state);
		if (!vkCmdBlitImage || !commandBuffer || packed.size () < 21) return false;

		VkImageBlit blit;
		memset (&blit, 0, sizeof (blit));
		blit.srcOffsets[0].x = packed[0];
		blit.srcOffsets[0].y = packed[1];
		blit.srcOffsets[0].z = packed[2];
		blit.srcOffsets[1].x = packed[3];
		blit.srcOffsets[1].y = packed[4];
		blit.srcOffsets[1].z = packed[5];
		blit.dstOffsets[0].x = packed[6];
		blit.dstOffsets[0].y = packed[7];
		blit.dstOffsets[0].z = packed[8];
		blit.dstOffsets[1].x = packed[9];
		blit.dstOffsets[1].y = packed[10];
		blit.dstOffsets[1].z = packed[11];
		int sourceLayout = packed[12];
		int destinationLayout = packed[13];
		int filter = packed[14];
		blit.srcSubresource.mipLevel = (uint32_t)packed[15];
		blit.dstSubresource.mipLevel = (uint32_t)packed[16];
		blit.srcSubresource.baseArrayLayer = (uint32_t)packed[17];
		blit.dstSubresource.baseArrayLayer = (uint32_t)packed[18];
		blit.srcSubresource.layerCount = (uint32_t)packed[19];
		blit.dstSubresource.layerCount = (uint32_t)packed[19];
		blit.srcSubresource.aspectMask = (VkImageAspectFlags)packed[20];
		blit.dstSubresource.aspectMask = (VkImageAspectFlags)packed[20];
		vkCmdBlitImage (commandBuffer, (VkImage)CombineVulkanHandle (sourceHigh, sourceLow), (VkImageLayout)sourceLayout,
			(VkImage)CombineVulkanHandle (destinationHigh, destinationLow), (VkImageLayout)destinationLayout, 1, &blit,
			(VkFilter)filter);
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	bool lime_vk_cmd_push_constants (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int commandBufferHigh,
		int commandBufferLow, int layoutHigh, int layoutLow, value state, value bytes) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)val_data (window);
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		PFN_vkCmdPushConstants vkCmdPushConstants =
			LIME_VK_DEVICE_PROC (vkCmdPushConstants);
		VkCommandBuffer commandBuffer = (VkCommandBuffer)(uintptr_t)CombineVulkanHandle (commandBufferHigh, commandBufferLow);
		VkPipelineLayout layout = (VkPipelineLayout)CombineVulkanHandle (layoutHigh, layoutLow);
		std::vector<int> packed = GetVulkanIntVector (state);
		Bytes data (bytes);
		if (!vkCmdPushConstants || !commandBuffer || !layout || !data.b || packed.size () < 4) return false;
		if (packed[2] < 0 || packed[3] < 0 || packed[2] + packed[3] > data.length) return false;

		vkCmdPushConstants (commandBuffer, layout, (VkShaderStageFlags)packed[0], (uint32_t)packed[1], (uint32_t)packed[3], data.b + packed[2]);
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM bool HL_NAME(hl_vk_cmd_push_constants) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow,
		int commandBufferHigh, int commandBufferLow, int layoutHigh, int layoutLow, hl_varray* state, Bytes* bytes) {

#ifdef LIME_VULKAN
		Window* targetWindow = (Window*)window->ptr;
		VkInstance instance = (VkInstance)(uintptr_t)CombineVulkanHandle (instanceHigh, instanceLow);
		VkDevice device = (VkDevice)(uintptr_t)CombineVulkanHandle (deviceHigh, deviceLow);
		PFN_vkCmdPushConstants vkCmdPushConstants =
			LIME_VK_DEVICE_PROC (vkCmdPushConstants);
		VkCommandBuffer commandBuffer = (VkCommandBuffer)(uintptr_t)CombineVulkanHandle (commandBufferHigh, commandBufferLow);
		VkPipelineLayout layout = (VkPipelineLayout)CombineVulkanHandle (layoutHigh, layoutLow);
		std::vector<int> packed = GetHLVulkanIntVector (state);
		if (!vkCmdPushConstants || !commandBuffer || !layout || !bytes || !bytes->b || packed.size () < 4) return false;
		if (packed[2] < 0 || packed[3] < 0 || packed[2] + packed[3] > bytes->length) return false;

		vkCmdPushConstants (commandBuffer, layout, (VkShaderStageFlags)packed[0], (uint32_t)packed[1], (uint32_t)packed[3], bytes->b + packed[2]);
		return true;
#else
		lastVKError = "Lime was built without lime-vulkan support";
		return false;
#endif

	}
#endif


#ifndef OPENFL_HASHLINK
	bool lime_vulkan_renderer_set_overlay (value handle, value bytes, int width, int height, int x, int y) {

		if (val_is_null (handle)) return false;
		VulkanRenderer* renderer = (VulkanRenderer*)val_data (handle);
		Bytes data (bytes);
		bool result = renderer->SetOverlay (data.b, data.b ? (size_t)data.length : 0, width, height, x, y);
		lastVulkanRendererError = renderer->GetLastError ();
		return result;

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM bool HL_NAME(hl_vulkan_renderer_set_overlay) (HL_CFFIPointer* handle, Bytes* bytes, int width, int height, int x, int y) {

		if (!handle || !handle->ptr) return false;
		VulkanRenderer* renderer = (VulkanRenderer*)handle->ptr;
		bool result = renderer->SetOverlay (bytes ? bytes->b : 0, bytes && bytes->b ? (size_t)bytes->length : 0, width, height, x, y);
		lastVulkanRendererError = renderer->GetLastError ();
		return result;

	}
#endif


#ifndef OPENFL_HASHLINK
	bool lime_vulkan_renderer_clear_overlay (value handle) {

		if (val_is_null (handle)) return false;
		VulkanRenderer* renderer = (VulkanRenderer*)val_data (handle);
		bool result = renderer->ClearOverlay ();
		lastVulkanRendererError = renderer->GetLastError ();
		return result;

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM bool HL_NAME(hl_vulkan_renderer_clear_overlay) (HL_CFFIPointer* handle) {

		if (!handle || !handle->ptr) return false;
		VulkanRenderer* renderer = (VulkanRenderer*)handle->ptr;
		bool result = renderer->ClearOverlay ();
		lastVulkanRendererError = renderer->GetLastError ();
		return result;

	}
#endif


#ifndef OPENFL_HASHLINK
	bool lime_vulkan_renderer_render (value handle, double red, double green, double blue, double alpha) {

		if (val_is_null (handle)) return false;
		VulkanRenderer* renderer = (VulkanRenderer*)val_data (handle);
		bool result = renderer->Render (red, green, blue, alpha);
		lastVulkanRendererError = renderer->GetLastError ();
		return result;

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM bool HL_NAME(hl_vulkan_renderer_render) (HL_CFFIPointer* handle, double red, double green, double blue, double alpha) {

		if (!handle || !handle->ptr) return false;
		VulkanRenderer* renderer = (VulkanRenderer*)handle->ptr;
		bool result = renderer->Render (red, green, blue, alpha);
		lastVulkanRendererError = renderer->GetLastError ();
		return result;

	}
#endif


#ifndef OPENFL_HASHLINK
	bool lime_vulkan_renderer_resize (value handle) {

		if (val_is_null (handle)) return false;
		VulkanRenderer* renderer = (VulkanRenderer*)val_data (handle);
		bool result = renderer->Resize ();
		lastVulkanRendererError = renderer->GetLastError ();
		return result;

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM bool HL_NAME(hl_vulkan_renderer_resize) (HL_CFFIPointer* handle) {

		if (!handle || !handle->ptr) return false;
		VulkanRenderer* renderer = (VulkanRenderer*)handle->ptr;
		bool result = renderer->Resize ();
		lastVulkanRendererError = renderer->GetLastError ();
		return result;

	}
#endif
#else
	static inline bool LimeVulkanUnavailableBool () {

		lastVKError = "Lime was built without lime-vulkan support";
		return false;

	}


	static inline value LimeVulkanUnavailableValue () {

		lastVKError = "Lime was built without lime-vulkan support";
		return alloc_null ();

	}


#ifdef OPENFL_HASHLINK
	static inline vdynamic* HLLimeVulkanUnavailableValue () {

		lastVKError = "Lime was built without lime-vulkan support";
		return 0;

	}
#endif


	static inline void LimeVulkanUnavailableVoid () {

		lastVKError = "Lime was built without lime-vulkan support";

	}


#ifndef OPENFL_HASHLINK
	bool lime_vk_update_descriptor_set_buffer (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int setHigh,
		int setLow, int binding, int descriptorType, int bufferHigh, int bufferLow, int offset, int range) {

		return LimeVulkanUnavailableBool ();

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM bool HL_NAME(hl_vk_update_descriptor_set_buffer) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh,
		int deviceLow, int setHigh, int setLow, int binding, int descriptorType, int bufferHigh, int bufferLow, int offset, int range) {

		return LimeVulkanUnavailableBool ();

	}
#endif


#ifndef OPENFL_HASHLINK
	bool lime_vk_update_descriptor_sets (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, value writes) {

		return LimeVulkanUnavailableBool ();

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM bool HL_NAME(hl_vk_update_descriptor_sets) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh,
		int deviceLow, hl_varray* writes) {

		return LimeVulkanUnavailableBool ();

	}
#endif


#ifndef OPENFL_HASHLINK
	value lime_vk_create_pipeline_layout (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, value setLayouts,
		int pushConstantStages, int pushConstantSize) {

		return LimeVulkanUnavailableValue ();

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM vdynamic* HL_NAME(hl_vk_create_pipeline_layout) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh,
		int deviceLow, hl_varray* setLayouts, int pushConstantStages, int pushConstantSize) {

		return HLLimeVulkanUnavailableValue ();

	}
#endif


#ifndef OPENFL_HASHLINK
	void lime_vk_destroy_pipeline_layout (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int layoutHigh,
		int layoutLow) {

		LimeVulkanUnavailableVoid ();

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM void HL_NAME(hl_vk_destroy_pipeline_layout) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh,
		int deviceLow, int layoutHigh, int layoutLow) {

		LimeVulkanUnavailableVoid ();

	}
#endif


#ifndef OPENFL_HASHLINK
	value lime_vk_create_pipeline_cache (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, value bytes, int byteOffset,
		int byteLength) {

		return LimeVulkanUnavailableValue ();

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM vdynamic* HL_NAME(hl_vk_create_pipeline_cache) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh,
		int deviceLow, Bytes* bytes, int byteOffset, int byteLength) {

		return HLLimeVulkanUnavailableValue ();

	}
#endif


#ifndef OPENFL_HASHLINK
	void lime_vk_destroy_pipeline_cache (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int cacheHigh,
		int cacheLow) {

		LimeVulkanUnavailableVoid ();

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM void HL_NAME(hl_vk_destroy_pipeline_cache) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh,
		int deviceLow, int cacheHigh, int cacheLow) {

		LimeVulkanUnavailableVoid ();

	}
#endif


#ifndef OPENFL_HASHLINK
	bool lime_vk_get_pipeline_cache_data (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int cacheHigh,
		int cacheLow, value bytes) {

		return LimeVulkanUnavailableBool ();

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM bool HL_NAME(hl_vk_get_pipeline_cache_data) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh,
		int deviceLow, int cacheHigh, int cacheLow, Bytes* bytes) {

		return LimeVulkanUnavailableBool ();

	}
#endif


#ifndef OPENFL_HASHLINK
	value lime_vk_create_graphics_pipeline (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int renderPassHigh,
		int renderPassLow, int layoutHigh, int layoutLow, int vertexShaderHigh, int vertexShaderLow, int fragmentShaderHigh, int fragmentShaderLow,
		value state) {

		return LimeVulkanUnavailableValue ();

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM vdynamic* HL_NAME(hl_vk_create_graphics_pipeline) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh,
		int deviceLow, int renderPassHigh, int renderPassLow, int layoutHigh, int layoutLow, int vertexShaderHigh, int vertexShaderLow,
		int fragmentShaderHigh, int fragmentShaderLow, hl_varray* state) {

		return HLLimeVulkanUnavailableValue ();

	}
#endif


#ifndef OPENFL_HASHLINK
	void lime_vk_destroy_pipeline (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int pipelineHigh,
		int pipelineLow) {

		LimeVulkanUnavailableVoid ();

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM void HL_NAME(hl_vk_destroy_pipeline) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow,
		int pipelineHigh, int pipelineLow) {

		LimeVulkanUnavailableVoid ();

	}
#endif


#ifndef OPENFL_HASHLINK
	bool lime_vk_queue_submit_synced (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int queueHigh,
		int queueLow, int commandBufferHigh, int commandBufferLow, value state) {

		return LimeVulkanUnavailableBool ();

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM bool HL_NAME(hl_vk_queue_submit_synced) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow,
		int queueHigh, int queueLow, int commandBufferHigh, int commandBufferLow, hl_varray* state) {

		return LimeVulkanUnavailableBool ();

	}
#endif


#ifndef OPENFL_HASHLINK
	bool lime_vk_cmd_begin_render_pass (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int commandBufferHigh,
		int commandBufferLow, int renderPassHigh, int renderPassLow, int framebufferHigh, int framebufferLow, value state, value clear) {

		return LimeVulkanUnavailableBool ();

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM bool HL_NAME(hl_vk_cmd_begin_render_pass) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh,
		int deviceLow, int commandBufferHigh, int commandBufferLow, int renderPassHigh, int renderPassLow, int framebufferHigh, int framebufferLow,
		hl_varray* state, hl_varray* clear) {

		return LimeVulkanUnavailableBool ();

	}
#endif


#ifndef OPENFL_HASHLINK
	bool lime_vk_cmd_end_render_pass (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int commandBufferHigh,
		int commandBufferLow) {

		return LimeVulkanUnavailableBool ();

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM bool HL_NAME(hl_vk_cmd_end_render_pass) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh,
		int deviceLow, int commandBufferHigh, int commandBufferLow) {

		return LimeVulkanUnavailableBool ();

	}
#endif


#ifndef OPENFL_HASHLINK
	bool lime_vk_cmd_bind_pipeline (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int commandBufferHigh,
		int commandBufferLow, int pipelineHigh, int pipelineLow, int bindPoint) {

		return LimeVulkanUnavailableBool ();

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM bool HL_NAME(hl_vk_cmd_bind_pipeline) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow,
		int commandBufferHigh, int commandBufferLow, int pipelineHigh, int pipelineLow, int bindPoint) {

		return LimeVulkanUnavailableBool ();

	}
#endif


#ifndef OPENFL_HASHLINK
	bool lime_vk_cmd_bind_descriptor_set (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int commandBufferHigh,
		int commandBufferLow, int layoutHigh, int layoutLow, int setHigh, int setLow, int bindPoint, int firstSet) {

		return LimeVulkanUnavailableBool ();

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM bool HL_NAME(hl_vk_cmd_bind_descriptor_set) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh,
		int deviceLow, int commandBufferHigh, int commandBufferLow, int layoutHigh, int layoutLow, int setHigh, int setLow, int bindPoint,
		int firstSet) {

		return LimeVulkanUnavailableBool ();

	}
#endif


#ifndef OPENFL_HASHLINK
	bool lime_vk_cmd_bind_descriptor_set_ex (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow,
		int commandBufferHigh, int commandBufferLow, int layoutHigh, int layoutLow, int setHigh, int setLow, value state) {

		return LimeVulkanUnavailableBool ();

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM bool HL_NAME(hl_vk_cmd_bind_descriptor_set_ex) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh,
		int deviceLow, int commandBufferHigh, int commandBufferLow, int layoutHigh, int layoutLow, int setHigh, int setLow, hl_varray* state) {

		return LimeVulkanUnavailableBool ();

	}
#endif


#ifndef OPENFL_HASHLINK
	bool lime_vk_cmd_bind_descriptor_set_dynamic_offset (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow,
		int commandBufferHigh, int commandBufferLow, int layoutHigh, int layoutLow, int setHigh, int setLow, int dynamicOffset, int firstSet,
		int bindPoint) {

		return LimeVulkanUnavailableBool ();

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM bool HL_NAME(hl_vk_cmd_bind_descriptor_set_dynamic_offset) (HL_CFFIPointer* window, int instanceHigh, int instanceLow,
		int deviceHigh, int deviceLow, int commandBufferHigh, int commandBufferLow, int layoutHigh, int layoutLow, int setHigh, int setLow,
		int dynamicOffset, int firstSet, int bindPoint) {

		return LimeVulkanUnavailableBool ();

	}
#endif


#ifndef OPENFL_HASHLINK
	bool lime_vk_cmd_bind_vertex_buffer (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int commandBufferHigh,
		int commandBufferLow, int bufferHigh, int bufferLow, int binding, int offsetHigh, int offsetLow) {

		return LimeVulkanUnavailableBool ();

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM bool HL_NAME(hl_vk_cmd_bind_vertex_buffer) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh,
		int deviceLow, int commandBufferHigh, int commandBufferLow, int bufferHigh, int bufferLow, int binding, int offsetHigh, int offsetLow) {

		return LimeVulkanUnavailableBool ();

	}
#endif


#ifndef OPENFL_HASHLINK
	bool lime_vk_cmd_bind_index_buffer (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int commandBufferHigh,
		int commandBufferLow, int bufferHigh, int bufferLow, int offsetHigh, int offsetLow, int indexType) {

		return LimeVulkanUnavailableBool ();

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM bool HL_NAME(hl_vk_cmd_bind_index_buffer) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh,
		int deviceLow, int commandBufferHigh, int commandBufferLow, int bufferHigh, int bufferLow, int offsetHigh, int offsetLow, int indexType) {

		return LimeVulkanUnavailableBool ();

	}
#endif


#ifndef OPENFL_HASHLINK
	bool lime_vk_cmd_set_viewport (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int commandBufferHigh,
		int commandBufferLow, double x, double y, double width, double height, double minDepth, double maxDepth) {

		return LimeVulkanUnavailableBool ();

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM bool HL_NAME(hl_vk_cmd_set_viewport) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow,
		int commandBufferHigh, int commandBufferLow, double x, double y, double width, double height, double minDepth, double maxDepth) {

		return LimeVulkanUnavailableBool ();

	}
#endif


#ifndef OPENFL_HASHLINK
	bool lime_vk_cmd_set_scissor (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int commandBufferHigh,
		int commandBufferLow, int x, int y, int width, int height) {

		return LimeVulkanUnavailableBool ();

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM bool HL_NAME(hl_vk_cmd_set_scissor) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow,
		int commandBufferHigh, int commandBufferLow, int x, int y, int width, int height) {

		return LimeVulkanUnavailableBool ();

	}
#endif


#ifndef OPENFL_HASHLINK
	bool lime_vk_cmd_draw (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int commandBufferHigh,
		int commandBufferLow, int vertexCount, int instanceCount, int firstVertex, int firstInstance) {

		return LimeVulkanUnavailableBool ();

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM bool HL_NAME(hl_vk_cmd_draw) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow,
		int commandBufferHigh, int commandBufferLow, int vertexCount, int instanceCount, int firstVertex, int firstInstance) {

		return LimeVulkanUnavailableBool ();

	}
#endif


#ifndef OPENFL_HASHLINK
	bool lime_vk_cmd_draw_indexed (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int commandBufferHigh,
		int commandBufferLow, int indexCount, int instanceCount, int firstIndex, int vertexOffset, int firstInstance) {

		return LimeVulkanUnavailableBool ();

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM bool HL_NAME(hl_vk_cmd_draw_indexed) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow,
		int commandBufferHigh, int commandBufferLow, int indexCount, int instanceCount, int firstIndex, int vertexOffset, int firstInstance) {

		return LimeVulkanUnavailableBool ();

	}
#endif


#ifndef OPENFL_HASHLINK
	bool lime_vk_cmd_draw_indirect (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int commandBufferHigh,
		int commandBufferLow, int bufferHigh, int bufferLow, int offsetHigh, int offsetLow, int drawCount, int stride) {

		return LimeVulkanUnavailableBool ();

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM bool HL_NAME(hl_vk_cmd_draw_indirect) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow,
		int commandBufferHigh, int commandBufferLow, int bufferHigh, int bufferLow, int offsetHigh, int offsetLow, int drawCount, int stride) {

		return LimeVulkanUnavailableBool ();

	}
#endif


#ifndef OPENFL_HASHLINK
	bool lime_vk_cmd_draw_indexed_indirect (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow,
		int commandBufferHigh, int commandBufferLow, int bufferHigh, int bufferLow, int offsetHigh, int offsetLow, int drawCount, int stride) {

		return LimeVulkanUnavailableBool ();

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM bool HL_NAME(hl_vk_cmd_draw_indexed_indirect) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh,
		int deviceLow, int commandBufferHigh, int commandBufferLow, int bufferHigh, int bufferLow, int offsetHigh, int offsetLow, int drawCount,
		int stride) {

		return LimeVulkanUnavailableBool ();

	}
#endif


#ifndef OPENFL_HASHLINK
	bool lime_vk_cmd_copy_buffer (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int commandBufferHigh,
		int commandBufferLow, int sourceHigh, int sourceLow, int destinationHigh, int destinationLow, value state) {

		return LimeVulkanUnavailableBool ();

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM bool HL_NAME(hl_vk_cmd_copy_buffer) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow,
		int commandBufferHigh, int commandBufferLow, int sourceHigh, int sourceLow, int destinationHigh, int destinationLow, hl_varray* state) {

		return LimeVulkanUnavailableBool ();

	}
#endif

#ifndef OPENFL_HASHLINK
	bool lime_vk_cmd_copy_buffer_to_image_region (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow,
		int commandBufferHigh, int commandBufferLow, int bufferHigh, int bufferLow, int imageHigh, int imageLow, value state) {

		return LimeVulkanUnavailableBool ();

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM bool HL_NAME(hl_vk_cmd_copy_buffer_to_image_region) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh,
		int deviceLow, int commandBufferHigh, int commandBufferLow, int bufferHigh, int bufferLow, int imageHigh, int imageLow, hl_varray* state) {

		return LimeVulkanUnavailableBool ();

	}
#endif


#ifndef OPENFL_HASHLINK
	bool lime_vk_cmd_copy_image_to_buffer_region (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow,
		int commandBufferHigh, int commandBufferLow, int imageHigh, int imageLow, int bufferHigh, int bufferLow, value state) {

		return LimeVulkanUnavailableBool ();

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM bool HL_NAME(hl_vk_cmd_copy_image_to_buffer_region) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh,
		int deviceLow, int commandBufferHigh, int commandBufferLow, int imageHigh, int imageLow, int bufferHigh, int bufferLow, hl_varray* state) {

		return LimeVulkanUnavailableBool ();

	}
#endif


#ifndef OPENFL_HASHLINK
	bool lime_vk_cmd_pipeline_barrier_image (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow,
		int commandBufferHigh, int commandBufferLow, int imageHigh, int imageLow, value state) {

		return LimeVulkanUnavailableBool ();

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM bool HL_NAME(hl_vk_cmd_pipeline_barrier_image) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh,
		int deviceLow, int commandBufferHigh, int commandBufferLow, int imageHigh, int imageLow, hl_varray* state) {

		return LimeVulkanUnavailableBool ();

	}
#endif


#ifndef OPENFL_HASHLINK
	bool lime_vk_cmd_clear_color_image (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int commandBufferHigh,
		int commandBufferLow, int imageHigh, int imageLow, int layout, int aspectMask, value clear) {

		return LimeVulkanUnavailableBool ();

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM bool HL_NAME(hl_vk_cmd_clear_color_image) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh,
		int deviceLow, int commandBufferHigh, int commandBufferLow, int imageHigh, int imageLow, int layout, int aspectMask, hl_varray* clear) {

		return LimeVulkanUnavailableBool ();

	}
#endif


#ifndef OPENFL_HASHLINK
	bool lime_vk_cmd_clear_depth_stencil_image (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow,
		int commandBufferHigh, int commandBufferLow, int imageHigh, int imageLow, value state, value clear) {

		return LimeVulkanUnavailableBool ();

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM bool HL_NAME(hl_vk_cmd_clear_depth_stencil_image) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh,
		int deviceLow, int commandBufferHigh, int commandBufferLow, int imageHigh, int imageLow, hl_varray* state, hl_varray* clear) {

		return LimeVulkanUnavailableBool ();

	}
#endif


#ifndef OPENFL_HASHLINK
	bool lime_vk_cmd_clear_attachments (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int commandBufferHigh,
		int commandBufferLow, value state, value clear) {

		return LimeVulkanUnavailableBool ();

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM bool HL_NAME(hl_vk_cmd_clear_attachments) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh,
		int deviceLow, int commandBufferHigh, int commandBufferLow, hl_varray* state, hl_varray* clear) {

		return LimeVulkanUnavailableBool ();

	}
#endif


#ifndef OPENFL_HASHLINK
	bool lime_vk_cmd_blit_image (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int commandBufferHigh,
		int commandBufferLow, int sourceHigh, int sourceLow, int destinationHigh, int destinationLow, value state) {

		return LimeVulkanUnavailableBool ();

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM bool HL_NAME(hl_vk_cmd_blit_image) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow,
		int commandBufferHigh, int commandBufferLow, int sourceHigh, int sourceLow, int destinationHigh, int destinationLow, hl_varray* state) {

		return LimeVulkanUnavailableBool ();

	}
#endif


#ifndef OPENFL_HASHLINK
	bool lime_vk_cmd_push_constants (value window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow, int commandBufferHigh,
		int commandBufferLow, int layoutHigh, int layoutLow, value state, value bytes) {

		return LimeVulkanUnavailableBool ();

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM bool HL_NAME(hl_vk_cmd_push_constants) (HL_CFFIPointer* window, int instanceHigh, int instanceLow, int deviceHigh, int deviceLow,
		int commandBufferHigh, int commandBufferLow, int layoutHigh, int layoutLow, hl_varray* state, Bytes* bytes) {

		return LimeVulkanUnavailableBool ();

	}
#endif


#ifndef OPENFL_HASHLINK
	value lime_vulkan_renderer_create (value window, HxString applicationName) {

		lastVulkanRendererError = "Lime was built without lime-vulkan support";
		return alloc_null ();

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM HL_CFFIPointer* HL_NAME(hl_vulkan_renderer_create) (HL_CFFIPointer* window, hl_vstring* applicationName) {

		lastVulkanRendererError = "Lime was built without lime-vulkan support";
		return 0;

	}
#endif


#ifndef OPENFL_HASHLINK
	void lime_vulkan_renderer_destroy (value handle) {}


	HL_PRIM void HL_NAME(hl_vulkan_renderer_destroy) (HL_CFFIPointer* handle) {}


	value lime_vulkan_renderer_get_info (value handle) {

		return alloc_string ("");

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM vbyte* HL_NAME(hl_vulkan_renderer_get_info) (HL_CFFIPointer* handle) {

		return hl_copy_bytes ((const vbyte*)"", 1);

	}
#endif


#ifndef OPENFL_HASHLINK
	value lime_vulkan_renderer_get_last_error () {

		return alloc_string (lastVulkanRendererError.c_str ());

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM vbyte* HL_NAME(hl_vulkan_renderer_get_last_error) () {

		return hl_copy_bytes ((const vbyte*)lastVulkanRendererError.c_str (), (int)lastVulkanRendererError.size () + 1);

	}
#endif


#ifndef OPENFL_HASHLINK
	bool lime_vulkan_renderer_set_overlay (value handle, value bytes, int width, int height, int x, int y) {

		lastVulkanRendererError = "Lime was built without lime-vulkan support";
		return false;

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM bool HL_NAME(hl_vulkan_renderer_set_overlay) (HL_CFFIPointer* handle, Bytes* bytes, int width, int height, int x, int y) {

		lastVulkanRendererError = "Lime was built without lime-vulkan support";
		return false;

	}
#endif


#ifndef OPENFL_HASHLINK
	bool lime_vulkan_renderer_clear_overlay (value handle) {

		lastVulkanRendererError = "Lime was built without lime-vulkan support";
		return false;

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM bool HL_NAME(hl_vulkan_renderer_clear_overlay) (HL_CFFIPointer* handle) {

		lastVulkanRendererError = "Lime was built without lime-vulkan support";
		return false;

	}
#endif


#ifndef OPENFL_HASHLINK
	bool lime_vulkan_renderer_render (value handle, double red, double green, double blue, double alpha) {

		lastVulkanRendererError = "Lime was built without lime-vulkan support";
		return false;

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM bool HL_NAME(hl_vulkan_renderer_render) (HL_CFFIPointer* handle, double red, double green, double blue, double alpha) {

		lastVulkanRendererError = "Lime was built without lime-vulkan support";
		return false;

	}
#endif


#ifndef OPENFL_HASHLINK
	bool lime_vulkan_renderer_resize (value handle) {

		lastVulkanRendererError = "Lime was built without lime-vulkan support";
		return false;

	}
#endif


#ifdef OPENFL_HASHLINK
	HL_PRIM bool HL_NAME(hl_vulkan_renderer_resize) (HL_CFFIPointer* handle) {

		lastVulkanRendererError = "Lime was built without lime-vulkan support";
		return false;

	}
#endif
#endif

#ifndef OPENFL_HASHLINK
	DEFINE_PRIME3 (lime_window_create_vulkan_surface);
	DEFINE_PRIME1 (lime_window_get_vulkan_drawable_size);
	DEFINE_PRIME1 (lime_window_get_vulkan_instance_extensions);
	DEFINE_PRIME1 (lime_window_get_vulkan_instance_proc_addr);
	DEFINE_PRIME2 (lime_vk_create_instance);
	DEFINE_PRIME3v (lime_vk_destroy_instance);
	DEFINE_PRIME5v (lime_vk_destroy_surface);
	DEFINE_PRIME5 (lime_vk_get_physical_devices);
	DEFINE_PRIME8 (lime_vk_create_device);
	DEFINE_PRIME5v (lime_vk_destroy_device);
	DEFINE_PRIME5 (lime_vk_device_wait_idle);
	DEFINE_PRIME7 (lime_vk_queue_wait_idle);
	DEFINE_PRIME7 (lime_vk_create_command_pool);
	DEFINE_PRIME7v (lime_vk_destroy_command_pool);
	DEFINE_PRIME8 (lime_vk_reset_command_pool);
	DEFINE_PRIME8 (lime_vk_allocate_command_buffer);
	DEFINE_PRIME9v (lime_vk_free_command_buffer);
	DEFINE_PRIME8 (lime_vk_begin_command_buffer);
	DEFINE_PRIME7 (lime_vk_end_command_buffer);
	DEFINE_PRIME8 (lime_vk_reset_command_buffer);
	DEFINE_PRIME5 (lime_vk_create_semaphore);
	DEFINE_PRIME7v (lime_vk_destroy_semaphore);
	DEFINE_PRIME6 (lime_vk_create_fence);
	DEFINE_PRIME7v (lime_vk_destroy_fence);
	DEFINE_PRIME9 (lime_vk_wait_for_fence);
	DEFINE_PRIME7 (lime_vk_reset_fence);
	DEFINE_PRIME11 (lime_vk_queue_submit);
	DEFINE_PRIME11 (lime_vk_allocate_memory);
	DEFINE_PRIME7v (lime_vk_free_memory);
	DEFINE_PRIME12 (lime_vk_upload_memory);
	DEFINE_PRIME12 (lime_vk_download_memory);
	DEFINE_PRIME12 (lime_vk_map_memory);
	DEFINE_PRIME7v (lime_vk_unmap_memory);
	DEFINE_PRIME12 (lime_vk_write_mapped_memory);
	DEFINE_PRIME11 (lime_vk_flush_mapped_memory);
	DEFINE_PRIME11 (lime_vk_invalidate_mapped_memory);
	DEFINE_PRIME8 (lime_vk_create_buffer);
	DEFINE_PRIME7v (lime_vk_destroy_buffer);
	DEFINE_PRIME7 (lime_vk_get_buffer_memory_requirements);
	DEFINE_PRIME11 (lime_vk_bind_buffer_memory);
	DEFINE_PRIME15 (lime_vk_create_image);
	DEFINE_PRIME7v (lime_vk_destroy_image);
	DEFINE_PRIME7 (lime_vk_get_image_memory_requirements);
	DEFINE_PRIME11 (lime_vk_bind_image_memory);
	DEFINE_PRIME15 (lime_vk_create_swapchain);
	DEFINE_PRIME7v (lime_vk_destroy_swapchain);
	DEFINE_PRIME7 (lime_vk_get_swapchain_images);
	DEFINE_PRIME13 (lime_vk_acquire_next_image);
	DEFINE_PRIME12 (lime_vk_queue_present);
	DEFINE_PRIME10 (lime_vk_create_image_view);
	DEFINE_PRIME7v (lime_vk_destroy_image_view);
	DEFINE_PRIME14 (lime_vk_create_image_view_ex);
	DEFINE_PRIME6 (lime_vk_create_render_pass);
	DEFINE_PRIME7v (lime_vk_destroy_render_pass);
	DEFINE_PRIME11 (lime_vk_create_framebuffer);
	DEFINE_PRIME7v (lime_vk_destroy_framebuffer);
	DEFINE_PRIME8 (lime_vk_create_shader_module);
	DEFINE_PRIME7v (lime_vk_destroy_shader_module);
	DEFINE_PRIME13 (lime_vk_create_sampler);
	DEFINE_PRIME7v (lime_vk_destroy_sampler);
	DEFINE_PRIME6 (lime_vk_create_descriptor_set_layout);
	DEFINE_PRIME7v (lime_vk_destroy_descriptor_set_layout);
	DEFINE_PRIME6 (lime_vk_create_descriptor_pool);
	DEFINE_PRIME7v (lime_vk_destroy_descriptor_pool);
	DEFINE_PRIME8 (lime_vk_reset_descriptor_pool);
	DEFINE_PRIME9 (lime_vk_allocate_descriptor_set);
	DEFINE_PRIME14 (lime_vk_update_descriptor_set_image);
	DEFINE_PRIME13 (lime_vk_update_descriptor_set_buffer);
	DEFINE_PRIME6 (lime_vk_update_descriptor_sets);
	DEFINE_PRIME8 (lime_vk_create_pipeline_layout);
	DEFINE_PRIME7v (lime_vk_destroy_pipeline_layout);
	DEFINE_PRIME8 (lime_vk_create_pipeline_cache);
	DEFINE_PRIME7v (lime_vk_destroy_pipeline_cache);
	DEFINE_PRIME8 (lime_vk_get_pipeline_cache_data);
	DEFINE_PRIME14 (lime_vk_create_graphics_pipeline);
	DEFINE_PRIME7v (lime_vk_destroy_pipeline);
	DEFINE_PRIME10 (lime_vk_queue_submit_synced);
	DEFINE_PRIME13 (lime_vk_cmd_begin_render_pass);
	DEFINE_PRIME7 (lime_vk_cmd_end_render_pass);
	DEFINE_PRIME10 (lime_vk_cmd_bind_pipeline);
	DEFINE_PRIME13 (lime_vk_cmd_bind_descriptor_set);
	DEFINE_PRIME12 (lime_vk_cmd_bind_descriptor_set_ex);
	DEFINE_PRIME14 (lime_vk_cmd_bind_descriptor_set_dynamic_offset);
	DEFINE_PRIME12 (lime_vk_cmd_bind_vertex_buffer);
	DEFINE_PRIME12 (lime_vk_cmd_bind_index_buffer);
	DEFINE_PRIME13 (lime_vk_cmd_set_viewport);
	DEFINE_PRIME11 (lime_vk_cmd_set_scissor);
	DEFINE_PRIME11 (lime_vk_cmd_draw);
	DEFINE_PRIME12 (lime_vk_cmd_draw_indexed);
	DEFINE_PRIME13 (lime_vk_cmd_draw_indirect);
	DEFINE_PRIME13 (lime_vk_cmd_draw_indexed_indirect);
	DEFINE_PRIME12 (lime_vk_cmd_copy_buffer);
	DEFINE_PRIME12 (lime_vk_cmd_copy_buffer_to_image_region);
	DEFINE_PRIME12 (lime_vk_cmd_copy_image_to_buffer_region);
	DEFINE_PRIME10 (lime_vk_cmd_pipeline_barrier_image);
	DEFINE_PRIME12 (lime_vk_cmd_clear_color_image);
	DEFINE_PRIME11 (lime_vk_cmd_clear_depth_stencil_image);
	DEFINE_PRIME9 (lime_vk_cmd_clear_attachments);
	DEFINE_PRIME12 (lime_vk_cmd_blit_image);
	DEFINE_PRIME11 (lime_vk_cmd_push_constants);
	DEFINE_PRIME0 (lime_vk_get_last_error);
	DEFINE_PRIME2 (lime_vulkan_renderer_create);
	DEFINE_PRIME1v (lime_vulkan_renderer_destroy);
	DEFINE_PRIME1 (lime_vulkan_renderer_get_info);
	DEFINE_PRIME0 (lime_vulkan_renderer_get_last_error);
	DEFINE_PRIME6 (lime_vulkan_renderer_set_overlay);
	DEFINE_PRIME1 (lime_vulkan_renderer_clear_overlay);
	DEFINE_PRIME5 (lime_vulkan_renderer_render);
	DEFINE_PRIME1 (lime_vulkan_renderer_resize);
#else
	#define _TBYTES _OBJ (_I32 _BYTES)
	#define _TCFFIPOINTER _DYN
	DEFINE_HL_PRIM (_DYN, hl_window_create_vulkan_surface, _TCFFIPOINTER _I32 _I32);
	DEFINE_HL_PRIM (_DYN, hl_window_get_vulkan_drawable_size, _TCFFIPOINTER);
	DEFINE_HL_PRIM (_ARR, hl_window_get_vulkan_instance_extensions, _TCFFIPOINTER);
	DEFINE_HL_PRIM (_DYN, hl_window_get_vulkan_instance_proc_addr, _TCFFIPOINTER);
	DEFINE_HL_PRIM (_DYN, hl_vk_create_instance, _TCFFIPOINTER _STRING);
	DEFINE_HL_PRIM (_VOID, hl_vk_destroy_instance, _TCFFIPOINTER _I32 _I32);
	DEFINE_HL_PRIM (_VOID, hl_vk_destroy_surface, _TCFFIPOINTER _I32 _I32 _I32 _I32);
	DEFINE_HL_PRIM (_ARR, hl_vk_get_physical_devices, _TCFFIPOINTER _I32 _I32 _I32 _I32);
	DEFINE_HL_PRIM (_DYN, hl_vk_create_device, _TCFFIPOINTER _I32 _I32 _I32 _I32 _I32 _ARR _I32);
	DEFINE_HL_PRIM (_VOID, hl_vk_destroy_device, _TCFFIPOINTER _I32 _I32 _I32 _I32);
	DEFINE_HL_PRIM (_BOOL, hl_vk_device_wait_idle, _TCFFIPOINTER _I32 _I32 _I32 _I32);
	DEFINE_HL_PRIM (_BOOL, hl_vk_queue_wait_idle, _TCFFIPOINTER _I32 _I32 _I32 _I32 _I32 _I32);
	DEFINE_HL_PRIM (_DYN, hl_vk_create_command_pool, _TCFFIPOINTER _I32 _I32 _I32 _I32 _I32 _I32);
	DEFINE_HL_PRIM (_VOID, hl_vk_destroy_command_pool, _TCFFIPOINTER _I32 _I32 _I32 _I32 _I32 _I32);
	DEFINE_HL_PRIM (_BOOL, hl_vk_reset_command_pool, _TCFFIPOINTER _I32 _I32 _I32 _I32 _I32 _I32 _I32);
	DEFINE_HL_PRIM (_DYN, hl_vk_allocate_command_buffer, _TCFFIPOINTER _I32 _I32 _I32 _I32 _I32 _I32 _I32);
	DEFINE_HL_PRIM (_VOID, hl_vk_free_command_buffer, _TCFFIPOINTER _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32);
	DEFINE_HL_PRIM (_BOOL, hl_vk_begin_command_buffer, _TCFFIPOINTER _I32 _I32 _I32 _I32 _I32 _I32 _I32);
	DEFINE_HL_PRIM (_BOOL, hl_vk_end_command_buffer, _TCFFIPOINTER _I32 _I32 _I32 _I32 _I32 _I32);
	DEFINE_HL_PRIM (_BOOL, hl_vk_reset_command_buffer, _TCFFIPOINTER _I32 _I32 _I32 _I32 _I32 _I32 _I32);
	DEFINE_HL_PRIM (_DYN, hl_vk_create_semaphore, _TCFFIPOINTER _I32 _I32 _I32 _I32);
	DEFINE_HL_PRIM (_VOID, hl_vk_destroy_semaphore, _TCFFIPOINTER _I32 _I32 _I32 _I32 _I32 _I32);
	DEFINE_HL_PRIM (_DYN, hl_vk_create_fence, _TCFFIPOINTER _I32 _I32 _I32 _I32 _I32);
	DEFINE_HL_PRIM (_VOID, hl_vk_destroy_fence, _TCFFIPOINTER _I32 _I32 _I32 _I32 _I32 _I32);
	DEFINE_HL_PRIM (_I32, hl_vk_wait_for_fence, _TCFFIPOINTER _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32);
	DEFINE_HL_PRIM (_BOOL, hl_vk_reset_fence, _TCFFIPOINTER _I32 _I32 _I32 _I32 _I32 _I32);
	DEFINE_HL_PRIM (_BOOL, hl_vk_queue_submit, _TCFFIPOINTER _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32);
	DEFINE_HL_PRIM (_DYN, hl_vk_allocate_memory, _TCFFIPOINTER _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32);
	DEFINE_HL_PRIM (_VOID, hl_vk_free_memory, _TCFFIPOINTER _I32 _I32 _I32 _I32 _I32 _I32);
	DEFINE_HL_PRIM (_BOOL, hl_vk_upload_memory, _TCFFIPOINTER _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _TBYTES _I32 _I32);
	DEFINE_HL_PRIM (_BOOL, hl_vk_download_memory, _TCFFIPOINTER _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _TBYTES _I32 _I32);
	DEFINE_HL_PRIM (_BOOL, hl_vk_map_memory, _TCFFIPOINTER _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32);
	DEFINE_HL_PRIM (_VOID, hl_vk_unmap_memory, _TCFFIPOINTER _I32 _I32 _I32 _I32 _I32 _I32);
	DEFINE_HL_PRIM (_BOOL, hl_vk_write_mapped_memory, _TCFFIPOINTER _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _TBYTES _I32 _I32);
	DEFINE_HL_PRIM (_BOOL, hl_vk_flush_mapped_memory, _TCFFIPOINTER _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32);
	DEFINE_HL_PRIM (_BOOL, hl_vk_invalidate_mapped_memory, _TCFFIPOINTER _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32);
	DEFINE_HL_PRIM (_DYN, hl_vk_create_buffer, _TCFFIPOINTER _I32 _I32 _I32 _I32 _I32 _I32 _I32);
	DEFINE_HL_PRIM (_VOID, hl_vk_destroy_buffer, _TCFFIPOINTER _I32 _I32 _I32 _I32 _I32 _I32);
	DEFINE_HL_PRIM (_DYN, hl_vk_get_buffer_memory_requirements, _TCFFIPOINTER _I32 _I32 _I32 _I32 _I32 _I32);
	DEFINE_HL_PRIM (_BOOL, hl_vk_bind_buffer_memory, _TCFFIPOINTER _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32);
	DEFINE_HL_PRIM (_DYN, hl_vk_create_image, _TCFFIPOINTER _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32);
	DEFINE_HL_PRIM (_VOID, hl_vk_destroy_image, _TCFFIPOINTER _I32 _I32 _I32 _I32 _I32 _I32);
	DEFINE_HL_PRIM (_DYN, hl_vk_get_image_memory_requirements, _TCFFIPOINTER _I32 _I32 _I32 _I32 _I32 _I32);
	DEFINE_HL_PRIM (_BOOL, hl_vk_bind_image_memory, _TCFFIPOINTER _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32);
	DEFINE_HL_PRIM (_DYN, hl_vk_create_swapchain, _TCFFIPOINTER _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32);
	DEFINE_HL_PRIM (_VOID, hl_vk_destroy_swapchain, _TCFFIPOINTER _I32 _I32 _I32 _I32 _I32 _I32);
	DEFINE_HL_PRIM (_ARR, hl_vk_get_swapchain_images, _TCFFIPOINTER _I32 _I32 _I32 _I32 _I32 _I32);
	DEFINE_HL_PRIM (_DYN, hl_vk_acquire_next_image, _TCFFIPOINTER _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32);
	DEFINE_HL_PRIM (_I32, hl_vk_queue_present, _TCFFIPOINTER _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32);
	DEFINE_HL_PRIM (_DYN, hl_vk_create_image_view, _TCFFIPOINTER _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32);
	DEFINE_HL_PRIM (_VOID, hl_vk_destroy_image_view, _TCFFIPOINTER _I32 _I32 _I32 _I32 _I32 _I32);
	DEFINE_HL_PRIM (_DYN, hl_vk_create_image_view_ex, _TCFFIPOINTER _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32);
	DEFINE_HL_PRIM (_DYN, hl_vk_create_render_pass, _TCFFIPOINTER _I32 _I32 _I32 _I32 _ARR);
	DEFINE_HL_PRIM (_VOID, hl_vk_destroy_render_pass, _TCFFIPOINTER _I32 _I32 _I32 _I32 _I32 _I32);
	DEFINE_HL_PRIM (_DYN, hl_vk_create_framebuffer, _TCFFIPOINTER _I32 _I32 _I32 _I32 _I32 _I32 _ARR _I32 _I32 _I32);
	DEFINE_HL_PRIM (_VOID, hl_vk_destroy_framebuffer, _TCFFIPOINTER _I32 _I32 _I32 _I32 _I32 _I32);
	DEFINE_HL_PRIM (_DYN, hl_vk_create_shader_module, _TCFFIPOINTER _I32 _I32 _I32 _I32 _TBYTES _I32 _I32);
	DEFINE_HL_PRIM (_VOID, hl_vk_destroy_shader_module, _TCFFIPOINTER _I32 _I32 _I32 _I32 _I32 _I32);
	DEFINE_HL_PRIM (_DYN, hl_vk_create_sampler, _TCFFIPOINTER _I32 _I32 _I32 _I32 _I32 _I32 _I32 _BOOL _F64 _I32 _F64 _F64);
	DEFINE_HL_PRIM (_VOID, hl_vk_destroy_sampler, _TCFFIPOINTER _I32 _I32 _I32 _I32 _I32 _I32);
	DEFINE_HL_PRIM (_DYN, hl_vk_create_descriptor_set_layout, _TCFFIPOINTER _I32 _I32 _I32 _I32 _ARR);
	DEFINE_HL_PRIM (_VOID, hl_vk_destroy_descriptor_set_layout, _TCFFIPOINTER _I32 _I32 _I32 _I32 _I32 _I32);
	DEFINE_HL_PRIM (_DYN, hl_vk_create_descriptor_pool, _TCFFIPOINTER _I32 _I32 _I32 _I32 _ARR);
	DEFINE_HL_PRIM (_VOID, hl_vk_destroy_descriptor_pool, _TCFFIPOINTER _I32 _I32 _I32 _I32 _I32 _I32);
	DEFINE_HL_PRIM (_BOOL, hl_vk_reset_descriptor_pool, _TCFFIPOINTER _I32 _I32 _I32 _I32 _I32 _I32 _I32);
	DEFINE_HL_PRIM (_DYN, hl_vk_allocate_descriptor_set, _TCFFIPOINTER _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32);
	DEFINE_HL_PRIM (_BOOL, hl_vk_update_descriptor_set_image, _TCFFIPOINTER _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32);
	DEFINE_HL_PRIM (_BOOL, hl_vk_update_descriptor_set_buffer, _TCFFIPOINTER _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32);
	DEFINE_HL_PRIM (_BOOL, hl_vk_update_descriptor_sets, _TCFFIPOINTER _I32 _I32 _I32 _I32 _ARR);
	DEFINE_HL_PRIM (_DYN, hl_vk_create_pipeline_layout, _TCFFIPOINTER _I32 _I32 _I32 _I32 _ARR _I32 _I32);
	DEFINE_HL_PRIM (_VOID, hl_vk_destroy_pipeline_layout, _TCFFIPOINTER _I32 _I32 _I32 _I32 _I32 _I32);
	DEFINE_HL_PRIM (_DYN, hl_vk_create_pipeline_cache, _TCFFIPOINTER _I32 _I32 _I32 _I32 _TBYTES _I32 _I32);
	DEFINE_HL_PRIM (_VOID, hl_vk_destroy_pipeline_cache, _TCFFIPOINTER _I32 _I32 _I32 _I32 _I32 _I32);
	DEFINE_HL_PRIM (_BOOL, hl_vk_get_pipeline_cache_data, _TCFFIPOINTER _I32 _I32 _I32 _I32 _I32 _I32 _TBYTES);
	DEFINE_HL_PRIM (_DYN, hl_vk_create_graphics_pipeline, _TCFFIPOINTER _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _ARR);
	DEFINE_HL_PRIM (_VOID, hl_vk_destroy_pipeline, _TCFFIPOINTER _I32 _I32 _I32 _I32 _I32 _I32);
	DEFINE_HL_PRIM (_BOOL, hl_vk_queue_submit_synced, _TCFFIPOINTER _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _ARR);
	DEFINE_HL_PRIM (_BOOL, hl_vk_cmd_begin_render_pass, _TCFFIPOINTER _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _ARR _ARR);
	DEFINE_HL_PRIM (_BOOL, hl_vk_cmd_end_render_pass, _TCFFIPOINTER _I32 _I32 _I32 _I32 _I32 _I32);
	DEFINE_HL_PRIM (_BOOL, hl_vk_cmd_bind_pipeline, _TCFFIPOINTER _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32);
	DEFINE_HL_PRIM (_BOOL, hl_vk_cmd_bind_descriptor_set, _TCFFIPOINTER _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32);
	DEFINE_HL_PRIM (_BOOL, hl_vk_cmd_bind_descriptor_set_ex, _TCFFIPOINTER _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _ARR);
	DEFINE_HL_PRIM (_BOOL, hl_vk_cmd_bind_descriptor_set_dynamic_offset, _TCFFIPOINTER _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32);
	DEFINE_HL_PRIM (_BOOL, hl_vk_cmd_bind_vertex_buffer, _TCFFIPOINTER _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32);
	DEFINE_HL_PRIM (_BOOL, hl_vk_cmd_bind_index_buffer, _TCFFIPOINTER _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32);
	DEFINE_HL_PRIM (_BOOL, hl_vk_cmd_set_viewport, _TCFFIPOINTER _I32 _I32 _I32 _I32 _I32 _I32 _F64 _F64 _F64 _F64 _F64 _F64);
	DEFINE_HL_PRIM (_BOOL, hl_vk_cmd_set_scissor, _TCFFIPOINTER _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32);
	DEFINE_HL_PRIM (_BOOL, hl_vk_cmd_draw, _TCFFIPOINTER _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32);
	DEFINE_HL_PRIM (_BOOL, hl_vk_cmd_draw_indexed, _TCFFIPOINTER _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32);
	DEFINE_HL_PRIM (_BOOL, hl_vk_cmd_draw_indirect, _TCFFIPOINTER _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32);
	DEFINE_HL_PRIM (_BOOL, hl_vk_cmd_draw_indexed_indirect, _TCFFIPOINTER _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32);
	DEFINE_HL_PRIM (_BOOL, hl_vk_cmd_copy_buffer, _TCFFIPOINTER _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _ARR);
	DEFINE_HL_PRIM (_BOOL, hl_vk_cmd_copy_buffer_to_image_region, _TCFFIPOINTER _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _ARR);
	DEFINE_HL_PRIM (_BOOL, hl_vk_cmd_copy_image_to_buffer_region, _TCFFIPOINTER _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _ARR);
	DEFINE_HL_PRIM (_BOOL, hl_vk_cmd_pipeline_barrier_image, _TCFFIPOINTER _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _ARR);
	DEFINE_HL_PRIM (_BOOL, hl_vk_cmd_clear_color_image, _TCFFIPOINTER _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _ARR);
	DEFINE_HL_PRIM (_BOOL, hl_vk_cmd_clear_depth_stencil_image, _TCFFIPOINTER _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _ARR _ARR);
	DEFINE_HL_PRIM (_BOOL, hl_vk_cmd_clear_attachments, _TCFFIPOINTER _I32 _I32 _I32 _I32 _I32 _I32 _ARR _ARR);
	DEFINE_HL_PRIM (_BOOL, hl_vk_cmd_blit_image, _TCFFIPOINTER _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _ARR);
	DEFINE_HL_PRIM (_BOOL, hl_vk_cmd_push_constants, _TCFFIPOINTER _I32 _I32 _I32 _I32 _I32 _I32 _I32 _I32 _ARR _TBYTES);
	DEFINE_HL_PRIM (_BYTES, hl_vk_get_last_error, _NO_ARG);
	DEFINE_HL_PRIM (_TCFFIPOINTER, hl_vulkan_renderer_create, _TCFFIPOINTER _STRING);
	DEFINE_HL_PRIM (_VOID, hl_vulkan_renderer_destroy, _TCFFIPOINTER);
	DEFINE_HL_PRIM (_BYTES, hl_vulkan_renderer_get_info, _TCFFIPOINTER);
	DEFINE_HL_PRIM (_BYTES, hl_vulkan_renderer_get_last_error, _NO_ARG);
	DEFINE_HL_PRIM (_BOOL, hl_vulkan_renderer_set_overlay, _TCFFIPOINTER _TBYTES _I32 _I32 _I32 _I32);
	DEFINE_HL_PRIM (_BOOL, hl_vulkan_renderer_clear_overlay, _TCFFIPOINTER);
	DEFINE_HL_PRIM (_BOOL, hl_vulkan_renderer_render, _TCFFIPOINTER _F64 _F64 _F64 _F64);
	DEFINE_HL_PRIM (_BOOL, hl_vulkan_renderer_resize, _TCFFIPOINTER);
#endif

}
