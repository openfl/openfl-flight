// lime-flight's window for Lime 8.4's carried Vulkan code. Lime's SDL window loads the Vulkan loader through SDL
// and makes its surface with SDL_Vulkan_CreateSurface. lime-flight's window belongs to Flight, so this loads the
// loader itself, as SDL does, and makes the surface from the window's platform handles, which Flight lends through
// openfl_desktop_window_native_handles: an Xlib, XCB or Wayland surface, with the instance extensions each needs.
// Flight gives the window's pixel size and the application's vsync request through the natives at the end.
#include "lime_vulkan_support.h"
#include <graphics/vulkan/VKRenderer.h>

#include <vulkan/vulkan.h>
#include <dlfcn.h>
#include <cstdlib>
#include <cstring>
#include <string>

namespace lime {

	static void* vulkanLoader = 0;
	static std::string vulkanLoaderError;
	// The application's vsync mode, numbered as Lime numbers it (0 off, 1 on, 2 adaptive, 3 auto), which Lime's
	// lime_application_set_vsync_mode gives every window at once
	static int requestedVSyncMode = 0;


	void* LoadVulkanLoader () {

		if (vulkanLoader) return vulkanLoader;

		const char* path = getenv ("SDL_VULKAN_LIBRARY");
		vulkanLoader = dlopen (path && *path ? path : "libvulkan.so.1", RTLD_NOW | RTLD_LOCAL);

		if (!vulkanLoader) {

			const char* reason = dlerror ();
			vulkanLoaderError = reason ? reason : "the Vulkan loader could not be loaded";
			return 0;

		}

		if (!dlsym (vulkanLoader, "vkGetInstanceProcAddr")) {

			dlclose (vulkanLoader);
			vulkanLoader = 0;
			vulkanLoaderError = "No vkGetInstanceProcAddr found in Vulkan Loader";
			return 0;

		}

		return vulkanLoader;

	}


	const char* LoadVulkanLoaderError () {

		return vulkanLoaderError.c_str ();

	}


	// The surface create infos of vulkan_xlib.h, vulkan_xcb.h and vulkan_wayland.h, whose platform types are only
	// pointers and integers, declared here so building needs neither X11's nor Wayland's headers
	struct XlibSurfaceCreateInfo { VkStructureType sType; const void* pNext; VkFlags flags; void* dpy; unsigned long window; };
	struct XcbSurfaceCreateInfo { VkStructureType sType; const void* pNext; VkFlags flags; void* connection; uint32_t window; };
	struct WaylandSurfaceCreateInfo { VkStructureType sType; const void* pNext; VkFlags flags; void* display; void* surface; };
	typedef VkResult (VKAPI_PTR *CreatePlatformSurface) (VkInstance instance, const void* createInfo, const VkAllocationCallbacks* allocator,
		VkSurfaceKHR* surface);

	enum { HANDLES_XLIB = 1, HANDLES_XCB = 2, HANDLES_WAYLAND = 3 };


	class FlightVulkanWindow : public Window {

		public:

			FlightVulkanWindow (int kind, uint64_t display, uint64_t window, bool transparent) :
				kind (kind), display (display), window (window), width (0), height (0) {

				flags = WINDOW_FLAG_VULKAN | WINDOW_FLAG_HARDWARE | (transparent ? WINDOW_FLAG_TRANSPARENT : 0);

			}

			virtual const char* GetContextType () { return "vulkan"; }

			virtual int GetRequestedVSyncMode () const { return requestedVSyncMode; }

			virtual void* GetVulkanInstanceProcAddr () {

				void* loader = LoadVulkanLoader ();
				return loader ? dlsym (loader, "vkGetInstanceProcAddr") : 0;

			}

			virtual bool GetVulkanInstanceExtensions (unsigned int* count, const char** names) {

				const char* platform = kind == HANDLES_XLIB ? "VK_KHR_xlib_surface"
					: kind == HANDLES_XCB ? "VK_KHR_xcb_surface"
					: kind == HANDLES_WAYLAND ? "VK_KHR_wayland_surface" : 0;
				if (!count || !platform) return false;

				if (names) {

					if (*count < 2) return false;
					names[0] = "VK_KHR_surface";
					names[1] = platform;

				}

				*count = 2;
				return true;

			}

			virtual uint64_t CreateVulkanSurface (uintptr_t instanceHandle) {

				PFN_vkGetInstanceProcAddr getProc = (PFN_vkGetInstanceProcAddr)GetVulkanInstanceProcAddr ();
				VkInstance instance = (VkInstance)instanceHandle;
				if (!getProc || !instance) return 0;

				VkSurfaceKHR surface = VK_NULL_HANDLE;
				VkResult result = VK_ERROR_EXTENSION_NOT_PRESENT;

				if (kind == HANDLES_XLIB) {

					CreatePlatformSurface create = (CreatePlatformSurface)getProc (instance, "vkCreateXlibSurfaceKHR");
					XlibSurfaceCreateInfo info = { VK_STRUCTURE_TYPE_XLIB_SURFACE_CREATE_INFO_KHR, 0, 0, (void*)(uintptr_t)display,
						(unsigned long)window };
					if (create) result = create (instance, &info, 0, &surface);

				} else if (kind == HANDLES_XCB) {

					CreatePlatformSurface create = (CreatePlatformSurface)getProc (instance, "vkCreateXcbSurfaceKHR");
					XcbSurfaceCreateInfo info = { VK_STRUCTURE_TYPE_XCB_SURFACE_CREATE_INFO_KHR, 0, 0, (void*)(uintptr_t)display,
						(uint32_t)window };
					if (create) result = create (instance, &info, 0, &surface);

				} else if (kind == HANDLES_WAYLAND) {

					CreatePlatformSurface create = (CreatePlatformSurface)getProc (instance, "vkCreateWaylandSurfaceKHR");
					WaylandSurfaceCreateInfo info = { VK_STRUCTURE_TYPE_WAYLAND_SURFACE_CREATE_INFO_KHR, 0, 0, (void*)(uintptr_t)display,
						(void*)(uintptr_t)window };
					if (create) result = create (instance, &info, 0, &surface);

				}

				return result == VK_SUCCESS ? (uint64_t)surface : 0;

			}

			virtual void GetVulkanDrawableSize (int* outWidth, int* outHeight) {

				if (outWidth) *outWidth = width;
				if (outHeight) *outHeight = height;

			}

			// As Lime's SDL window reads a Vulkan one: through the renderer that last presented to it, if any
			bool ReadPixels (Rectangle* rect) {

				read.Resize (0, 0);
				return presentingVulkanRenderer && presentingVulkanRenderer->ReadPixels (&read, rect);

			}

			ImageBuffer read;

			int kind;
			uint64_t display;
			uint64_t window;
			int width;
			int height;

	};


	// The window's handles as openfl_desktop_window_native_handles writes them: kind at 0, display at 8 and window
	// at 16, little-endian
	static FlightVulkanWindow* CreateFlightVulkanWindow (const unsigned char* handles, int length, bool transparent) {

		if (!handles || length < 24) return 0;
		uint32_t kind; uint64_t display; uint64_t window;
		memcpy (&kind, handles, 4);
		memcpy (&display, handles + 8, 8);
		memcpy (&window, handles + 16, 8);
		if (kind < HANDLES_XLIB || kind > HANDLES_WAYLAND) return 0;
		// Without a Vulkan loader the window is an OpenGL one, as SDL makes it for Lime where Vulkan can't be loaded
		if (!LoadVulkanLoader ()) return 0;
		return new FlightVulkanWindow ((int)kind, display, window, transparent);

	}


	#ifndef OPENFL_HASHLINK

	value lime_flight_vulkan_window_create (value handles, bool transparent) {

		Bytes bytes (handles);
		return CFFIPointer (CreateFlightVulkanWindow (bytes.b, bytes.length, transparent));

	}


	void lime_flight_vulkan_window_update (value handle, int width, int height) {

		if (val_is_null (handle)) return;
		FlightVulkanWindow* window = (FlightVulkanWindow*)val_data (handle);
		if (!window) return;
		window->width = width;
		window->height = height;

	}


	void lime_flight_vulkan_set_vsync_mode (int vsyncMode) {

		requestedVSyncMode = vsyncMode;

	}


	// Reads the window's pixels, as RGBA, into its buffer, writing their width and height as two 32-bit integers to
	// `size`. False where nothing was read; lime_flight_vulkan_window_take_pixels then copies them out.
	bool lime_flight_vulkan_window_read_pixels (value handle, double x, double y, double width, double height, bool hasRect,
		value size) {

		if (val_is_null (handle)) return false;
		FlightVulkanWindow* window = (FlightVulkanWindow*)val_data (handle);
		Bytes sizeBytes (size);
		if (!window || sizeBytes.length < 8) return false;
		Rectangle rect = { height, width, x, y };
		bool read = window->ReadPixels (hasRect ? &rect : 0);
		int32_t dimensions[2] = { read ? window->read.width : 0, read ? window->read.height : 0 };
		memcpy (sizeBytes.b, dimensions, 8);
		return read;

	}


	bool lime_flight_vulkan_window_take_pixels (value handle, value pixels) {

		if (val_is_null (handle)) return false;
		FlightVulkanWindow* window = (FlightVulkanWindow*)val_data (handle);
		Bytes bytes (pixels);
		if (!window || window->read.pixels.empty () || (size_t)bytes.length < window->read.pixels.size ()) return false;
		memcpy (bytes.b, &window->read.pixels[0], window->read.pixels.size ());
		window->read.Resize (0, 0);
		return true;

	}


	void lime_flight_vulkan_window_destroy (value handle) {

		if (val_is_null (handle)) return;
		delete (FlightVulkanWindow*)val_data (handle);
		free_abstract (handle);

	}


	DEFINE_PRIME2 (lime_flight_vulkan_window_create);
	DEFINE_PRIME3v (lime_flight_vulkan_window_update);
	DEFINE_PRIME1v (lime_flight_vulkan_set_vsync_mode);
	DEFINE_PRIME7 (lime_flight_vulkan_window_read_pixels);
	DEFINE_PRIME2 (lime_flight_vulkan_window_take_pixels);
	DEFINE_PRIME1v (lime_flight_vulkan_window_destroy);

	#else

	#define _TBYTES _OBJ (_I32 _BYTES)
	#define _TCFFIPOINTER _DYN

	HL_PRIM HL_CFFIPointer* HL_NAME(hl_flight_vulkan_window_create) (Bytes* handles, bool transparent) {

		return HLCFFIPointer (CreateFlightVulkanWindow (handles ? handles->b : 0, handles ? handles->length : 0, transparent));

	}


	HL_PRIM void HL_NAME(hl_flight_vulkan_window_update) (HL_CFFIPointer* handle, int width, int height) {

		if (!handle || !handle->ptr) return;
		FlightVulkanWindow* window = (FlightVulkanWindow*)handle->ptr;
		window->width = width;
		window->height = height;

	}


	HL_PRIM void HL_NAME(hl_flight_vulkan_set_vsync_mode) (int vsyncMode) {

		requestedVSyncMode = vsyncMode;

	}


	HL_PRIM bool HL_NAME(hl_flight_vulkan_window_read_pixels) (HL_CFFIPointer* handle, double x, double y, double width, double height,
		bool hasRect, Bytes* size) {

		if (!handle || !handle->ptr || !size || size->length < 8) return false;
		FlightVulkanWindow* window = (FlightVulkanWindow*)handle->ptr;
		Rectangle rect = { height, width, x, y };
		bool read = window->ReadPixels (hasRect ? &rect : 0);
		int32_t dimensions[2] = { read ? window->read.width : 0, read ? window->read.height : 0 };
		memcpy (size->b, dimensions, 8);
		return read;

	}


	HL_PRIM bool HL_NAME(hl_flight_vulkan_window_take_pixels) (HL_CFFIPointer* handle, Bytes* pixels) {

		if (!handle || !handle->ptr || !pixels) return false;
		FlightVulkanWindow* window = (FlightVulkanWindow*)handle->ptr;
		if (window->read.pixels.empty () || (size_t)pixels->length < window->read.pixels.size ()) return false;
		memcpy (pixels->b, &window->read.pixels[0], window->read.pixels.size ());
		window->read.Resize (0, 0);
		return true;

	}


	HL_PRIM void HL_NAME(hl_flight_vulkan_window_destroy) (HL_CFFIPointer* handle) {

		if (!handle || !handle->ptr) return;
		delete (FlightVulkanWindow*)handle->ptr;
		handle->ptr = 0;

	}


	DEFINE_HL_PRIM (_TCFFIPOINTER, hl_flight_vulkan_window_create, _TBYTES _BOOL);
	DEFINE_HL_PRIM (_VOID, hl_flight_vulkan_window_update, _TCFFIPOINTER _I32 _I32);
	DEFINE_HL_PRIM (_VOID, hl_flight_vulkan_set_vsync_mode, _I32);
	DEFINE_HL_PRIM (_BOOL, hl_flight_vulkan_window_read_pixels, _TCFFIPOINTER _F64 _F64 _F64 _F64 _BOOL _TBYTES);
	DEFINE_HL_PRIM (_BOOL, hl_flight_vulkan_window_take_pixels, _TCFFIPOINTER _TBYTES);
	DEFINE_HL_PRIM (_VOID, hl_flight_vulkan_window_destroy, _TCFFIPOINTER);

	#endif

}
