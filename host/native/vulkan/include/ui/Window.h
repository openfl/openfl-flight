// Lime's ui/Window.h for its carried Vulkan code: the window's Vulkan calls and the fields that code reads, with
// Lime's window flags. lime-flight's window (FlightVulkanWindow in src/lime_vulkan_window.cpp) implements them.
#ifndef LIME_UI_WINDOW_H
#define LIME_UI_WINDOW_H

#include <stdint.h>

namespace lime {

	class VulkanRenderer;

	class Window {

		public:

			virtual ~Window () {}

			virtual const char* GetContextType () { return 0; }
			virtual int GetRequestedVSyncMode () const { return 0; }
			virtual uint64_t CreateVulkanSurface (uintptr_t instance) { return 0; }
			virtual void GetVulkanDrawableSize (int* width, int* height) {

				if (width) *width = 0;
				if (height) *height = 0;

			}
			virtual bool GetVulkanInstanceExtensions (unsigned int* count, const char** names) { return false; }
			virtual void* GetVulkanInstanceProcAddr () { return 0; }
			// Counts a Vulkan present as a swap, so vsync paces the frame loop as it does swaps. One to a
			// swapchain that doesn't wait for the display, as a mailbox one, isn't paced
			virtual void NoteVulkanPresent (bool paced = true) {}
			// Around a Vulkan acquire or present, which wait for the display as a swap does, and are timed as one
			virtual void EnterVulkanSwap () {}
			virtual void ExitVulkanSwap () {}

			int flags = 0;
			// The renderer that last presented to this window, which readPixels reads through
			VulkanRenderer* presentingVulkanRenderer = 0;

	};

	enum WindowFlags {

		WINDOW_FLAG_FULLSCREEN = 0x00000001,
		WINDOW_FLAG_BORDERLESS = 0x00000002,
		WINDOW_FLAG_RESIZABLE = 0x00000004,
		WINDOW_FLAG_HARDWARE = 0x00000008,
		WINDOW_FLAG_VSYNC = 0x00000010,
		WINDOW_FLAG_HW_AA = 0x00000020,
		WINDOW_FLAG_HW_AA_HIRES = 0x00000060,
		WINDOW_FLAG_ALLOW_SHADERS = 0x00000080,
		WINDOW_FLAG_REQUIRE_SHADERS = 0x00000100,
		WINDOW_FLAG_DEPTH_BUFFER = 0x00000200,
		WINDOW_FLAG_STENCIL_BUFFER = 0x00000400,
		WINDOW_FLAG_ALLOW_HIGHDPI = 0x00000800,
		WINDOW_FLAG_HIDDEN = 0x00001000,
		WINDOW_FLAG_MINIMIZED = 0x00002000,
		WINDOW_FLAG_MAXIMIZED = 0x00004000,
		WINDOW_FLAG_ALWAYS_ON_TOP = 0x00008000,
		WINDOW_FLAG_COLOR_DEPTH_32_BIT = 0x00010000,
		WINDOW_FLAG_VULKAN = 0x00020000,
		WINDOW_FLAG_TRANSPARENT = 0x00040000,
		WINDOW_FLAG_SOFTWARE_OPENGL = 0x00080000,
		WINDOW_FLAG_POSITION_X = 0x00100000,
		WINDOW_FLAG_POSITION_Y = 0x00200000,
		WINDOW_FLAG_KEEP_COMPOSITOR = 0x00400000,
		WINDOW_FLAG_GLES2 = 0x00800000

	};

	// The Vulkan loader, which SDL_Vulkan_LoadLibrary loads for Lime: SDL_VULKAN_LIBRARY when it is set, as SDL
	// takes it, and libvulkan.so.1 otherwise. Null, with the reason in LoadVulkanLoaderError, when it can't be.
	void* LoadVulkanLoader ();
	const char* LoadVulkanLoaderError ();

}

#endif
