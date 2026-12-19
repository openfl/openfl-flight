# Lime 8.3.2 dependency inventory

The baseline pins are in [vendored-sources.json](../test/harness/vendored-sources.json).
Lime 8.3.2 is the release used by the guarded OpenFL 9.5.2 reference. Its
downloaded `src/lime` matched the installed haxelib source digest.
HaxeFlixel 6.2.1 declares both libraries as dependencies and its version
macro accepts Lime 8.0.2 and OpenFL 9.2.2 or newer. The pinned 3.3.1 demo
checkout supplies **FlxInvaders** and **Mode**, which depend on core Flixel
and need no addon haxelibs.

## Shared objects and lifecycle

| Contract | Evidence and behavior to preserve |
| --- | --- |
| Application identity | OpenFL's `display/Application.hx` extends `lime.app.Application`. `Lib.application` reaches that application. HaxeFlixel `FlxSave.hx` reads `lime.app.Application.current`, subscribes to its `onExit`, and reads company metadata through `Lib.current.stage.application.meta`. Both routes need the same live metadata and exit lifecycle. |
| Window and render context identity | OpenFL's `display/Window.hx` extends `lime.ui.Window`, and `Stage.window` is passed through to HaxeFlixel. `FlxG` resizes via `Lib.application.window.resize` and selects a render method from `stage.window.context.type`. `BitmapFrontEnd` uses the renderer's GL context, texture path, and GL limits. |
| Keyboard and text input | OpenFL `Stage` wires Lime window activation, focus, mouse, keyboard, text, render, sizing, and closure signals. `FlxInputTextManager` also subscribes directly to Lime key signals, with priority 1000, and enables text input on that same window. `FlxInputText` sends a Lime rectangle to `setTextInputRect` and uses the window's scale. Both subscribers must see the shared host events. |
| Font and asset identity | OpenFL Font, AssetManifest, and AssetLibrary extend their Lime equivalents. OpenFL Future, Promise, AssetBundle, and ObjectPool are Lime typedefs under the reference build. Flixel loads OpenFL assets and uses Lime Future and Promise semantics, including chaining, progress, errors, and completion. |
| Shared backing data | The reference adapts Lime Image, AudioBuffer, ByteArray, GL handles, and typed array views. Flixel relies on OpenFL assets and bitmap/audio objects carrying those live backing values. `AssetFrontEnd` opens a Lime VorbisFile for compressed sound and interacts with the OpenFL sound buffer. |
| Controller and clipboard delivery | OpenFL converts Lime Gamepad/Joystick and window inputs into OpenFL events. Flixel typically listens to the OpenFL surface; its input text uses Lime Clipboard directly. Keep shared state such as clipboard and focus coherent across the facades. |

These are measured or source-defined coupling points. In particular, the
reference inheritance is evidence about consumers, not a requirement to add
new `#if lime` branches to the Flight implementation.

## Lime tools and generated outputs

I ran `lime display` and `lime update` for HTML5 and Linux in isolated copies
of both unmodified demos, and built FlxInvaders for HTML5. I also type-checked
the generated FlxInvaders release HXML for both targets for the member inventory.

- Both demos set the app title, company, application class, Flixel preloader,
  window dimensions, background, frame rate, hardware and vsync options, output
  directory, source path, assets, and core flixel dependency through Project.xml.
  Platform sections control resizability, orientation, fullscreen, and mobile
  inputs. Release builds set `FLX_NO_DEBUG` and `NAPE_RELEASE_BUILD`; they
  both set `FLX_NO_HEALTH`, Linux adds `FLX_NO_TOUCH`, and Mode adds
  `FLX_RECORD`. The OpenFL and Lime include files supply the resource
  macros and `FlxDefines.run()` completes the framework-specific defaults.
- HTML5 update emitted `haxe/ApplicationMain.hx`,
  `haxe/ManifestResources.hx`, debug/final/release HXML, `bin/index.html`,
  `bin/favicon.png`, the default asset manifest, and copied assets. Build
  emitted `bin/FlxInvaders.js`. The tool tried to convert the Flixel TTFs to
  WOFF and warned that conversion was unavailable locally.
- Linux update emitted the shared Haxe bootstrap and resources, three HXML
  variants, copied asset files, and the default manifest. The normal Linux
  build uses the generated `-cpp` HXML to stage C++, then invokes hxcpp
  with the architecture define, copies the Lime NDLLs and places the
  executable in `bin`. Linux was type-checked here; I did not run the
  native application.
- In the Lime tool sources, `test` continues from update/build into the
  platform run step. The HTML5 runner serves the output and opens the browser.
  Linux launches the built executable in its application directory, passing
  launch arguments and the live-reload flag.

The generated release HXML selects these defines in addition to the
three versioned haxelibs and the Flixel project defines above.

| Target | Generated defines |
| --- | --- |
| HTML5 | `html5`, `web`, `openfl-html5`, `lime-html5`, `lime-canvas`, `lime-dom`, `lime-webgl`, `lime-howlerjs`, `howlerjs`, `lime-threads`, `no-compilation`, `tools=8.3.2` |
| Linux | `linux`, `desktop`, `native`, `openfl-native`, `lime-native`, `lime-cffi`, `lime-opengl`, `lime-openal`, `lime-openalsoft`, `lime-vorbis`, `lime-curl`, `lime-cairo`, `lime-harfbuzz`, `lime-threads`, `lime-threads-deque`, `no-compilation`, `tools=8.3.2` |

## Lime types and members

The appendix groups types and members by package and framework. It combines
compiler-resolved field accesses from the two desktop/web target families
with a source scan of imports and qualified references across the pinned
framework trees, including inactive conditional branches. A blank member
cell means this evidence established a type reference only. Private Lime
types are included where the framework touches them. Dynamic sends and
branches only reachable on unbuilt platforms can expose additional members;
the table is a measured dependency inventory, not a claim of runtime coverage
on those targets.

### `lime._internal.backend.html5`

| Type | OpenFL 9.5.2 members | HaxeFlixel 6.2.1 members |
| --- | --- | --- |
| `HTML5WebGL2RenderContext` | `ACTIVE_UNIFORMS`, `ALPHA`, `ALWAYS`, `ARRAY_BUFFER`, `BACK`, `BLEND`, `CCW`, `CLAMP_TO_EDGE`, `COLOR_ATTACHMENT0`, `COLOR_BUFFER_BIT`, `COMPILE_STATUS`, `CULL_FACE`, `CW`, `DECR`, `DECR_WRAP`, `DEPTH_ATTACHMENT`, `DEPTH_BUFFER_BIT`, `DEPTH_COMPONENT16`, `DEPTH_STENCIL`, `DEPTH_STENCIL_ATTACHMENT`, `DEPTH_TEST`, `DST_ALPHA`, `DST_COLOR`, `DYNAMIC_DRAW`, `ELEMENT_ARRAY_BUFFER`, `EQUAL`, `FLOAT`, `FRAGMENT_SHADER`, `FRAMEBUFFER`, `FRAMEBUFFER_COMPLETE`, `FRONT`, `FRONT_AND_BACK`, `FUNC_ADD`, `FUNC_REVERSE_SUBTRACT`, `GEQUAL`, `GREATER`, `INCR`, `INCR_WRAP`, `INT`, `INVERT`, `KEEP`, `LEQUAL`, `LESS`, `LINEAR`, `LINEAR_MIPMAP_LINEAR`, `LINEAR_MIPMAP_NEAREST`, `LINK_STATUS`, `MAX_TEXTURE_IMAGE_UNITS`, `MAX_TEXTURE_SIZE`, `MAX_VIEWPORT_DIMS`, `NEAREST`, `NEAREST_MIPMAP_LINEAR`, `NEAREST_MIPMAP_NEAREST`, `NEVER`, `NONE`, `NOTEQUAL`, `ONE`, `ONE_MINUS_DST_ALPHA`, `ONE_MINUS_DST_COLOR`, `ONE_MINUS_SRC_ALPHA`, `ONE_MINUS_SRC_COLOR`, `RENDERBUFFER`, `RENDERER`, `REPEAT`, `REPLACE`, `RGBA`, `SCISSOR_TEST`, `SHADING_LANGUAGE_VERSION`, `SRC_ALPHA`, `SRC_COLOR`, `STATIC_DRAW`, `STENCIL_ATTACHMENT`, `STENCIL_BUFFER_BIT`, `STENCIL_INDEX8`, `STENCIL_TEST`, `TEXTURE0`, `TEXTURE_2D`, `TEXTURE_CUBE_MAP`, `TEXTURE_CUBE_MAP_NEGATIVE_X`, `TEXTURE_CUBE_MAP_NEGATIVE_Y`, `TEXTURE_CUBE_MAP_NEGATIVE_Z`, `TEXTURE_CUBE_MAP_POSITIVE_X`, `TEXTURE_CUBE_MAP_POSITIVE_Y`, `TEXTURE_CUBE_MAP_POSITIVE_Z`, `TEXTURE_MAG_FILTER`, `TEXTURE_MIN_FILTER`, `TEXTURE_WRAP_S`, `TEXTURE_WRAP_T`, `TRIANGLES`, `UNPACK_PREMULTIPLY_ALPHA_WEBGL`, `UNSIGNED_BYTE`, `UNSIGNED_SHORT`, `VENDOR`, `VERSION`, `VERTEX_SHADER`, `ZERO`, `readPixels`, `uniform3fv`, `uniform4fv` |  |
| `HTML5Window` | `getFrameRate`, `setFrameRate`, `setTextInputEnabled` | `setTextInputEnabled` |

### `lime._internal.backend.native`

| Type | OpenFL 9.5.2 members | HaxeFlixel 6.2.1 members |
| --- | --- | --- |
| `NativeCFFI` | `lime_gamepad_get_device_guid`, `lime_gamepad_get_device_name`, `lime_hb_buffer_set_cluster_level`, `lime_hb_buffer_set_direction`, `lime_hb_buffer_set_language`, `lime_hb_buffer_set_script`, `lime_hb_ft_font_set_load_flags` | — |
| `NativeOpenGLRenderContext` | `ACTIVE_UNIFORMS`, `ALPHA`, `ALWAYS`, `ARRAY_BUFFER`, `BACK`, `BLEND`, `CCW`, `CLAMP_TO_EDGE`, `COLOR_ATTACHMENT0`, `COLOR_BUFFER_BIT`, `COMPILE_STATUS`, `CULL_FACE`, `CW`, `DECR`, `DECR_WRAP`, `DEPTH24_STENCIL8`, `DEPTH_ATTACHMENT`, `DEPTH_BUFFER_BIT`, `DEPTH_COMPONENT16`, `DEPTH_STENCIL_ATTACHMENT`, `DEPTH_TEST`, `DST_ALPHA`, `DST_COLOR`, `DYNAMIC_DRAW`, `ELEMENT_ARRAY_BUFFER`, `EQUAL`, `FLOAT`, `FRAGMENT_SHADER`, `FRAMEBUFFER`, `FRAMEBUFFER_COMPLETE`, `FRONT`, `FRONT_AND_BACK`, `FUNC_ADD`, `FUNC_REVERSE_SUBTRACT`, `GEQUAL`, `GREATER`, `INCR`, `INCR_WRAP`, `INT`, `INVERT`, `KEEP`, `LEQUAL`, `LESS`, `LINEAR`, `LINEAR_MIPMAP_LINEAR`, `LINEAR_MIPMAP_NEAREST`, `LINK_STATUS`, `MAX_TEXTURE_IMAGE_UNITS`, `MAX_TEXTURE_SIZE`, `NEAREST`, `NEAREST_MIPMAP_LINEAR`, `NEAREST_MIPMAP_NEAREST`, `NEVER`, `NONE`, `NOTEQUAL`, `ONE`, `ONE_MINUS_DST_ALPHA`, `ONE_MINUS_DST_COLOR`, `ONE_MINUS_SRC_ALPHA`, `ONE_MINUS_SRC_COLOR`, `RENDERBUFFER`, `RENDERER`, `REPEAT`, `REPLACE`, `RGBA`, `SCISSOR_TEST`, `SHADING_LANGUAGE_VERSION`, `SRC_ALPHA`, `SRC_COLOR`, `STATIC_DRAW`, `STENCIL_ATTACHMENT`, `STENCIL_BUFFER_BIT`, `STENCIL_INDEX8`, `STENCIL_TEST`, `TEXTURE0`, `TEXTURE_2D`, `TEXTURE_CUBE_MAP`, `TEXTURE_CUBE_MAP_NEGATIVE_X`, `TEXTURE_CUBE_MAP_NEGATIVE_Y`, `TEXTURE_CUBE_MAP_NEGATIVE_Z`, `TEXTURE_CUBE_MAP_POSITIVE_X`, `TEXTURE_CUBE_MAP_POSITIVE_Y`, `TEXTURE_CUBE_MAP_POSITIVE_Z`, `TEXTURE_MAG_FILTER`, `TEXTURE_MIN_FILTER`, `TEXTURE_WRAP_S`, `TEXTURE_WRAP_T`, `TRIANGLES`, `UNSIGNED_BYTE`, `UNSIGNED_SHORT`, `VENDOR`, `VERSION`, `VERTEX_SHADER`, `ZERO`, `activeTexture`, `attachShader`, `bindAttribLocation`, `bindBuffer`, `bindFramebuffer`, `bindRenderbuffer`, `bindTexture`, `blendEquation`, `blendFunc`, `blendFuncSeparate`, `checkFramebufferStatus`, `clear`, `clearColor`, `clearDepthf`, `clearStencil`, `colorMask`, `compileShader`, `createBuffer`, `createFramebuffer`, `createProgram`, `createRenderbuffer`, `createShader`, `createTexture`, `cullFace`, `deleteBuffer`, `deleteFramebuffer`, `deleteRenderbuffer`, `deleteShader`, `deleteTexture`, `depthFunc`, `depthMask`, `disable`, `disableVertexAttribArray`, `drawArrays`, `drawElements`, `enable`, `enableVertexAttribArray`, `framebufferRenderbuffer`, `framebufferTexture2D`, `frontFace`, `generateMipmap`, `getActiveUniform`, `getAttribLocation`, `getExtension`, `getParameter`, `getProgramInfoLog`, `getProgramParameter`, `getShaderInfoLog`, `getShaderParameter`, `getUniformLocation`, `linkProgram`, `readPixels`, `renderbufferStorage`, `scissor`, `shaderSource`, `stencilFunc`, `stencilMask`, `stencilOpSeparate`, `texImage2D`, `texParameterf`, `texParameteri`, `uniform1f`, `uniform1i`, `uniform2f`, `uniform2fv`, `uniform2i`, `uniform3f`, `uniform3fv`, `uniform3i`, `uniform4f`, `uniform4fv`, `uniform4i`, `uniformMatrix2fv`, `uniformMatrix3fv`, `uniformMatrix4fv`, `useProgram`, `vertexAttrib1f`, `vertexAttrib2f`, `vertexAttrib3f`, `vertexAttrib4f`, `vertexAttribPointer`, `viewport` | `getParameter` |
| `NativeWindow` | `contextFlip`, `getFrameRate`, `render`, `setFrameRate`, `setMaximized`, `setTextInputEnabled` | `setTextInputEnabled` |

### `lime._internal.graphics`

| Type | OpenFL 9.5.2 members | HaxeFlixel 6.2.1 members |
| --- | --- | --- |
| `ImageCanvasUtil` | `convertToCanvas`, `convertToData`, `createImageData`, `sync` | — |
| `ImageDataUtil` | `displaceMap`, `gaussianBlur` | — |

### `lime._internal.macros`

| Type | OpenFL 9.5.2 members | HaxeFlixel 6.2.1 members |
| --- | --- | --- |
| `AssetsMacro` | `embedByteArray` | — |

### `lime.app`

| Type | OpenFL 9.5.2 members | HaxeFlixel 6.2.1 members |
| --- | --- | --- |
| `Application` | `__checkForAllWindowsClosed`, `__onModuleExit`, `__onWindowClose`, `__window`, `__windowByID`, `__windows`, `addModule`, `current`, `deviceOrientation`, `exec`, `extends`, `get_deviceOrientation`, `meta`, `onCreateWindow`, `onDisplayOrientationChange`, `onUpdate`, `onWindowCreate`, `removeModule` | `__window`, `current`, `meta` |
| `Event` |  | — |
| `Future` | `new`, `onComplete`, `onError`, `onProgress`, `then`, `withError`, `withValue` | `onComplete`, `onError`, `onProgress`, `then`, `withValue` |
| `IModule` | `implements` | — |
| `Module` | `onExit` | `onExit` |
| `Promise` | `complete`, `completeWith`, `error`, `future`, `new`, `progress` | `complete`, `error`, `future`, `new`, `progress` |
| `Promise_openfl_display_BitmapData` | `complete`, `error`, `future`, `new`, `progress` | — |
| `Promise_openfl_display_MovieClip` | `completeWith`, `error`, `future`, `new` | — |
| `Promise_openfl_media_Sound` | `complete`, `error`, `future`, `new`, `progress` | — |
| `Promise_openfl_text_Font` | `complete`, `error`, `future`, `new`, `progress` | — |
| `Promise_openfl_utils_ByteArray` | `complete`, `error`, `future`, `new`, `progress` | — |
| `_Event_Array_String__Void` | `add` | — |
| `_Event_Dynamic_Void` | `add`, `cancel` | — |
| `_Event_Float_Float_Float_Void` | `add` | — |
| `_Event_Float_Float_Int_Void` | `add`, `cancel` | — |
| `_Event_Float_Float_Void` | `add` | — |
| `_Event_Float_Float_lime_ui_MouseButton_Void` | `add`, `cancel` | — |
| `_Event_Float_Float_lime_ui_MouseWheelMode_Void` | `add`, `cancel` | — |
| `_Event_Int_Int_Void` | `add`, `remove` | — |
| `_Event_Int_Void` | `add`, `canceled`, `remove` | `add` |
| `_Event_Int_lime_system_Orientation_Void` | `add`, `remove` | — |
| `_Event_String_Int_Int_Void` | `add` | — |
| `_Event_String_Void` | `add`, `cancel`, `has`, `remove` | — |
| `_Event_Void_Void` | `add`, `cancel`, `canceled`, `dispatch`, `has`, `new`, `remove` | — |
| `_Event_lime_graphics_RenderContext_Void` | `add`, `cancel` | — |
| `_Event_lime_ui_GamepadAxis_Float_Void` | `add` | — |
| `_Event_lime_ui_GamepadButton_Void` | `add` | — |
| `_Event_lime_ui_Gamepad_Void` | `add`, `remove` | — |
| `_Event_lime_ui_KeyCode_lime_ui_KeyModifier_Void` | `add`, `cancel`, `remove` | `add`, `has`, `remove` |
| `_Event_lime_ui_Touch_Void` | `add`, `remove` | — |
| `_Event_lime_ui_Window_Void` | `add`, `dispatch`, `remove` | — |

### `lime.graphics`

| Type | OpenFL 9.5.2 members | HaxeFlixel 6.2.1 members |
| --- | --- | --- |
| `CairoRenderContext` |  | — |
| `Canvas2DRenderContext` |  | — |
| `DOMRenderContext` |  | — |
| `GLRenderContext` |  | — |
| `Image` | `buffer`, `clone`, `colorTransform`, `copyChannel`, `copyPixels`, `data`, `dirty`, `encode`, `fillRect`, `floodFill`, `format`, `fromBase64`, `fromBytes`, `fromCanvas`, `fromFile`, `getColorBoundsRect`, `getPixel`, `getPixel32`, `getPixels`, `get_data`, `get_format`, `get_premultiplied`, `get_rect`, `get_src`, `get_transparent`, `height`, `loadFromBase64`, `loadFromBytes`, `loadFromFile`, `merge`, `new`, `powerOfTwo`, `premultiplied`, `rect`, `scroll`, `setPixel`, `setPixel32`, `setPixels`, `set_format`, `set_premultiplied`, `set_transparent`, `src`, `threshold`, `transparent`, `type`, `version`, `width` | `fromBytes`, `loadFromBase64` |
| `ImageBuffer` | `__srcCanvas`, `__srcContext`, `__srcImage`, `__srcImageData`, `bitsPerPixel`, `data`, `format`, `get_src`, `height`, `new`, `premultiplied`, `width` | — |
| `ImageChannel` | `ALPHA`, `BLUE`, `GREEN`, `RED` | — |
| `ImageFileFormat` | `JPEG`, `PNG` | — |
| `ImageType` | `CANVAS`, `DATA` | — |
| `OpenGLES2RenderContext` |  | — |
| `OpenGLES3RenderContext` |  | — |
| `OpenGLRenderContext` |  |  |
| `PixelFormat` |  | — |
| `RenderContext` | `attributes`, `cairo`, `canvas2D`, `dom`, `gles2`, `gles3`, `type`, `version`, `webgl` | `type` |
| `RenderContextAttributes` | `antialiasing`, `background`, `colorDepth` | — |
| `RenderContextType` | `WEBGL` |  |
| `WebGL2RenderContext` |  |  |
| `WebGLRenderContext` |  | — |

### `lime.graphics._WebGL2RenderContext`

| Type | OpenFL 9.5.2 members | HaxeFlixel 6.2.1 members |
| --- | --- | --- |
| `WebGL2RenderContext_Impl_` | `__tempPointer`, `uniform2fv` | — |

### `lime.graphics._WebGLRenderContext`

| Type | OpenFL 9.5.2 members | HaxeFlixel 6.2.1 members |
| --- | --- | --- |
| `WebGLRenderContext_Impl_` | `bufferData`, `compressedTexImage2D`, `texImage2D`, `uniformMatrix2fv`, `uniformMatrix3fv`, `uniformMatrix4fv` | — |

### `lime.graphics.cairo`

| Type | OpenFL 9.5.2 members | HaxeFlixel 6.2.1 members |
| --- | --- | --- |
| `Cairo` | `antialias`, `arc`, `clip`, `closePath`, `currentPoint`, `curveTo`, `fill`, `fillPreserve`, `fillRule`, `get_antialias`, `get_currentPoint`, `get_hasCurrentPoint`, `get_target`, `hasCurrentPoint`, `identityMatrix`, `inFill`, `inStroke`, `lineCap`, `lineJoin`, `lineTo`, `lineWidth`, `matrix`, `miterLimit`, `moveTo`, `new`, `newPath`, `paint`, `paintWithAlpha`, `rectangle`, `resetClip`, `restore`, `save`, `scale`, `setFontSize`, `setOperator`, `setSourceRGB`, `setSourceSurface`, `set_antialias`, `set_fillRule`, `set_fontFace`, `set_fontOptions`, `set_lineCap`, `set_lineJoin`, `set_lineWidth`, `set_matrix`, `set_miterLimit`, `set_source`, `showGlyphs`, `source`, `stroke`, `strokePreserve`, `transform`, `translate` | — |
| `CairoAntialias` | `GOOD`, `NONE` | — |
| `CairoExtend` | `NONE`, `PAD`, `REPEAT` | — |
| `CairoFTFontFace` | `create` | — |
| `CairoFillRule` |  | — |
| `CairoFilter` | `GOOD`, `NEAREST` | — |
| `CairoFontFace` |  | — |
| `CairoFontOptions` | `antialias`, `hintMetrics`, `hintStyle`, `new` | — |
| `CairoGlyph` | `new` | — |
| `CairoHintMetrics` | `OFF` | — |
| `CairoHintStyle` | `NONE`, `SLIGHT` | — |
| `CairoImageSurface` | `fromImage`, `height`, `width` | — |
| `CairoLineCap` |  | — |
| `CairoLineJoin` |  | — |
| `CairoOperator` | `ADD`, `DARKEN`, `DIFFERENCE`, `HARD_LIGHT`, `LIGHTEN`, `MULTIPLY`, `OVER`, `OVERLAY`, `SCREEN` | — |
| `CairoPattern` | `addColorStopRGBA`, `createForSurface`, `createLinear`, `createRGB`, `createRGBA`, `createRadial`, `extend`, `filter`, `matrix` | — |
| `CairoSurface` |  | — |

### `lime.graphics.cairo._CairoFTFontFace`

| Type | OpenFL 9.5.2 members | HaxeFlixel 6.2.1 members |
| --- | --- | --- |
| `CairoFTFontFace_Impl_` | `create` | — |

### `lime.graphics.cairo._CairoFontOptions`

| Type | OpenFL 9.5.2 members | HaxeFlixel 6.2.1 members |
| --- | --- | --- |
| `CairoFontOptions_Impl_` | `_new`, `set_antialias`, `set_hintMetrics`, `set_hintStyle` | — |

### `lime.graphics.cairo._CairoImageSurface`

| Type | OpenFL 9.5.2 members | HaxeFlixel 6.2.1 members |
| --- | --- | --- |
| `CairoImageSurface_Impl_` | `fromImage`, `get_height`, `get_width` | — |

### `lime.graphics.cairo._CairoPattern`

| Type | OpenFL 9.5.2 members | HaxeFlixel 6.2.1 members |
| --- | --- | --- |
| `CairoPattern_Impl_` | `addColorStopRGBA`, `createForSurface`, `createLinear`, `createRGB`, `createRGBA`, `createRadial`, `get_extend`, `get_matrix`, `set_extend`, `set_filter`, `set_matrix` | — |

### `lime.graphics.cairo._CairoSurface`

| Type | OpenFL 9.5.2 members | HaxeFlixel 6.2.1 members |
| --- | --- | --- |
| `CairoSurface_Impl_` | `flush` | — |

### `lime.graphics.opengl`

| Type | OpenFL 9.5.2 members | HaxeFlixel 6.2.1 members |
| --- | --- | --- |
| `GL` | `FLOAT_MAT2`, `FLOAT_MAT3`, `FLOAT_MAT4`, `FLOAT_VEC2`, `FLOAT_VEC3`, `FLOAT_VEC4`, `FUNC_ADD`, `VERSION`, `context`, `getParameter`, `type`, `version` | `MAX_TEXTURE_SIZE`, `context`, `getParameter` |
| `GLActiveInfo` | `name`, `size`, `type` | — |
| `GLBuffer` |  | — |
| `GLFramebuffer` |  | — |
| `GLProgram` |  | — |
| `GLRenderbuffer` |  | — |
| `GLShader` |  | — |
| `GLTexture` |  | — |
| `GLUniformLocation` |  | — |

### `lime.graphics.opengl.ext`

| Type | OpenFL 9.5.2 members | HaxeFlixel 6.2.1 members |
| --- | --- | --- |
| `KHR_debug` | `DEBUG_OUTPUT`, `DEBUG_OUTPUT_SYNCHRONOUS` | — |

### `lime.math`

| Type | OpenFL 9.5.2 members | HaxeFlixel 6.2.1 members |
| --- | --- | --- |
| `ARGB` | `a`, `b`, `g`, `r` | — |
| `ColorMatrix` |  | — |
| `Matrix3` | `identity`, `new`, `setTo`, `tx`, `ty` | — |
| `Matrix4` | `new` | — |
| `RGBA` | `a`, `b`, `g`, `r`, `readUInt8`, `writeUInt8` | — |
| `Rectangle` | `height`, `new`, `setTo`, `width`, `x`, `y` | `new` |
| `Vector2` | `new`, `setTo`, `x`, `y` | — |
| `Vector4` | `new`, `x`, `z` | — |

### `lime.math._Matrix3`

| Type | OpenFL 9.5.2 members | HaxeFlixel 6.2.1 members |
| --- | --- | --- |
| `Matrix3_Impl_` | `_new`, `identity`, `setTo` | — |

### `lime.math._Matrix4`

| Type | OpenFL 9.5.2 members | HaxeFlixel 6.2.1 members |
| --- | --- | --- |
| `Matrix4_Impl_` | `_new`, `append`, `createOrtho`, `get`, `identity`, `set` | — |

### `lime.math._RGBA`

| Type | OpenFL 9.5.2 members | HaxeFlixel 6.2.1 members |
| --- | --- | --- |
| `RGBA_Impl_` | `__alpha16`, `__clamp`, `a16`, `unmult` | — |

### `lime.math._Rectangle`

| Type | OpenFL 9.5.2 members | HaxeFlixel 6.2.1 members |
| --- | --- | --- |
| `LimeRectangle` |  | — |

### `lime.media`

| Type | OpenFL 9.5.2 members | HaxeFlixel 6.2.1 members |
| --- | --- | --- |
| `AudioBuffer` | `__srcVorbisFile`, `bitsPerSample`, `channels`, `data`, `dispose`, `fromBytes`, `fromFile`, `fromVorbisFile`, `get_src`, `loadFromFile`, `loadFromFiles`, `new`, `sampleRate`, `src` | — |
| `AudioContext` | `openal`, `type`, `web` | — |
| `AudioContextType` |  | — |
| `AudioManager` | `context` | — |
| `AudioSource` | `buffer`, `currentTime`, `dispose`, `gain`, `get_currentTime`, `get_position`, `init`, `loops`, `new`, `offset`, `onComplete`, `play`, `position`, `set_currentTime`, `set_gain`, `set_loops`, `set_position`, `stop` | `set_pitch` |
| `OpenALAudioContext` | `bufferData`, `createSource`, `deleteBuffers`, `deleteSource`, `genBuffers`, `getSourcei`, `source3f`, `sourcePlay`, `sourceQueueBuffer`, `sourceQueueBuffers`, `sourceStop`, `sourceUnqueueBuffers`, `sourcef` | — |
| `WebAudioContext` | `sampleRate` | — |

### `lime.media.openal`

| Type | OpenFL 9.5.2 members | HaxeFlixel 6.2.1 members |
| --- | --- | --- |
| `AL` | `BUFFERS_PROCESSED`, `FORMAT_STEREO16`, `GAIN`, `PITCH`, `PLAYING`, `POSITION`, `SOURCE_STATE` | — |
| `ALBuffer` |  | — |
| `ALSource` |  | — |

### `lime.media.vorbis`

| Type | OpenFL 9.5.2 members | HaxeFlixel 6.2.1 members |
| --- | --- | --- |
| `VorbisFile` | `fromFile`, `pcmTotal` | `clear`, `fromFile` |

### `lime.net`

| Type | OpenFL 9.5.2 members | HaxeFlixel 6.2.1 members |
| --- | --- | --- |
| `HTTPRequest` | `new` | — |
| `HTTPRequestHeader` | `name`, `new`, `value` | — |
| `HTTPRequestMethod` |  | — |

### `lime.net._HTTPRequest`

| Type | OpenFL 9.5.2 members | HaxeFlixel 6.2.1 members |
| --- | --- | --- |
| `AbstractHTTPRequest` | `responseData` | — |

### `lime.net`

| Type | OpenFL 9.5.2 members | HaxeFlixel 6.2.1 members |
| --- | --- | --- |
| `_HTTPRequest_Bytes` | `extends`, `load` | — |
| `_HTTPRequest_String` | `load`, `new` | — |
| `_HTTPRequest_openfl_utils_ByteArray` | `new` | — |
| `_IHTTPRequest` | `cancel`, `contentType`, `data`, `enableResponseHeaders`, `followRedirects`, `formData`, `headers`, `manageCookies`, `method`, `responseHeaders`, `responseStatus`, `timeout`, `uri`, `userAgent`, `withCredentials` | — |

### `lime.system`

| Type | OpenFL 9.5.2 members | HaxeFlixel 6.2.1 members |
| --- | --- | --- |
| `BackgroundWorker` | `cancel`, `canceled`, `doWork`, `new`, `onComplete`, `onError`, `onProgress`, `run`, `sendComplete`, `sendError`, `sendProgress` | — |
| `CFFIPointer` |  | — |
| `Clipboard` | `get_text`, `set_text`, `text` | `get_text`, `set_text`, `text` |
| `Display` | `bounds`, `currentMode`, `orientation`, `safeArea`, `supportedModes` | — |
| `DisplayMode` | `height`, `refreshRate`, `width` | — |
| `Endian` | `BIG_ENDIAN`, `LITTLE_ENDIAN` | — |
| `Locale` | `currentLocale` | — |
| `Orientation` |  | — |
| `Sensor` | `getSensors`, `onUpdate` | — |
| `SensorType` | `ACCELEROMETER` | — |
| `System` | `applicationDirectory`, `applicationStorageDirectory`, `desktopDirectory`, `deviceModel`, `documentsDirectory`, `endianness`, `exit`, `fontsDirectory`, `getDisplay`, `getTimer`, `get_applicationDirectory`, `get_applicationStorageDirectory`, `get_desktopDirectory`, `get_documentsDirectory`, `get_endianness`, `get_fontsDirectory`, `get_numDisplays`, `get_platformLabel`, `get_platformName`, `get_userDirectory`, `numDisplays`, `openFile`, `openURL`, `platformLabel`, `platformName`, `platformVersion`, `userDirectory` | `applicationStorageDirectory`, `get_applicationStorageDirectory` |

### `lime.system._Endian`

| Type | OpenFL 9.5.2 members | HaxeFlixel 6.2.1 members |
| --- | --- | --- |
| `LimeEndian` |  | — |

### `lime.system._Locale`

| Type | OpenFL 9.5.2 members | HaxeFlixel 6.2.1 members |
| --- | --- | --- |
| `Locale_Impl_` | `get_currentLocale`, `get_language`, `get_region` | — |

### `lime.text`

| Type | OpenFL 9.5.2 members | HaxeFlixel 6.2.1 members |
| --- | --- | --- |
| `Font` | `__copyFrom`, `__fontID`, `__fontPath`, `__fontPathWithoutDirectory`, `__fromBytes`, `__fromFile`, `__initializeSource`, `__setSize`, `ascender`, `descender`, `extends`, `loadFromBytes`, `loadFromFile`, `loadFromName`, `name`, `src`, `strikethroughPosition`, `strikethroughThickness`, `underlinePosition`, `underlineThickness`, `unitsPerEM` | `name` |
| `Glyph` |  | — |
| `UTF8String` |  | — |

### `lime.text._Font`

| Type | OpenFL 9.5.2 members | HaxeFlixel 6.2.1 members |
| --- | --- | --- |
| `LimeFont` |  | — |

### `lime.text.harfbuzz`

| Type | OpenFL 9.5.2 members | HaxeFlixel 6.2.1 members |
| --- | --- | --- |
| `HB` | `shape` | — |
| `HBBuffer` | `new` | — |
| `HBBufferClusterLevel` | `CHARACTERS` | — |
| `HBDirection` | `INVALID` | — |
| `HBFTFont` | `new` | — |
| `HBFeature` |  | — |
| `HBFont` |  | — |
| `HBGlyphInfo` | `cluster`, `codepoint` | — |
| `HBGlyphPosition` | `xAdvance`, `xOffset`, `yAdvance`, `yOffset` | — |
| `HBLanguage` | `new` | — |
| `HBScript` | `COMMON` | — |

### `lime.text.harfbuzz._HBBuffer`

| Type | OpenFL 9.5.2 members | HaxeFlixel 6.2.1 members |
| --- | --- | --- |
| `HBBuffer_Impl_` | `_new`, `addString`, `getGlyphInfo`, `getGlyphPositions`, `reset` | — |

### `lime.text.harfbuzz._HBFTFont`

| Type | OpenFL 9.5.2 members | HaxeFlixel 6.2.1 members |
| --- | --- | --- |
| `HBFTFont_Impl_` | `_new` | — |

### `lime.text.harfbuzz._HBLanguage`

| Type | OpenFL 9.5.2 members | HaxeFlixel 6.2.1 members |
| --- | --- | --- |
| `HBLanguage_Impl_` | `_new` | — |

### `lime.ui`

| Type | OpenFL 9.5.2 members | HaxeFlixel 6.2.1 members |
| --- | --- | --- |
| `FileDialog` | `browse`, `new`, `onCancel`, `onSave`, `onSelect`, `onSelectMultiple`, `save` | — |
| `FileDialogType` | `OPEN`, `OPEN_DIRECTORY`, `OPEN_MULTIPLE`, `SAVE` | — |
| `Gamepad` | `__jsGamepad`, `devices`, `guid`, `id`, `name`, `onAxisMove`, `onButtonDown`, `onButtonUp`, `onConnect`, `onDisconnect` | — |
| `GamepadAxis` |  | — |
| `GamepadButton` |  | — |
| `KeyCode` | `A`, `AMPERSAND`, `APPLICATION`, `ASTERISK`, `AT`, `B`, `BACKSLASH`, `BACKSPACE`, `C`, `CAPS_LOCK`, `CARET`, `COLON`, `COMMA`, `D`, `DELETE`, `DOLLAR`, `DOWN`, `E`, `END`, `EQUALS`, `ESCAPE`, `EXCLAMATION`, `F`, `F1`, `F10`, `F11`, `F12`, `F13`, `F14`, `F15`, `F2`, `F3`, `F4`, `F5`, `F6`, `F7`, `F8`, `F9`, `G`, `GRAVE`, `GREATER_THAN`, `H`, `HASH`, `HOME`, `I`, `INSERT`, `J`, `K`, `L`, `LEFT`, `LEFT_ALT`, `LEFT_BRACKET`, `LEFT_CTRL`, `LEFT_META`, `LEFT_PARENTHESIS`, `LEFT_SHIFT`, `LESS_THAN`, `M`, `MINUS`, `N`, `NUMBER_0`, `NUMBER_1`, `NUMBER_2`, `NUMBER_3`, `NUMBER_4`, `NUMBER_5`, `NUMBER_6`, `NUMBER_7`, `NUMBER_8`, `NUMBER_9`, `NUMPAD_0`, `NUMPAD_1`, `NUMPAD_2`, `NUMPAD_3`, `NUMPAD_4`, `NUMPAD_5`, `NUMPAD_6`, `NUMPAD_7`, `NUMPAD_8`, `NUMPAD_9`, `NUMPAD_DECIMAL`, `NUMPAD_DIVIDE`, `NUMPAD_ENTER`, `NUMPAD_MINUS`, `NUMPAD_MULTIPLY`, `NUMPAD_PERIOD`, `NUMPAD_PLUS`, `NUM_LOCK`, `O`, `P`, `PAGE_DOWN`, `PAGE_UP`, `PAUSE`, `PERCENT`, `PERIOD`, `PRINT_SCREEN`, `Q`, `QUESTION`, `QUOTE`, `R`, `RETURN`, `RETURN2`, `RIGHT`, `RIGHT_ALT`, `RIGHT_BRACKET`, `RIGHT_CTRL`, `RIGHT_META`, `RIGHT_PARENTHESIS`, `RIGHT_SHIFT`, `S`, `SCROLL_LOCK`, `SEMICOLON`, `SINGLE_QUOTE`, `SLASH`, `SPACE`, `T`, `TAB`, `U`, `UNDERSCORE`, `UP`, `V`, `W`, `X`, `Y`, `Z` | `RETURN` |
| `KeyModifier` | `altKey`, `capsLock`, `ctrlKey`, `metaKey`, `shiftKey` | `altKey`, `ctrlKey`, `metaKey`, `shiftKey` |
| `MouseButton` |  | — |
| `MouseCursor` | `ARROW`, `CROSSHAIR`, `CUSTOM`, `DEFAULT`, `MOVE`, `POINTER`, `RESIZE_NESW`, `RESIZE_NS`, `RESIZE_NWSE`, `RESIZE_WE`, `TEXT`, `WAIT`, `WAIT_ARROW` | — |
| `MouseWheelMode` | `PIXELS` | — |
| `Touch` | `id`, `onCancel`, `onEnd`, `onMove`, `onStart`, `pressure`, `x`, `y` | — |
| `Window` | `__attributes`, `__backend`, `__fullscreen`, `__height`, `__hidden`, `__maxHeight`, `__maxWidth`, `__maximized`, `__minHeight`, `__minWidth`, `__minimized`, `__scale`, `__title`, `__width`, `__x`, `__y`, `application`, `clickCount`, `close`, `context`, `cursor`, `display`, `element`, `extends`, `focus`, `frameRate`, `fullscreen`, `get_display`, `height`, `id`, `move`, `onActivate`, `onClose`, `onDeactivate`, `onDropFile`, `onEnter`, `onExpose`, `onFocusIn`, `onFocusOut`, `onFullscreen`, `onKeyDown`, `onKeyUp`, `onLeave`, `onMaximize`, `onMinimize`, `onMouseDown`, `onMouseMove`, `onMouseMoveRelative`, `onMouseUp`, `onMouseWheel`, `onMove`, `onRender`, `onRenderContextLost`, `onRenderContextRestored`, `onResize`, `onRestore`, `onTextEdit`, `onTextInput`, `readPixels`, `resize`, `scale`, `setMaxSize`, `setMinSize`, `setTextInputRect`, `set_cursor`, `set_fullscreen`, `set_height`, `set_minimized`, `set_title`, `set_visible`, `set_width`, `set_x`, `set_y`, `stage`, `width` | `__backend`, `context`, `onKeyDown`, `resize`, `setTextInputRect` |
| `WindowAttributes` | `allowHighDPI`, `context`, `height`, `parameters`, `resizable`, `width` | — |

### `lime.ui._KeyModifier`

| Type | OpenFL 9.5.2 members | HaxeFlixel 6.2.1 members |
| --- | --- | --- |
| `KeyModifier_Impl_` | `get_altKey`, `get_capsLock`, `get_ctrlKey`, `get_metaKey`, `get_shiftKey` | `get_altKey`, `get_ctrlKey`, `get_metaKey`, `get_shiftKey` |

### `lime.ui._MouseCursor`

| Type | OpenFL 9.5.2 members | HaxeFlixel 6.2.1 members |
| --- | --- | --- |
| `LimeMouseCursor` |  | — |

### `lime.ui._Window`

| Type | OpenFL 9.5.2 members | HaxeFlixel 6.2.1 members |
| --- | --- | --- |
| `WindowBackend` |  |  |

### `lime.utils`

| Type | OpenFL 9.5.2 members | HaxeFlixel 6.2.1 members |
| --- | --- | --- |
| `ArrayBuffer` |  | — |
| `ArrayBufferView` | `buffer`, `byteLength`, `byteOffset`, `bytesPerElement`, `copyFromArray`, `length`, `new`, `transferElement`, `type` | — |
| `AssetBundle` |  | — |
| `AssetCache` | `audio`, `font`, `image` | — |
| `AssetLibrary` | `cachedAudioBuffers`, `exists`, `extends`, `fromBundle`, `fromManifest`, `getAsset`, `getAudioBuffer`, `getBytes`, `getFont`, `getImage`, `getPath`, `getText`, `isLocal`, `list`, `load`, `loadAsset`, `loadAudioBuffer`, `loadBytes`, `loadFont`, `loadImage`, `loadText`, `unload` | — |
| `AssetManifest` | `assets`, `extends`, `fromBytes`, `fromFile`, `libraryArgs`, `libraryType`, `loadFromBytes`, `loadFromFile`, `name`, `parse`, `rootPath`, `version` | — |
| `AssetType` |  | — |
| `Assets` | `cache`, `exists`, `getAudioBuffer`, `getBytes`, `getFont`, `getImage`, `getLibrary`, `getPath`, `getText`, `hasLibrary`, `libraries`, `list`, `loadAudioBuffer`, `loadBytes`, `loadFont`, `loadImage`, `loadLibrary`, `loadText`, `onChange`, `registerLibrary`, `unloadLibrary` | — |
| `BytePointer` | `new`, `set` | — |
| `BytePointerData` | `new` | — |
| `Bytes` | `compress`, `decompress`, `fromFile`, `loadFromBytes`, `loadFromFile` | — |
| `CompressionAlgorithm` | `DEFLATE`, `LZMA`, `ZLIB` | — |
| `DataPointer` |  | — |
| `Float32Array` |  | — |
| `Int16Array` |  | — |
| `Log` | `debug`, `error`, `info`, `level`, `verbose`, `warn` | — |
| `LogLevel` |  | — |
| `ObjectPool` | `get`, `new`, `release` | — |
| `Resource` |  | — |
| `TAError` | `RangeError` | — |
| `TypedArrayType` |  | — |
| `UInt16Array` |  | — |
| `UInt32Array` |  | — |
| `UInt8Array` |  | — |

### `lime.utils._AssetLibrary`

| Type | OpenFL 9.5.2 members | HaxeFlixel 6.2.1 members |
| --- | --- | --- |
| `LimeAssetLibrary` |  | — |

### `lime.utils._AssetManifest`

| Type | OpenFL 9.5.2 members | HaxeFlixel 6.2.1 members |
| --- | --- | --- |
| `LimeAssetManifest` |  | — |

### `lime.utils._BytePointer`

| Type | OpenFL 9.5.2 members | HaxeFlixel 6.2.1 members |
| --- | --- | --- |
| `BytePointer_Impl_` | `set` | — |

### `lime.utils._Bytes`

| Type | OpenFL 9.5.2 members | HaxeFlixel 6.2.1 members |
| --- | --- | --- |
| `Bytes_Impl_` | `compress`, `decompress`, `fromFile`, `loadFromBytes`, `loadFromFile` | — |
| `LimeBytes` |  | — |

### `lime.utils._DataPointer`

| Type | OpenFL 9.5.2 members | HaxeFlixel 6.2.1 members |
| --- | --- | --- |
| `DataPointer_Impl_` | `fromArrayBufferView`, `fromBytesPointer`, `fromInt` | — |

### `lime.utils._Float32Array`

| Type | OpenFL 9.5.2 members | HaxeFlixel 6.2.1 members |
| --- | --- | --- |
| `Float32Array_Impl_` | `toArrayBufferView` | — |

## Paired HaxeFlixel demo gate

Run the gate with the pinned framework and demo archives, the reference Lime,
the genuine OpenFL source root, and the Flight haxelib root. The optional final
target selects just one platform. Without it, the gate runs HTML5 followed by
Linux.

The reference pair is OpenFL 9.5.2 with Lime 8.4.0-rc.1 (user decision,
2026-12-14). Pass the pinned Lime 8.4.0-rc.1 Haxelib release zip
(`lime-8.4-release` in `test/harness/vendored-sources.json`). Its pinned
Haxelib dependencies (native-desktop, native-ipc, StageWebView, wsproto) are read
from the zip's directory. Set `LIME_TOOLS_SUPPORT` to the Lime 8.3.2 `src`
directory, which lime-flight's tools still use for build-time helpers. A Lime
8.3.2 source root is still accepted in place of the zip to reproduce earlier
evidence; the gate prints which reference it used.

```sh
LIME_TOOLS_SUPPORT="$LIME_832/src" node scripts/check-haxeflixel.mjs \
  "$HAXEFLIXEL_ARCHIVE" "$HAXEFLIXEL_DEMOS_ARCHIVE" \
  "$PINS/lime-8.4.0-rc.1-haxelib.zip" "$OPENFL_952" "$FLIGHT_HAXELIB" "$OUT"
```

A demo profile's `knownDivergences` records a lane that differs from the
reference for a known reason, such as a bug in the pinned real Lime, with the
largest difference measured. Within that bound the row reports
`KNOWN DIVERGENCE` and its reason; above it the row fails as before, and a
row that passes again fails until the record is removed.

Set `HXCPP_HAXELIB` to the local hxcpp root for the default Linux C++ route.
Set `HAXEFLIXEL_LINUX_RUNTIME=hl` to select HashLink using the installed Lime
Linux dependencies. The HTML5 probe needs Chromium. The Linux probe needs
Xvfb, xdotool and ImageMagick. The gate writes `result.json` and preserves the
build and run logs for each pairing.

### Expanded demo gate

Add `--expanded` to run the pinned demo profiles in
[`haxeflixel-demos.json`](../test/display-smoke/haxeflixel-demos.json).
The gate pairs Chromium, SDL HashLink, and SDL hxcpp with genuine OpenFL 9.5.2
and the reference Lime (8.4.0-rc.1; 8.3.2 for earlier evidence). Winit uses the guarded SDL capture on the same runtime.
MosaicEffect, BlendModes, ProjectJumper, and Filters use a separate guarded
Cairo window for their Winit pairings. See the
[display gate README](../test/display-smoke/README.md#expanded-haxeflixel-demo-pairing).
Leave `HAXEFLIXEL_LINUX_RUNTIME` unset to check both native runtimes. Set
`HAXEFLIXEL_DEMO` to a comma-separated list of demo names for a focused run.
Supply the pinned `FLIXEL_UI_ARCHIVE` and `FLIXEL_ADDONS_ARCHIVE`.
Flixel UI 2.6.3 predates the `OUTLINE_CARDINAL` enum case in Flixel 6.2.1.
The gate adds that case to the existing caret outline in both extracted
dependency copies. Each demo builds from its original sources. The Cairo
reference changes the window's hardware flag in the extracted project file.

`GamepadTest` exercises the browser Gamepad API on both builds. On Linux the
paired capture shows the disconnected screen because the Lime 8.3.2 SDL build
has virtual joysticks disabled. The native Flight routes also attach a virtual
controller, wait for its neutral screen, then check the highlighted A button.
Set `HAXEFLIXEL_SDL3_INCLUDE`
to the SDL3 headers used by the Flight SDK.
The native runner uses X11 input for keyboard and mouse cases. The gate waits
past Flixel's splash, samples stable parts of the scene, and records the fraction
of crop pixels outside the configured channel tolerance. The particles profile
also checks motion outside its stable crop and allows slight antialiasing
differences around the stable control labels. The BlendModes result includes
each operator's art crop alongside the full grid. Genuine OpenFL's WebGL
renderer draws some operators with normal blending, which can differ from
Flight's implementations. Each pairing retains the original screenshots, build
command, compiler output, and first runtime error.

## Flight CLI generated defines

The Flight CLI preserves all project flags and classpaths from the vendored
XML/HXP parser. It adds the following stock compatibility flags to the
generated HXML and selects the Flight SDK compiler and host.

| Route | Retained | Replaced |
| --- | --- | --- |
| HTML5 | `html5`, `web`, `openfl-html5`, `lime-html5`, `lime-threads`, `no-compilation`, `tools=8.3.2` | `lime-canvas`, `lime-dom`, `lime-webgl`, `lime-howlerjs`, `howlerjs` yield to `flight_esm` and `openfl_flight_web`. |
| Linux | `linux`, `desktop`, `native`, `openfl-native`, `lime-native`, `lime-threads`, `lime-threads-deque`, `no-compilation`, `tools=8.3.2` | `lime-cffi`, `lime-opengl`, `lime-openal`, `lime-openalsoft`, `lime-vorbis`, `lime-curl`, `lime-cairo`, `lime-harfbuzz` yield to `openfl_flight_native_host` and the capabilities exposed by the desktop SDK. |

Set `HXP_HAXELIB_ARCHIVE` and `FORMAT_HAXELIB_ARCHIVE` to the pinned local
1.3.1 and 3.8.0 archives, and `FLIGHT_DESKTOP_HAXELIB` to the extracted
Flight desktop SDK for the paired candidate Linux run. The gate verifies the
archives and configures the CLI's isolated build-time source support.


### Linux hxcpp reference rerun

The initial C++ builds failed in GCC 14.2.0
(`14.2.0-19+deb13u0+dhi9`, 23.0 GiB host RAM). The last translation units
logged in the parallel FlxInvaders build were `Context3DElementType.cpp`
and `Open.cpp`. The Mode log listed `Context3DElementType.cpp` and
`FlxSteamControllerMetadata.cpp`. The concurrent log cannot identify exactly
which invocation faulted.

After switching to a dedicated cache, an eight-worker rerun compiled and
linked both genuine reference demos. The compiler crash did not recur.
The C++ processes mapped untitled X11 windows. The initial artwork probe
required a title match and missed those windows. Querying the X11 window
tree and capturing the software GLX framebuffer showed FlxInvaders artwork
under both hxcpp and HashLink. Forcing EGL in the same Xvfb environment did
not yield artwork under either runtime. No physical X11 display was
available in the workspace.

The corrected probe selects the visible X11 window by process ID. Both
genuine C++ demos pass with the existing binaries and the same GLX approach
used for the HashLink checks.
