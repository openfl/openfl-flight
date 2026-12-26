Vulkan headers (Khronos, Apache-2.0), as SDL bundles them in `src/video/khronos` at the SDL commit Lime 8.4
pins (5d249570393f7a37e037abf22cd6012a4cc56a71, VK_HEADER_VERSION 275), which is where Lime's Vulkan code finds them.
Only the core headers are kept; the platform surface headers are not used. See LICENSE and THIRD_PARTY_NOTICES.md.
