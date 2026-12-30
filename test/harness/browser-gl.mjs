// The WebGL backend every browser check launches Chromium with, so the harness, the suites, the smoke checks and
// CI all draw through the same one.
//
// ANGLE over Mesa's GL through EGL (llvmpipe) gives WebGL2 with or without an X display. ANGLE's SwiftShader needs
// a Vulkan device, which some containers cannot create ("Internal Vulkan error (-3)"), and then pages get no
// WebGL2 at all. OPENFL_BROWSER_ANGLE picks another ANGLE backend (for example swiftshader or vulkan) where one is
// wanted.
export const browserAngle = process.env.OPENFL_BROWSER_ANGLE || 'gl-egl';

export const browserGLArgs = browserAngle === 'swiftshader'
  ? ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader']
  : ['--use-gl=angle', `--use-angle=${browserAngle}`, '--ignore-gpu-blocklist'];

// SwiftShader itself, for the one check that compares a SwiftShader-specific edge color
export const swiftShaderGLArgs = ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'];
