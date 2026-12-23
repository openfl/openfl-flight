// What Lime 8.4's carried Vulkan code takes from the rest of Lime's native library: its CFFI and HashLink
// declarations, CFFIPointer, Bytes and the window. Lime declares them in system/CFFI.h, system/CFFIPointer.h,
// utils/Bytes.h and ui/Window.h, which include/ holds in the same paths, trimmed to what that code uses.
#ifndef FLIGHTHOST_LIME_VULKAN_SUPPORT_H
#define FLIGHTHOST_LIME_VULKAN_SUPPORT_H

// Lime compiles its Vulkan code with LIME_VULKAN wherever it builds it, as here
#ifndef LIME_VULKAN
#define LIME_VULKAN 1
#endif

#include <system/CFFI.h>
#include <system/CFFIPointer.h>
#include <utils/Bytes.h>
#include <ui/Window.h>

#endif
