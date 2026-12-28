import haxe.io.Bytes;
import lime.graphics.OpenGLRenderContext;
import lime.graphics.OpenGLES2RenderContext;
import lime.graphics.OpenGLES3RenderContext;
import lime.graphics.WebGL2RenderContext;
import lime.graphics.WebGLRenderContext;
#if !harness_capture
import lime.graphics.opengl.GLVertexArrayObject;
import lime.graphics.opengl.ext.ANGLE_instanced_arrays;
import lime.graphics.opengl.ext.NativeGLExtensions;
import lime.graphics.opengl.ext.OES_vertex_array_object;
import lime.utils.ArrayBufferView;
#end
import lime.graphics.opengl.GL;
import lime.graphics.opengl.GL.GLObject;
import lime.graphics.opengl.GL.GLObjectType;
import lime.graphics.opengl.GLBuffer;
import lime.graphics.opengl.GLShader;
import lime.graphics.opengl.ext.KHR_debug;
import lime.utils.DataPointer;
import lime.utils.Float32Array;
import lime.utils.Int32Array;
import lime.utils.UInt8Array;
import lime.utils.UInt32Array;

class LimeNativeGLSmoke
{
	/** The bytes a mapped GL range borrows (Lime 8.4 exposes only the address; the facade keeps the borrowed view) **/
	private static function mappedBytes(pointer:DataPointer):haxe.io.Bytes
		return @:privateAccess DataPointer.__bytesOf(pointer);

	static function main():Void
	{
		#if harness_capture
		Sys.println(harness.CaptureProvenance.requireReference());
		final app = new lime.app.Application();
		final window = app.createWindow(cast {width: 64, height: 48});
		final gl:OpenGLRenderContext = window.context;
		#else
		final app = new openfl.display.Application();
		final window = app.createWindow(cast {width: 64, height: 48, storageRoot: Sys.args()[0], flightBackend: "sdl"});
		// openfl's Window is the lime Window, as in stock OpenFL
		final gl:OpenGLRenderContext = window.context;
		#end
		check(gl != null, "An SDL window must provide its OpenGL context.");
		checkContextViews(gl);
		checkContextQueries(gl);
		checkTypedState(gl);
		checkBuffers(gl);
		checkBufferMapping(gl);
		checkPrograms(gl);
		checkUniformBlocks(gl);
		checkProgramBinaries(gl);
		checkFramebuffer(gl);
		checkFramebufferCommands(gl);
		checkTextureStorage(gl);
		checkTextureUploads(gl);
		checkCompressedTextures(gl);
		checkPixelReadback(gl);
		checkRenderState(gl);
		checkBlendState(gl);
		checkDepthAndStencilState(gl);
		checkSamplerState(gl);
		checkTextureAndVertexArray(gl);
		checkVertexState(gl);
		checkSync(gl);
		checkTransformFeedback(gl);
		checkDrawCommands(gl);
		final debug = checkExtensions(gl);
		#if !harness_capture
		final other = app.createWindow(cast {width: 64, height: 48, flightBackend: "sdl"});
		final second:OpenGLRenderContext = other.context;
		if (debug != null)
			check(second.getExtension("KHR_debug") != debug, "Each context must own its own extension object.");
		final firstBuffer = gl.createBuffer();
		gl.bindBuffer(GL.ARRAY_BUFFER, firstBuffer);
		final secondBuffer = second.createBuffer();
		second.bindBuffer(GL.ARRAY_BUFFER, secondBuffer);
		second.bufferData(GL.ARRAY_BUFFER, 8, Bytes.alloc(8), GL.STATIC_DRAW);
		final secondMapping = second.mapBufferRange(GL.ARRAY_BUFFER, 0, 8, 1);
		// As on Lime, whose windows' contexts share objects: buffers are found from either window's GL
		check(second.isBuffer(firstBuffer) && gl.isBuffer(secondBuffer), "The windows' contexts must share their buffers.");
		final firstFramebuffer = gl.createFramebuffer();
		gl.bindFramebuffer(GL.FRAMEBUFFER, firstFramebuffer);
		gl.bindFramebuffer(GL.FRAMEBUFFER, null);
		check(gl.isFramebuffer(firstFramebuffer) && !second.isFramebuffer(firstFramebuffer), "A framebuffer must stay in the context that made it.");
		// A delete from another window's GL deletes the object in its own context, as Lime does, and leaves the rest
		final spare = gl.createBuffer();
		gl.bindBuffer(GL.ARRAY_BUFFER, spare);
		gl.bindBuffer(GL.ARRAY_BUFFER, firstBuffer);
		second.deleteBuffer(spare);
		second.deleteFramebuffer(firstFramebuffer);
		check(!gl.isBuffer(spare) && !gl.isFramebuffer(firstFramebuffer) && gl.isBuffer(firstBuffer) && second.isBuffer(secondBuffer),
			"Deleting another window's objects must delete them in their own context and preserve the others.");
		check(gl.getParameter(GL.ARRAY_BUFFER_BINDING) == firstBuffer && second.getParameter(GL.ARRAY_BUFFER_BINDING) == secondBuffer,
			"Stored views must select their own bindings.");
		final firstFence = gl.fenceSync(GL.SYNC_GPU_COMMANDS_COMPLETE, 0);
		check(!second.isSync(firstFence) && gl.isSync(firstFence), "A fence must belong to its original context.");
		var foreignFenceRejected = false;
		try second.deleteSync(firstFence) catch (_:haxe.Exception) foreignFenceRejected = true;
		check(foreignFenceRejected && gl.isSync(firstFence), "A foreign context must preserve a live fence.");
		gl.deleteSync(firstFence);
		gl.enable(GL.SCISSOR_TEST);
		second.disable(GL.SCISSOR_TEST);
		check(gl.isEnabled(GL.SCISSOR_TEST) && !second.isEnabled(GL.SCISSOR_TEST), "Stored views must select their own render state.");
		gl.disable(GL.SCISSOR_TEST);
		other.close();
		check(!second.isBuffer(secondBuffer) && gl.isBuffer(firstBuffer), "Closing a window must invalidate only its own GL objects.");
		check(second.isContextLost() && !gl.isContextLost(), "Closing a window must report loss only for its retained context.");
		check(mappedBytes(secondMapping).length == 0, "Closing a context must invalidate the bytes borrowed from its mapped buffers.");
		gl.deleteBuffer(firstBuffer);
		#end
		Sys.println("PASS native Lime GL object lifetime, typed bindings and buffer ranges");
		window.close();
	}

	private static function checkContextViews(gl:OpenGLRenderContext):Void
	{
		final es2:OpenGLES2RenderContext = gl;
		final es3:OpenGLES3RenderContext = gl;
		final webgl:WebGLRenderContext = es2;
		final webgl2:WebGL2RenderContext = gl;
		final attributes = GL.getContextAttributes();
		check(attributes != null && !attributes.premultipliedAlpha && !attributes.preserveDrawingBuffer
			&& attributes.depth == webgl2.getContextAttributes().depth && !webgl2.isContextLost() && webgl2.getSupportedExtensions().length > 0,
			"The active window must expose stable context attributes and extensions through both facades.");
		check(es2.FRAMEBUFFER_COMPLETE == GL.FRAMEBUFFER_COMPLETE && es3.TRANSFORM_FEEDBACK == GL.TRANSFORM_FEEDBACK
			&& webgl2.SYNC_GPU_COMMANDS_COMPLETE == GL.SYNC_GPU_COMMANDS_COMPLETE,
			"The context views must expose the reference GL constants.");
		check(es2.getInteger(es2.MAX_TEXTURE_SIZE) == es3.getInteger(es3.MAX_TEXTURE_SIZE)
			&& webgl.getParameter(webgl.MAX_TEXTURE_SIZE) == webgl2.getParameter(webgl2.MAX_TEXTURE_SIZE)
			&& es3.getInteger(es3.MAX_TEXTURE_SIZE) == webgl2.getParameter(webgl2.MAX_TEXTURE_SIZE),
			"All four views must address the same driver's limits.");
		final version:String = gl.getParameter(GL.VERSION);
		check(es2.getString(es2.VERSION) == version, "The ES 2 view must forward driver string queries.");
		final expectedType:lime.graphics.RenderContextType = StringTools.startsWith(version, "OpenGL ES") ? OPENGLES : OPENGL;
		check(es3.version > 0 && es3.type == expectedType, "The ES 3 view must report the underlying context version and type.");
		Sys.println("PASS native GL ES and WebGL 2 context views");
	}

	private static function checkContextQueries(gl:OpenGLRenderContext):Void
	{
		final es3:OpenGLES3RenderContext = gl;
		final webgl2:WebGL2RenderContext = gl;
		check(GL.getString(GL.VERSION) == gl.getParameter(GL.VERSION) && es3.getString(GL.VENDOR).length > 0,
			"String queries must report the same active driver as the generic view.");
		check(StringTools.startsWith(GL.getStringi(GL.EXTENSIONS, 0), "GL_"), "Indexed extension names must preserve their GL prefix.");

		final values = Bytes.ofHex("aabbccdd00000000aabbccdd");
		final data:DataPointer = values;
		final numSampleCounts = 0x9380;
		es3.getInternalformativ(GL.RENDERBUFFER, GL.RGBA8, numSampleCounts, 1, data + 4);
		final count = values.getInt32(4);
		check(count >= 0 && values.sub(0, 4).toHex() == "aabbccdd" && values.sub(8, 4).toHex() == "aabbccdd",
			"The format query must write only the selected integer.");
		#if harness_capture
		check(GL.getInternalformati(GL.RENDERBUFFER, GL.RGBA8, numSampleCounts) == 0
			&& webgl2.getInternalformatParameter(GL.RENDERBUFFER, GL.RGBA8, GL.SAMPLES) == null,
			"The guarded Lime target leaves scalar and generic native format queries unimplemented.");
		#else
		check(GL.getInternalformati(GL.RENDERBUFFER, GL.RGBA8, numSampleCounts) == count, "The scalar format query must return the same sample count.");
		final samples:Int32Array = webgl2.getInternalformatParameter(GL.RENDERBUFFER, GL.RGBA8, GL.SAMPLES);
		check(samples.length == count, "The generic format query must return one entry per supported sample count.");
		for (index in 0...samples.length)
			check(samples[index] > 0, "Sample counts must be positive.");
		var rejected = false;
		try GL.getInternalformativ(GL.RENDERBUFFER, GL.RGBA8, GL.SAMPLES, 3, data + 4)
		catch (error:haxe.io.Error) rejected = error == haxe.io.Error.OutsideBounds;
		check(rejected, "The query must reject insufficient destination bytes.");
		final extensions = gl.getInteger(0x821D); // NUM_EXTENSIONS
		check(GL.getStringi(GL.EXTENSIONS, extensions) == null && GL.getError() == GL.INVALID_VALUE,
			"An out-of-range extension index must preserve the driver's error.");
		#end
		check(gl.getError() == GL.NO_ERROR, "Valid capability queries must succeed.");
		Sys.println("PASS native GL strings and renderbuffer format queries");
	}

	private static function checkTypedState(gl:OpenGLRenderContext):Void
	{
		final es3:OpenGLES3RenderContext = gl;
		final webgl2:WebGL2RenderContext = gl;
		gl.colorMask(true, false, true, false);
		final mask = Bytes.ofHex("a500000000a5");
		final maskPointer:DataPointer = mask;
		es3.getBooleanv(GL.COLOR_WRITEMASK, maskPointer + 1);
		check(mask.toHex() == "a501000100a5" && GL.getBoolean(GL.DEPTH_WRITEMASK), "Boolean state must preserve its byte layout.");
		gl.colorMask(true, true, true, true);

		final data = Bytes.alloc(24);
		data.fill(0, data.length, 0xa5);
		final pointer:DataPointer = data;
		gl.blendColor(0.25, 0.5, 0.75, 1);
		GL.getFloatv(GL.BLEND_COLOR, pointer + 4);
		check(data.getFloat(4) == 0.25 && data.getFloat(8) == 0.5 && data.getFloat(12) == 0.75 && data.getFloat(16) == 1
			&& data.sub(0, 4).toHex() == "a5a5a5a5" && data.sub(20, 4).toHex() == "a5a5a5a5",
			"Float queries must preserve fractional values and surrounding bytes.");
		gl.blendColor(0, 0, 0, 0);
		GL.sampleCoverage(0.5, false);
		check(es3.getFloat(GL.SAMPLE_COVERAGE_VALUE) == 0.5, "Scalar float state must retain fractional values.");
		GL.sampleCoverage(1, false);

		gl.scissor(2, 3, 5, 7);
		GL.getIntegerv(GL.SCISSOR_BOX, pointer + 4);
		final scissor:Int32Array = gl.getParameter(GL.SCISSOR_BOX);
		check(data.getInt32(4) == 2 && data.getInt32(8) == 3 && data.getInt32(12) == 5 && data.getInt32(16) == 7
			&& scissor[0] == 2 && scissor[3] == 7, "Typed and generic state queries must return the same scissor.");
		gl.scissor(0, 0, 64, 48);
		es3.getInteger64v(GL.MAX_UNIFORM_BLOCK_SIZE, pointer + 8);
		final blockSize = data.getInt64(8);
		check(haxe.Int64.compare(blockSize, haxe.Int64.ofInt(16)) > 0, "The driver must report a 64-bit uniform block limit.");

		final buffer = gl.createBuffer();
		gl.bindBuffer(GL.UNIFORM_BUFFER, buffer);
		GL.bufferData(GL.UNIFORM_BUFFER, 32, Bytes.alloc(32), GL.STATIC_DRAW);
		final start:DataPointer = 0;
		es3.bindBufferRange(GL.UNIFORM_BUFFER, 0, buffer, start, 16);
		GL.getIntegeri_v(GL.UNIFORM_BUFFER_BINDING, 0, pointer + 4);
		GL.getInteger64i_v(GL.UNIFORM_BUFFER_SIZE, 0, pointer + 8);
		check(data.getInt32(4) == @:privateAccess buffer.id && data.getInt64(8) == haxe.Int64.ofInt(16),
			"Indexed queries must report the name and byte size of the indexed buffer range.");
		#if harness_capture
		check(webgl2.getIndexedParameter(GL.UNIFORM_BUFFER_BINDING, 0) == null && GL.getInteger64(GL.MAX_UNIFORM_BLOCK_SIZE) == haxe.Int64.ofInt(0),
			"The guarded Lime target leaves generic indexed and scalar 64-bit queries unimplemented.");
		#else
		check(webgl2.getIndexedParameter(GL.UNIFORM_BUFFER_BINDING, 0) == buffer && GL.getInteger64(GL.MAX_UNIFORM_BLOCK_SIZE) == blockSize
			&& GL.getInteger64i(GL.UNIFORM_BUFFER_SIZE) == haxe.Int64.ofInt(16), "The indexed view must preserve typed buffers and 64-bit results.");
		var rejected = false;
		try es3.getFloatv(GL.BLEND_COLOR, pointer + 12) catch (error:haxe.io.Error) rejected = error == haxe.io.Error.OutsideBounds;
		check(rejected, "State vectors must reject insufficient destination bytes.");
		#end
		GL.bindBufferBase(GL.UNIFORM_BUFFER, 0, null);
		gl.deleteBuffer(buffer);
		final formats:UInt32Array = GL.getParameter(GL.COMPRESSED_TEXTURE_FORMATS);
		check(formats.length == GL.getInteger(GL.NUM_COMPRESSED_TEXTURE_FORMATS) && gl.getError() == GL.NO_ERROR,
			"The compressed format list must honor the driver count.");
		Sys.println("PASS native GL typed and indexed state queries");
	}

	private static function checkExtensions(gl:OpenGLRenderContext):KHR_debug
	{
		check(gl.getExtension("OPENFL_probe_unavailable") == null, "A driver must not expose an unadvertised extension.");
		final extensions = gl.getSupportedExtensions();
		if (!extensions.contains("KHR_debug") && !extensions.contains("GL_KHR_debug")) return null;
		final debug:KHR_debug = gl.getExtension("KHR_debug");
		check(debug != null && debug.DEBUG_OUTPUT == 0x92E0 && debug.DEBUG_TYPE_ERROR == 0x824C,
			"An advertised KHR_debug extension must expose its typed token values.");
		#if !harness_capture
		check(debug == GL.getExtension("KHR_debug"), "The static and window views must share an extension object.");
		#end
		Sys.println("PASS native GL KHR_debug extension values");
		return debug;
	}

	private static function checkBuffers(gl:OpenGLRenderContext):Void
	{
		final es3:OpenGLES3RenderContext = gl;
		gl.bindBuffer(GL.ARRAY_BUFFER, null);
		check(GL.getParameter(GL.ARRAY_BUFFER_BINDING) == null, "An unbound array buffer must query as null.");
		final names:Array<GLBuffer> = [null, null];
		check(es3.genBuffers(2, names) == names && names[0] != null && names[1] != null && names[0] != names[1],
			"Generating multiple buffers must fill the caller's array with distinct names.");
		final buffer = names[0];
		GL.bindBuffer(GL.ARRAY_BUFFER, buffer);
		final alias:GLBuffer = @:privateAccess buffer.id;
		check(gl.isBuffer(buffer) && alias == buffer && GL.getParameter(GL.ARRAY_BUFFER_BINDING) == buffer,
			"Bindings and numeric aliases must refer to the original buffer.");
		check(GLObject.fromInt(GLObjectType.BUFFER, @:privateAccess buffer.id) == (buffer : GLObject)
			&& GLObject.fromInt(GLObjectType.BUFFER, 0) == null, "The native object factory must share typed names and preserve name zero.");

		final source:DataPointer = Bytes.ofHex("aa00112233ff");
		es3.bufferData(GL.ARRAY_BUFFER, 4, source + 1, GL.STATIC_DRAW);
		es3.bufferSubData(GL.ARRAY_BUFFER, 1, 2, Bytes.ofHex("cdef"));
		final bytes = Bytes.ofHex("cccccccccccc");
		final target:DataPointer = bytes;
		GL.getBufferSubData(GL.ARRAY_BUFFER, 0, 4, target + 1);
		check(gl.getBufferParameteri(GL.ARRAY_BUFFER, GL.BUFFER_SIZE) == 4 && bytes.toHex() == "cc00cdef33cc",
			"Buffer upload and readback must honor the supplied byte offsets.");
		#if !harness_capture
		final webgl2:WebGL2RenderContext = gl;
		final view:ArrayBufferView = new UInt8Array([0xAA, 0x00, 0x11, 0x22, 0x33, 0xFF]).subarray(1, 5);
		webgl2.bufferData(GL.ARRAY_BUFFER, view, GL.STATIC_DRAW, 1, 2);
		final viewBytes = Bytes.alloc(2);
		webgl2.getBufferSubData(GL.ARRAY_BUFFER, 0, viewBytes);
		check(gl.getBufferParameteri(GL.ARRAY_BUFFER, GL.BUFFER_SIZE) == 2 && viewBytes.toHex() == "1122",
			"The WebGL 2 view must preserve the typed array offset and requested length.");
		// Lime keeps an offset or length past the view within it rather than rejecting it as WebGL 2 does
		webgl2.bufferData(GL.ARRAY_BUFFER, view, GL.STATIC_DRAW, 2, 9);
		final pastLength = gl.getBufferParameteri(GL.ARRAY_BUFFER, GL.BUFFER_SIZE);
		webgl2.bufferSubData(GL.ARRAY_BUFFER, 0, view, 3, -1);
		final clampedBytes = Bytes.alloc(2);
		webgl2.getBufferSubData(GL.ARRAY_BUFFER, 0, clampedBytes);
		webgl2.bufferData(GL.ARRAY_BUFFER, view, GL.STATIC_DRAW, 7, 1);
		final pastOffset = gl.getBufferParameteri(GL.ARRAY_BUFFER, GL.BUFFER_SIZE);
		webgl2.bufferData(GL.ARRAY_BUFFER, view, GL.STATIC_DRAW, -3, 0);
		final negativeOffset = gl.getBufferParameteri(GL.ARRAY_BUFFER, GL.BUFFER_SIZE);
		check(pastLength == 2 && clampedBytes.toHex() == "3333" && pastOffset == 0 && negativeOffset == 4 && gl.getError() == GL.NO_ERROR,
			"A WebGL 2 offset or length past the view must be kept within the view, as Lime keeps it.");
		#end
		GL.deleteBuffer(buffer);
		check(!gl.isBuffer(buffer) && GL.getParameter(GL.ARRAY_BUFFER_BINDING) == null, "Deleting a bound buffer must remove its binding.");
		GL.deleteBuffer(names[1]);
		final next = gl.createBuffer();
		gl.bindBuffer(GL.ARRAY_BUFFER, next);
		#if !harness_capture
		gl.deleteBuffer(buffer);
		check(!gl.isBuffer(buffer) && gl.isBuffer(next), "A stale handle must never delete a later buffer.");
		#end
		gl.deleteBuffer(next);
	}

	private static function checkBufferMapping(gl:OpenGLRenderContext):Void
	{
		final es3:OpenGLES3RenderContext = gl;
		final buffer = gl.createBuffer();
		gl.bindBuffer(GL.ARRAY_BUFFER, buffer);
		GL.bufferData(GL.ARRAY_BUFFER, 8, Bytes.ofHex("0011223344556677"), GL.STATIC_DRAW);
		final params = Bytes.ofHex("aabbccdd000000000000000000000000aabbccdd");
		final pointer:DataPointer = params;
		es3.getBufferParameteri64v(GL.ARRAY_BUFFER, GL.BUFFER_SIZE, pointer + 4);
		GL.getBufferParameteriv(GL.ARRAY_BUFFER, GL.BUFFER_USAGE, pointer + 12);
		check(params.getInt64(4) == haxe.Int64.ofInt(8) && params.getInt32(12) == GL.STATIC_DRAW
			&& params.sub(0, 4).toHex() == "aabbccdd" && params.sub(16, 4).toHex() == "aabbccdd",
			"Buffer parameters must preserve their integer widths and destination offsets.");

		final noData:DataPointer = 0;
		final offset:DataPointer = 2;
		final mapped = GL.mapBufferRange(GL.ARRAY_BUFFER, offset, 4, 3); // MAP_READ_BIT | MAP_WRITE_BIT
		check(mapped != noData, "Mapping a valid buffer range must return a pointer.");
		#if !harness_capture
		final alias = es3.getBufferPointerv(GL.ARRAY_BUFFER, 0x88BD); // BUFFER_MAP_POINTER
		check(alias == mapped && mappedBytes(mapped).toHex() == "22334455", "The driver and facade must expose the same mapped bytes.");
		mappedBytes(mapped).set(1, 0xaa);
		mappedBytes(alias).set(2, 0xbb);
		#end
		check(es3.unmapBuffer(GL.ARRAY_BUFFER), "The driver must release the mapped range.");
		final bytes = Bytes.alloc(8);
		GL.getBufferSubData(GL.ARRAY_BUFFER, noData, 8, bytes);
		#if harness_capture
		check(bytes.toHex() == "0011223344556677", "Unmapping a read and write range must preserve untouched bytes.");
		#else
		check(mappedBytes(mapped).length == 0 && mappedBytes(alias).length == 0 && GL.getBufferPointerv(GL.ARRAY_BUFFER, 0x88BD) == noData
			&& bytes.toHex() == "001122aabb556677", "Unmapping must publish writes and invalidate every facade view.");
		final replaced = es3.mapBufferRange(GL.ARRAY_BUFFER, noData, 8, 1);
		es3.bufferData(GL.ARRAY_BUFFER, 4, Bytes.ofHex("01020304"), GL.STATIC_DRAW);
		check(mappedBytes(replaced).length == 0, "Replacing the data store must invalidate its previous mapping.");
		final deleted = es3.mapBufferRange(GL.ARRAY_BUFFER, noData, 4, 1);
		gl.deleteBuffer(buffer);
		check(mappedBytes(deleted).length == 0, "Deleting a buffer must invalidate its mapping.");
		#end
		gl.deleteBuffer(buffer);
		check(gl.getError() == GL.NO_ERROR, "Buffer mapping and queries must reach the driver without error.");
		Sys.println("PASS native GL mapped buffer ranges and parameter queries");
	}

	private static function checkPrograms(gl:OpenGLRenderContext):Void
	{
		final web:WebGLRenderContext = gl;
		final webgl2:WebGL2RenderContext = gl;
		final es3:OpenGLES3RenderContext = gl;
		final version:String = gl.getParameter(GL.VERSION);
		final header = StringTools.startsWith(version, "OpenGL ES") ? "#version 300 es\nprecision mediump float;\n" : "#version 150\n";
		final vertexSource = header + "in vec4 pos; void main(){gl_Position=pos;}\n// " + StringTools.rpad("", "a", 2048) + "\n";
		final vertex = GLShader.fromSource(web, vertexSource, GL.VERTEX_SHADER);
		final fragment = GLShader.fromSource(web, header + "out vec4 color; void main(){color=vec4(1.0);}", GL.FRAGMENT_SHADER);
		check(gl.getShaderi(vertex, GL.COMPILE_STATUS) == 1 && gl.getShaderi(fragment, GL.COMPILE_STATUS) == 1, "Both shaders must compile.");
		check(webgl2.getShaderSource(vertex) == vertexSource, "Shader source must round-trip through the driver without truncation.");
		final precision = GL.getShaderPrecisionFormat(GL.FRAGMENT_SHADER, GL.HIGH_FLOAT);
		if (StringTools.startsWith(version, "OpenGL ES"))
			check(precision != null && precision.rangeMax > 0 && precision.precision > 0, "OpenGL ES must report floating-point shader precision.");
		else
			check(precision == null, "The desktop Lime profile must return null for shader precision.");
		final program = gl.createProgram();
		gl.attachShader(program, vertex);
		gl.attachShader(program, fragment);
		gl.linkProgram(program);
		final shaders = GL.getAttachedShaders(program);
		check(gl.getProgrami(program, GL.LINK_STATUS) == 1 && shaders.length == 2 && shaders.contains(vertex) && shaders.contains(fragment),
			"Shader queries must preserve both attached identities.");
		check(webgl2.getFragDataLocation(program, "color") == 0, "The driver must expose the linked fragment output location.");
		webgl2.validateProgram(program);
		final results = Bytes.ofHex("aabbccdd0000000000000000aabbccdd");
		final dst:DataPointer = results;
		GL.getProgramiv(program, GL.VALIDATE_STATUS, dst + 4);
		es3.getShaderiv(fragment, GL.COMPILE_STATUS, dst + 8);
		check(results.getInt32(4) == 1 && results.getInt32(8) == 1 && results.sub(0, 4).toHex() == "aabbccdd"
			&& results.sub(12, 4).toHex() == "aabbccdd", "Typed shader and program queries must write only the selected values.");
		es3.releaseShaderCompiler();
		gl.deleteShader(vertex);
		check(gl.isShader(vertex) && gl.getShaderi(vertex, GL.DELETE_STATUS) == 1, "An attached shader must survive a delete request.");
		gl.detachShader(program, vertex);
		check(!gl.isShader(vertex), "A detached shader with a delete request must be destroyed.");
		gl.deleteShader(fragment);
		gl.useProgram(program);
		check(GL.getParameter(GL.CURRENT_PROGRAM) == program, "The current program query must preserve identity.");
		gl.deleteProgram(program);
		check(gl.isProgram(program), "A current program must survive a delete request.");
		gl.useProgram(null);
		check(!gl.isProgram(program) && !gl.isShader(fragment) && gl.getError() == GL.NO_ERROR, "Unbinding must release the deleted program and shader.");
		Sys.println("PASS native GL shader source, precision, validation and typed status");
	}

	private static function checkUniformBlocks(gl:OpenGLRenderContext):Void
	{
		final es3:OpenGLES3RenderContext = gl;
		final web:WebGLRenderContext = gl;
		final webgl2:WebGL2RenderContext = gl;
		final version:String = gl.getParameter(GL.VERSION);
		final header = StringTools.startsWith(version, "OpenGL ES") ? "#version 300 es\nprecision mediump float;\n" : "#version 150\n";
		final vertex = GLShader.fromSource(web, header + "layout(std140) uniform Scene { vec4 tint; vec4 position; };"
			+ "out vec4 vertexColor; void main(){gl_Position=position; vertexColor=tint;}", GL.VERTEX_SHADER);
		final fragment = GLShader.fromSource(web, header + "in vec4 vertexColor; out vec4 color; void main(){color=vertexColor;}", GL.FRAGMENT_SHADER);
		final program = gl.createProgram();
		gl.attachShader(program, vertex);
		gl.attachShader(program, fragment);
		gl.linkProgram(program);
		check(gl.getProgrami(program, GL.LINK_STATUS) == 1, gl.getProgramInfoLog(program));
		final block = GL.getUniformBlockIndex(program, "Scene");
		check(block >= 0 && es3.getActiveUniformBlockName(program, block) == "Scene", "The driver must resolve the linked uniform block.");
		webgl2.uniformBlockBinding(program, block, 2);
		check(GL.getActiveUniformBlocki(program, block, GL.UNIFORM_BLOCK_BINDING) == 2
			&& es3.getActiveUniformBlocki(program, block, GL.UNIFORM_BLOCK_DATA_SIZE) == 32,
			"The linked block must preserve its binding and standard-layout size.");

		final params = Bytes.ofHex("aabbccdd0000000000000000aabbccdd");
		final pointer:DataPointer = params;
		es3.getActiveUniformBlockiv(program, block, GL.UNIFORM_BLOCK_ACTIVE_UNIFORM_INDICES, pointer + 4);
		final indices = [params.getInt32(4), params.getInt32(8)];
		GL.getActiveUniformsiv(program, indices, GL.UNIFORM_OFFSET, pointer + 4);
		final offsets = [params.getInt32(4), params.getInt32(8)];
		check(offsets.contains(0) && offsets.contains(16) && params.sub(0, 4).toHex() == "aabbccdd"
			&& params.sub(12, 4).toHex() == "aabbccdd", "Typed uniform queries must preserve std140 offsets and surrounding bytes.");
		#if harness_capture
		check(GL.getUniformIndices(program, ["tint", "position"]) == null && webgl2.getActiveUniforms(program, indices, GL.UNIFORM_OFFSET) == null
			&& GL.getActiveUniformBlockParameter(program, block, GL.UNIFORM_BLOCK_BINDING) == null,
			"The guarded Lime target leaves generic queries and uniform name lookup unimplemented.");
		#else
		final byName = GL.getUniformIndices(program, ["tint", "position", "missing"]);
		check(indices.contains(byName[0]) && indices.contains(byName[1]) && byName[0] != byName[1] && byName[2] == -1,
			"The driver must resolve both names and identify an inactive uniform.");
		final layout:Array<Int> = webgl2.getActiveUniforms(program, [byName[0], byName[1]], GL.UNIFORM_OFFSET);
		final members:UInt32Array = webgl2.getActiveUniformBlockParameter(program, block, GL.UNIFORM_BLOCK_ACTIVE_UNIFORM_INDICES);
		check(layout[0] == 0 && layout[1] == 16 && members.length == 2
			&& webgl2.getActiveUniformBlockParameter(program, block, GL.UNIFORM_BLOCK_REFERENCED_BY_VERTEX_SHADER) == true,
			"Generic queries must expose the linked layout, membership and stage references.");
		var rejected = false;
		try GL.getActiveUniformBlockiv(program, block, GL.UNIFORM_BLOCK_ACTIVE_UNIFORM_INDICES, pointer + 12)
		catch (error:haxe.io.Error) rejected = error == haxe.io.Error.OutsideBounds;
		check(rejected, "A block index vector must reject insufficient destination bytes.");
		#end
		gl.deleteProgram(program);
		gl.deleteShader(vertex);
		gl.deleteShader(fragment);
		check(gl.getError() == GL.NO_ERROR, "Valid uniform block queries must succeed.");
		Sys.println("PASS native GL uniform block names, layouts and bindings");
	}

	private static function checkProgramBinaries(gl:OpenGLRenderContext):Void
	{
		final count = gl.getInteger(0x87FE); // NUM_PROGRAM_BINARY_FORMATS
		check(count > 0, "The reference renderer must expose a program binary format.");
		final formats = new UInt32Array(count);
		GL.getIntegerv(0x87FF, formats); // PROGRAM_BINARY_FORMATS
		final format = formats[0];
		final es3:OpenGLES3RenderContext = gl;
		final web:WebGLRenderContext = gl;
		final version:String = gl.getParameter(GL.VERSION);
		final header = StringTools.startsWith(version, "OpenGL ES") ? "#version 300 es\nprecision mediump float;\n" : "#version 150\n";
		final vertex = GLShader.fromSource(web, header + "void main(){gl_Position=vec4(0.0,0.0,0.0,1.0);}", GL.VERTEX_SHADER);
		final fragment = GLShader.fromSource(web, header + "out vec4 color; void main(){color=vec4(1.0);}", GL.FRAGMENT_SHADER);
		final program = gl.createProgram();
		es3.programParameteri(program, 0x8257, 1); // PROGRAM_BINARY_RETRIEVABLE_HINT
		gl.attachShader(program, vertex);
		gl.attachShader(program, fragment);
		gl.linkProgram(program);
		check(gl.getProgrami(program, GL.LINK_STATUS) == 1, gl.getProgramInfoLog(program));
		final binary = es3.getProgramBinary(program, format);
		check(binary != null && binary.length > 0 && binary.length <= gl.getProgrami(program, 0x8741),
			"The driver must return the linked program binary within its reported length.");
		final restored = gl.createProgram();
		final storage = Bytes.alloc(binary.length + 8);
		storage.blit(4, binary, 0, binary.length);
		final data:DataPointer = storage;
		GL.programBinary(restored, format, data + 4, binary.length);
		check(gl.getProgrami(restored, GL.LINK_STATUS) == 1 && GL.getFragDataLocation(restored, "color") == 0 && gl.getError() == GL.NO_ERROR,
			"The restored binary must retain its link state and fragment output.");
		#if !harness_capture
		var rejected = false;
		try GL.programBinary(restored, format, data + 9, binary.length) catch (_:haxe.io.Error) rejected = true;
		check(rejected, "Loading a binary must reject a short source range.");
		#end
		GL.shaderBinary([vertex], 0, Bytes.ofHex("00"), 1);
		check(gl.getError() == GL.INVALID_ENUM, "The driver must receive and reject an unsupported shader binary format.");
		gl.deleteProgram(restored);
		gl.deleteProgram(program);
		gl.deleteShader(vertex);
		gl.deleteShader(fragment);
		Sys.println("PASS native GL program binary round trip");
	}

	private static function checkFramebuffer(gl:OpenGLRenderContext):Void
	{
		final framebuffer = gl.createFramebuffer();
		final renderbuffer = gl.createRenderbuffer();
		gl.bindFramebuffer(GL.FRAMEBUFFER, framebuffer);
		gl.bindRenderbuffer(GL.RENDERBUFFER, renderbuffer);
		gl.renderbufferStorage(GL.RENDERBUFFER, GL.RGBA8, 8, 8);
		gl.framebufferRenderbuffer(GL.FRAMEBUFFER, GL.COLOR_ATTACHMENT0, GL.RENDERBUFFER, renderbuffer);
		check(gl.isFramebuffer(framebuffer) && gl.isRenderbuffer(renderbuffer) && gl.getParameter(GL.FRAMEBUFFER_BINDING) == framebuffer
			&& gl.getParameter(GL.RENDERBUFFER_BINDING) == renderbuffer && gl.checkFramebufferStatus(GL.FRAMEBUFFER) == GL.FRAMEBUFFER_COMPLETE,
			"The bound framebuffer must retain its typed attachment and be complete.");
		gl.deleteFramebuffer(framebuffer);
		gl.deleteRenderbuffer(renderbuffer);
		check(!gl.isFramebuffer(framebuffer) && !gl.isRenderbuffer(renderbuffer), "Framebuffer and renderbuffer names must expire on deletion.");
	}

	private static function check(ok:Bool, message:String):Void
	{
		if (!ok) throw message;
	}

	private static function checkTextureStorage(gl:OpenGLRenderContext):Void
	{
		final es2:OpenGLES2RenderContext = gl;
		final es3:OpenGLES3RenderContext = gl;
		final webgl2:WebGL2RenderContext = gl;
		final source = gl.createFramebuffer();
		final destination = gl.createFramebuffer();
		final color = gl.createRenderbuffer();
		gl.bindRenderbuffer(GL.RENDERBUFFER, color);
		gl.renderbufferStorage(GL.RENDERBUFFER, GL.RGBA8, 8, 8);
		gl.bindFramebuffer(GL.FRAMEBUFFER, source);
		gl.framebufferRenderbuffer(GL.FRAMEBUFFER, GL.COLOR_ATTACHMENT0, GL.RENDERBUFFER, color);
		check(gl.checkFramebufferStatus(GL.FRAMEBUFFER) == GL.FRAMEBUFFER_COMPLETE, "The texture copy source must be complete.");

		final values = Bytes.ofHex("aabbccdd00000000aabbccdd");
		final pointer:DataPointer = values;
		es2.getRenderbufferParameteriv(GL.RENDERBUFFER, GL.RENDERBUFFER_WIDTH, pointer + 4);
		check(GL.getRenderbufferParameter(GL.RENDERBUFFER, GL.RENDERBUFFER_HEIGHT) == 8 && values.getInt32(4) == 8,
			"Renderbuffer dimensions must come from the driver.");
		check(GL.getFramebufferAttachmentParameteri(GL.FRAMEBUFFER, GL.COLOR_ATTACHMENT0, GL.FRAMEBUFFER_ATTACHMENT_OBJECT_TYPE) == GL.RENDERBUFFER,
			"The source must report a renderbuffer attachment.");
		#if !harness_capture
		check(webgl2.getFramebufferAttachmentParameter(GL.FRAMEBUFFER, GL.COLOR_ATTACHMENT0, GL.FRAMEBUFFER_ATTACHMENT_OBJECT_NAME) == color,
			"The attachment query must return the bound renderbuffer.");
		#end

		gl.clearColor(0, 1, 0, 1);
		gl.clear(GL.COLOR_BUFFER_BIT);
		final mutable = gl.createTexture();
		gl.bindTexture(GL.TEXTURE_2D, mutable);
		es2.copyTexImage2D(GL.TEXTURE_2D, 0, GL.RGBA, 0, 0, 8, 8, 0);
		gl.bindFramebuffer(GL.FRAMEBUFFER, destination);
		gl.framebufferTexture2D(GL.FRAMEBUFFER, GL.COLOR_ATTACHMENT0, GL.TEXTURE_2D, mutable, 0);
		checkDrawPixel(gl, "00ff00ff");

		gl.bindFramebuffer(GL.FRAMEBUFFER, source);
		final immutable = gl.createTexture();
		gl.bindTexture(GL.TEXTURE_2D, immutable);
		es3.texStorage2D(GL.TEXTURE_2D, 1, GL.RGBA8, 8, 8);
		GL.copyTexSubImage2D(GL.TEXTURE_2D, 0, 0, 0, 0, 0, 8, 8);
		gl.bindFramebuffer(GL.FRAMEBUFFER, destination);
		gl.framebufferTexture2D(GL.FRAMEBUFFER, GL.COLOR_ATTACHMENT0, GL.TEXTURE_2D, immutable, 0);
		checkDrawPixel(gl, "00ff00ff");

		final layers = gl.createTexture();
		gl.bindTexture(GL.TEXTURE_2D_ARRAY, layers);
		webgl2.texStorage3D(GL.TEXTURE_2D_ARRAY, 1, GL.RGBA8, 8, 8, 2);
		gl.bindFramebuffer(GL.FRAMEBUFFER, source);
		GL.copyTexSubImage3D(GL.TEXTURE_2D_ARRAY, 0, 0, 0, 1, 0, 0, 8, 8);
		gl.bindFramebuffer(GL.FRAMEBUFFER, destination);
		webgl2.framebufferTextureLayer(GL.FRAMEBUFFER, GL.COLOR_ATTACHMENT0, layers, 0, 0);
		gl.clearColor(0, 0, 1, 1);
		gl.clear(GL.COLOR_BUFFER_BIT);
		checkDrawPixel(gl, "0000ffff");
		GL.framebufferTextureLayer(GL.FRAMEBUFFER, GL.COLOR_ATTACHMENT0, layers, 0, 1);
		checkDrawPixel(gl, "00ff00ff");
		GL.getFramebufferAttachmentParameteriv(GL.FRAMEBUFFER, GL.COLOR_ATTACHMENT0, GL.FRAMEBUFFER_ATTACHMENT_TEXTURE_LAYER, pointer + 4);
		check(values.getInt32(4) == 1 && values.sub(0, 4).toHex() == "aabbccdd" && values.sub(8, 4).toHex() == "aabbccdd",
			"The typed attachment query must write only the selected integer.");
		check(webgl2.getFramebufferAttachmentParameter(GL.FRAMEBUFFER, GL.COLOR_ATTACHMENT0, GL.FRAMEBUFFER_ATTACHMENT_OBJECT_NAME) == layers,
			"The attachment query must return the original texture.");

		gl.bindFramebuffer(GL.FRAMEBUFFER, null);
		gl.bindRenderbuffer(GL.RENDERBUFFER, null);
		gl.bindTexture(GL.TEXTURE_2D, null);
		gl.bindTexture(GL.TEXTURE_2D_ARRAY, null);
		gl.deleteFramebuffer(source);
		gl.deleteFramebuffer(destination);
		gl.deleteRenderbuffer(color);
		gl.deleteTexture(mutable);
		gl.deleteTexture(immutable);
		gl.deleteTexture(layers);
		Sys.println("PASS native GL texture storage, framebuffer layers and copies");
	}

	private static function checkTextureUploads(gl:OpenGLRenderContext):Void
	{
		final es3:OpenGLES3RenderContext = gl;
		final webgl:WebGLRenderContext = gl;
		final webgl2:WebGL2RenderContext = gl;
		final texture = gl.createTexture();
		final framebuffer = gl.createFramebuffer();
		final noData:DataPointer = 0;
		gl.bindTexture(GL.TEXTURE_2D, texture);
		es3.texImage2D(GL.TEXTURE_2D, 0, GL.RGB8, 8, 8, 0, GL.RGB, GL.UNSIGNED_BYTE, noData);
		gl.bindFramebuffer(GL.FRAMEBUFFER, framebuffer);
		gl.framebufferTexture2D(GL.FRAMEBUFFER, GL.COLOR_ATTACHMENT0, GL.TEXTURE_2D, texture, 0);

		final rgb:DataPointer = Bytes.ofHex("ff00000000ff00");
		es3.texSubImage2D(GL.TEXTURE_2D, 0, 4, 3, 1, 2, GL.RGB, GL.UNSIGNED_BYTE, rgb);
		checkDrawPixel(gl, "00ff00ff");

		webgl.texImage2D(GL.TEXTURE_2D, 0, GL.RGBA8, 8, 8, 0, GL.RGBA, GL.UNSIGNED_BYTE, null);
		final data = Bytes.alloc(48);
		data.blit(20, Bytes.ofHex("ff0000ff"), 0, 4);
		final view = new UInt8Array(data, 4, 20);
		gl.pixelStorei(GL.UNPACK_ROW_LENGTH, 2);
		gl.pixelStorei(GL.UNPACK_SKIP_ROWS, 1);
		gl.pixelStorei(GL.UNPACK_SKIP_PIXELS, 1);
		webgl2.texSubImage2D(GL.TEXTURE_2D, 0, 4, 4, 1, 1, GL.RGBA, GL.UNSIGNED_BYTE, view, 4);
		checkDrawPixel(gl, "ff0000ff");
		#if !harness_capture
		var rejected = false;
		final shortView = new UInt8Array(data, 4, 19);
		try webgl.texSubImage2D(GL.TEXTURE_2D, 0, 4, 4, 1, 1, GL.RGBA, GL.UNSIGNED_BYTE, shortView, 4)
		catch (error:haxe.io.Error) rejected = error == haxe.io.Error.OutsideBounds;
		check(rejected, "The upload must stop at the end of its typed view.");
		#end

		final layers = gl.createTexture();
		gl.bindTexture(GL.TEXTURE_2D_ARRAY, layers);
		GL.texImage3D(GL.TEXTURE_2D_ARRAY, 0, GL.RGBA8, 8, 8, 2, 0, GL.RGBA, GL.UNSIGNED_BYTE, noData);
		data.blit(36, Bytes.ofHex("0000ffff"), 0, 4);
		gl.pixelStorei(GL.UNPACK_IMAGE_HEIGHT, 2);
		gl.pixelStorei(GL.UNPACK_SKIP_IMAGES, 1);
		webgl2.texSubImage3D(GL.TEXTURE_2D_ARRAY, 0, 4, 4, 1, 1, 1, 1, GL.RGBA, GL.UNSIGNED_BYTE, new UInt8Array(data, 4, 36), 4);
		GL.framebufferTextureLayer(GL.FRAMEBUFFER, GL.COLOR_ATTACHMENT0, layers, 0, 1);
		checkDrawPixel(gl, "0000ffff");

		gl.pixelStorei(GL.UNPACK_ROW_LENGTH, 0);
		gl.pixelStorei(GL.UNPACK_SKIP_ROWS, 0);
		gl.pixelStorei(GL.UNPACK_SKIP_PIXELS, 0);
		gl.pixelStorei(GL.UNPACK_IMAGE_HEIGHT, 0);
		gl.pixelStorei(GL.UNPACK_SKIP_IMAGES, 0);
		gl.framebufferTexture2D(GL.FRAMEBUFFER, GL.COLOR_ATTACHMENT0, GL.TEXTURE_2D, texture, 0);
		final unpack = gl.createBuffer();
		gl.bindBuffer(GL.PIXEL_UNPACK_BUFFER, unpack);
		GL.bufferData(GL.PIXEL_UNPACK_BUFFER, 8, Bytes.ofHex("00000000ffff00ff"), GL.STATIC_DRAW);
		final offset:DataPointer = 4;
		es3.texSubImage2D(GL.TEXTURE_2D, 0, 4, 4, 1, 1, GL.RGBA, GL.UNSIGNED_BYTE, offset);
		gl.bindBuffer(GL.PIXEL_UNPACK_BUFFER, null);
		checkDrawPixel(gl, "ffff00ff");
		gl.deleteBuffer(unpack);
		gl.bindTexture(GL.TEXTURE_2D, null);
		gl.bindTexture(GL.TEXTURE_2D_ARRAY, null);
		gl.bindFramebuffer(GL.FRAMEBUFFER, null);
		gl.deleteTexture(texture);
		gl.deleteTexture(layers);
		gl.deleteFramebuffer(framebuffer);
		Sys.println("PASS native GL texture upload byte ranges and unpack state");
	}

	private static function checkCompressedTextures(gl:OpenGLRenderContext):Void
	{
		final web:WebGLRenderContext = gl;
		final webgl2:WebGL2RenderContext = gl;
		final es3:OpenGLES3RenderContext = gl;
		final etc2 = 0x9274; // COMPRESSED_RGB8_ETC2
		final formats:UInt32Array = GL.getParameter(GL.COMPRESSED_TEXTURE_FORMATS);
		var supportsETC2 = false;
		for (index in 0...formats.length)
			if (formats[index] == etc2) supportsETC2 = true;
		check(supportsETC2, "The reference renderer must expose ETC2 compressed textures.");

		final red = Bytes.ofHex("ff00000000000000");
		final green = Bytes.ofHex("00ff000000000000");
		final blue = Bytes.ofHex("0000ff0000000000");
		final texture = gl.createTexture();
		GL.activeTexture(GL.TEXTURE0);
		gl.bindTexture(GL.TEXTURE_2D, texture);
		gl.texParameteri(GL.TEXTURE_2D, GL.TEXTURE_MIN_FILTER, GL.NEAREST);
		final source = Bytes.alloc(20);
		source.blit(8, red, 0, 8);
		webgl2.compressedTexImage2D(GL.TEXTURE_2D, 0, etc2, 4, 4, 0, new UInt8Array(source, 4, 12), 4, 8);
		#if !harness_capture
		// The length past the view is kept within it, as Lime keeps it, so the driver gets 7 of the block's 8 bytes
		webgl2.compressedTexImage2D(GL.TEXTURE_2D, 0, etc2, 4, 4, 0, new UInt8Array(source, 4, 11), 4, 8);
		check(gl.getError() == GL.INVALID_VALUE, "A compressed upload must stop at the end of its typed view.");
		#end

		final layers = gl.createTexture();
		GL.activeTexture(GL.TEXTURE1);
		gl.bindTexture(GL.TEXTURE_2D_ARRAY, layers);
		gl.texParameteri(GL.TEXTURE_2D_ARRAY, GL.TEXTURE_MIN_FILTER, GL.NEAREST);
		final arrayData = Bytes.alloc(16);
		arrayData.blit(0, red, 0, 8);
		arrayData.blit(8, green, 0, 8);
		es3.compressedTexImage3D(GL.TEXTURE_2D_ARRAY, 0, etc2, 4, 4, 2, 0, arrayData.length, arrayData);

		final version:String = gl.getParameter(GL.VERSION);
		final header = StringTools.startsWith(version, "OpenGL ES")
			? "#version 300 es\nprecision highp float; precision highp sampler2DArray;\n" : "#version 150\n";
		final vertex = GLShader.fromSource(web, header + "void main(){vec2 p=vec2(gl_VertexID==1?3.0:-1.0,gl_VertexID==2?3.0:-1.0);"
			+ "gl_Position=vec4(p,0,1);}", GL.VERTEX_SHADER);
		final fragment = GLShader.fromSource(web, header + "uniform sampler2D image; uniform sampler2DArray layers; uniform int layer;"
			+ "out vec4 color; void main(){color=layer<0?texelFetch(image,ivec2(2),0):texelFetch(layers,ivec3(2,2,layer),0);}", GL.FRAGMENT_SHADER);
		final program = gl.createProgram();
		gl.attachShader(program, vertex);
		gl.attachShader(program, fragment);
		gl.linkProgram(program);
		check(gl.getProgrami(program, GL.LINK_STATUS) == 1, gl.getProgramInfoLog(program));
		gl.useProgram(program);
		gl.uniform1i(gl.getUniformLocation(program, "image"), 0);
		gl.uniform1i(gl.getUniformLocation(program, "layers"), 1);
		final layer = gl.getUniformLocation(program, "layer");

		final array = GL.createVertexArray();
		GL.bindVertexArray(array);
		final frame = gl.createFramebuffer();
		final color = gl.createRenderbuffer();
		gl.bindRenderbuffer(GL.RENDERBUFFER, color);
		gl.renderbufferStorage(GL.RENDERBUFFER, GL.RGBA8, 8, 8);
		gl.bindFramebuffer(GL.FRAMEBUFFER, frame);
		gl.framebufferRenderbuffer(GL.FRAMEBUFFER, GL.COLOR_ATTACHMENT0, GL.RENDERBUFFER, color);
		gl.viewport(0, 0, 8, 8);
		gl.uniform1i(layer, -1);
		checkCompressedColor(gl, 0);
		GL.activeTexture(GL.TEXTURE0);
		web.compressedTexSubImage2D(GL.TEXTURE_2D, 0, 0, 0, 4, 4, etc2, new UInt8Array(green));
		checkCompressedColor(gl, 1);

		GL.activeTexture(GL.TEXTURE1);
		gl.uniform1i(layer, 0);
		checkCompressedColor(gl, 0);
		gl.uniform1i(layer, 1);
		checkCompressedColor(gl, 1);
		final unpack = gl.createBuffer();
		gl.bindBuffer(GL.PIXEL_UNPACK_BUFFER, unpack);
		final packed = Bytes.alloc(12);
		packed.blit(4, blue, 0, 8);
		GL.bufferData(GL.PIXEL_UNPACK_BUFFER, packed.length, packed, GL.STATIC_DRAW);
		final offset:DataPointer = 4;
		GL.compressedTexSubImage3D(GL.TEXTURE_2D_ARRAY, 0, 0, 0, 1, 4, 4, 1, etc2, blue.length, offset);
		gl.bindBuffer(GL.PIXEL_UNPACK_BUFFER, null);
		gl.deleteBuffer(unpack);
		checkCompressedColor(gl, 2);

		gl.bindFramebuffer(GL.FRAMEBUFFER, null);
		gl.bindRenderbuffer(GL.RENDERBUFFER, null);
		gl.deleteFramebuffer(frame);
		gl.deleteRenderbuffer(color);
		GL.bindVertexArray(null);
		GL.deleteVertexArray(array);
		gl.useProgram(null);
		gl.deleteProgram(program);
		gl.deleteShader(vertex);
		gl.deleteShader(fragment);
		gl.deleteTexture(texture);
		gl.deleteTexture(layers);
		GL.activeTexture(GL.TEXTURE0);
		Sys.println("PASS native GL compressed textures and pixel unpack buffers");
	}

	private static function checkCompressedColor(gl:OpenGLRenderContext, channel:Int):Void
	{
		GL.drawArrays(GL.TRIANGLES, 0, 3);
		final pixel = Bytes.alloc(4);
		GL.readPixels(4, 4, 1, 1, GL.RGBA, GL.UNSIGNED_BYTE, pixel);
		check(gl.getError() == GL.NO_ERROR && pixel.get(channel) >= 240 && pixel.get((channel + 1) % 3) < 16
			&& pixel.get((channel + 2) % 3) < 16 && pixel.get(3) == 255,
			'The compressed sample must show the uploaded color, received ${pixel.toHex()}.');
	}

	private static function checkPixelReadback(gl:OpenGLRenderContext):Void
	{
		final es3:OpenGLES3RenderContext = gl;
		final webgl:WebGLRenderContext = gl;
		final webgl2:WebGL2RenderContext = gl;
		final framebuffer = gl.createFramebuffer();
		final color = gl.createRenderbuffer();
		gl.bindRenderbuffer(GL.RENDERBUFFER, color);
		gl.renderbufferStorage(GL.RENDERBUFFER, GL.RGBA8, 8, 8);
		gl.bindFramebuffer(GL.FRAMEBUFFER, framebuffer);
		gl.framebufferRenderbuffer(GL.FRAMEBUFFER, GL.COLOR_ATTACHMENT0, GL.RENDERBUFFER, color);
		gl.clearColor(1, 0, 1, 1);
		gl.clear(GL.COLOR_BUFFER_BIT);

		final data = Bytes.alloc(40);
		final expected = Bytes.alloc(data.length);
		data.fill(0, data.length, 0xa5);
		expected.fill(0, expected.length, 0xa5);
		final magenta = Bytes.ofHex("ff00ffff");
		expected.blit(20, magenta, 0, 4);
		expected.blit(28, magenta, 0, 4);
		gl.pixelStorei(GL.PACK_ROW_LENGTH, 2);
		gl.pixelStorei(GL.PACK_SKIP_ROWS, 1);
		gl.pixelStorei(GL.PACK_SKIP_PIXELS, 1);
		webgl2.readPixels(4, 3, 1, 2, GL.RGBA, GL.UNSIGNED_BYTE, new UInt8Array(data, 4, 28), 4);
		check(gl.getError() == GL.NO_ERROR && data.compare(expected) == 0, "Pack state must preserve the row padding and view boundaries.");
		#if !harness_capture
		var rejected = false;
		try webgl2.readPixels(4, 3, 1, 2, GL.RGBA, GL.UNSIGNED_BYTE, new UInt8Array(data, 4, 27), 4)
		catch (error:haxe.io.Error) rejected = error == haxe.io.Error.OutsideBounds;
		check(rejected, "Readback must reject a short view even when the backing bytes are long enough.");
		#end

		gl.pixelStorei(GL.PACK_ROW_LENGTH, 0);
		gl.pixelStorei(GL.PACK_SKIP_ROWS, 0);
		gl.pixelStorei(GL.PACK_SKIP_PIXELS, 0);
		final pixel = Bytes.alloc(4);
		webgl.readPixels(4, 4, 1, 1, GL.RGBA, GL.UNSIGNED_BYTE, new UInt8Array(pixel));
		check(gl.getError() == GL.NO_ERROR && pixel.compare(magenta) == 0, "The native WebGL 1 view must read framebuffer pixels.");

		final pack = gl.createBuffer();
		gl.bindBuffer(GL.PIXEL_PACK_BUFFER, pack);
		GL.bufferData(GL.PIXEL_PACK_BUFFER, 12, Bytes.alloc(12), GL.STATIC_DRAW);
		final offset:DataPointer = 4;
		es3.readPixels(4, 4, 1, 1, GL.RGBA, GL.UNSIGNED_BYTE, offset);
		final readback = Bytes.alloc(12);
		final start:DataPointer = 0;
		webgl2.getBufferSubData(GL.PIXEL_PACK_BUFFER, start, readback);
		check(gl.getError() == GL.NO_ERROR && readback.toHex() == "00000000ff00ffff00000000",
			"The driver must write only the selected pixel pack buffer bytes.");
		gl.bindBuffer(GL.PIXEL_PACK_BUFFER, null);
		gl.deleteBuffer(pack);
		gl.bindFramebuffer(GL.FRAMEBUFFER, null);
		gl.bindRenderbuffer(GL.RENDERBUFFER, null);
		gl.deleteFramebuffer(framebuffer);
		gl.deleteRenderbuffer(color);
		Sys.println("PASS native GL pixel readback ranges and pack state");
	}

	private static function checkRenderState(gl:OpenGLRenderContext):Void
	{
		final pack = GL.getInteger(GL.PACK_ALIGNMENT);
		final unpack = gl.getInteger(GL.UNPACK_ALIGNMENT);
		GL.pixelStorei(GL.PACK_ALIGNMENT, 1);
		gl.pixelStorei(GL.UNPACK_ALIGNMENT, 2);
		check(GL.getInteger(GL.PACK_ALIGNMENT) == 1 && gl.getInteger(GL.UNPACK_ALIGNMENT) == 2,
			"Pack and unpack alignment must retain independent values.");
		gl.pixelStorei(GL.PACK_ALIGNMENT, pack);
		gl.pixelStorei(GL.UNPACK_ALIGNMENT, unpack);

		final hint = gl.getInteger(GL.FRAGMENT_SHADER_DERIVATIVE_HINT);
		GL.hint(GL.FRAGMENT_SHADER_DERIVATIVE_HINT, GL.NICEST);
		check(gl.getInteger(GL.FRAGMENT_SHADER_DERIVATIVE_HINT) == GL.NICEST, "The driver must retain a supported hint.");
		gl.hint(GL.FRAGMENT_SHADER_DERIVATIVE_HINT, hint);
		GL.lineWidth(1);
		check(gl.getInteger(GL.LINE_WIDTH) == 1 && gl.getError() == GL.NO_ERROR, "A valid line width must reach the driver.");
		gl.lineWidth(-1);
		check(GL.getError() == GL.INVALID_VALUE, "The driver must reject a negative line width.");
		final webgl2:WebGL2RenderContext = gl;
		webgl2.polygonOffset(2, -3);
		GL.sampleCoverage(0.5, true);
		check(gl.getInteger(GL.POLYGON_OFFSET_FACTOR) == 2 && gl.getInteger(GL.POLYGON_OFFSET_UNITS) == -3
			&& GL.getInteger(GL.SAMPLE_COVERAGE_INVERT) == 1, "Raster settings must reach the driver.");
		webgl2.polygonOffset(0, 0);
		GL.sampleCoverage(1, false);

		final texture = gl.createTexture();
		gl.bindTexture(GL.TEXTURE_2D, texture);
		GL.texParameterf(GL.TEXTURE_2D, GL.TEXTURE_MIN_LOD, -2.25);
		gl.texParameteri(GL.TEXTURE_2D, GL.TEXTURE_WRAP_S, GL.CLAMP_TO_EDGE);
		check(GL.getTexParameterf(GL.TEXTURE_2D, GL.TEXTURE_MIN_LOD) == -2.25
			&& gl.getTexParameter(GL.TEXTURE_2D, GL.TEXTURE_MIN_LOD) == -2.25,
			"The typed and generic LOD queries must retain a fractional value.");
		check(GL.getTexParameteri(GL.TEXTURE_2D, GL.TEXTURE_WRAP_S) == GL.CLAMP_TO_EDGE
			&& gl.getTexParameter(GL.TEXTURE_2D, GL.TEXTURE_WRAP_S) == GL.CLAMP_TO_EDGE,
			"The typed and generic wrap queries must preserve the enum value.");
		final es3:OpenGLES3RenderContext = gl;
		final textureParams = Bytes.ofHex("aabbccdd0000000000000000aabbccdd");
		final paramView:DataPointer = textureParams;
		GL.getTexParameterfv(GL.TEXTURE_2D, GL.TEXTURE_MIN_LOD, paramView + 4);
		es3.getTexParameteriv(GL.TEXTURE_2D, GL.TEXTURE_WRAP_S, paramView + 8);
		check(textureParams.getFloat(4) == -2.25 && textureParams.getInt32(8) == GL.CLAMP_TO_EDGE
			&& textureParams.sub(0, 4).toHex() == "aabbccdd" && textureParams.sub(12, 4).toHex() == "aabbccdd",
			"Texture queries must write the selected typed values.");
		gl.deleteTexture(texture);
		GL.finish();
		check(gl.getError() == GL.NO_ERROR, "Waiting for queued GL commands must preserve successful driver state.");
		Sys.println("PASS native GL pixel storage, line width, hint, and texture parameters");
	}

	private static function checkFramebufferCommands(gl:OpenGLRenderContext):Void
	{
		final webgl2:WebGL2RenderContext = gl;
		final es3:OpenGLES3RenderContext = gl;
		final source = gl.createFramebuffer();
		final destination = gl.createFramebuffer();
		final formats = [GL.RGBA8, GL.RGBA8I, GL.RGBA8UI, GL.DEPTH24_STENCIL8];
		final attachments = [GL.COLOR_ATTACHMENT0, GL.COLOR_ATTACHMENT1, GL.COLOR_ATTACHMENT2, GL.DEPTH_STENCIL_ATTACHMENT];
		final buffers = es3.genRenderbuffers(formats.length);
		gl.bindFramebuffer(GL.FRAMEBUFFER, source);
		for (index in 0...formats.length)
		{
			gl.bindRenderbuffer(GL.RENDERBUFFER, buffers[index]);
			gl.renderbufferStorage(GL.RENDERBUFFER, formats[index], 8, 8);
			gl.framebufferRenderbuffer(GL.FRAMEBUFFER, attachments[index], GL.RENDERBUFFER, buffers[index]);
		}
		check(gl.checkFramebufferStatus(GL.FRAMEBUFFER) == GL.FRAMEBUFFER_COMPLETE, "The color and depth/stencil attachments must be complete.");

		webgl2.drawBuffers([GL.COLOR_ATTACHMENT0, GL.COLOR_ATTACHMENT1, GL.COLOR_ATTACHMENT2]);
		webgl2.clearBufferfv(GL.COLOR, 0, new Float32Array([12.0, 1.0, 0.0, 0.0, 1.0]), 1);
		es3.clearBufferiv(GL.COLOR, 1, new Int32Array([-3, 2, -1, 4]));
		GL.clearBufferuiv(GL.COLOR, 2, new UInt32Array([5, 6, 7, 8]));
		GL.clearBufferfi(GL.DEPTH_STENCIL, 0, 0.5, 7);
		GL.readBuffer(GL.COLOR_ATTACHMENT1);
		checkIntegerAttachment(gl, GL.INT, [-3, 2, -1, 4]);
		GL.readBuffer(GL.COLOR_ATTACHMENT2);
		checkIntegerAttachment(gl, GL.UNSIGNED_INT, [5, 6, 7, 8]);

		final color = gl.createRenderbuffer();
		gl.bindRenderbuffer(GL.RENDERBUFFER, color);
		gl.renderbufferStorage(GL.RENDERBUFFER, GL.RGBA8, 8, 8);
		gl.bindFramebuffer(GL.DRAW_FRAMEBUFFER, destination);
		gl.framebufferRenderbuffer(GL.DRAW_FRAMEBUFFER, GL.COLOR_ATTACHMENT0, GL.RENDERBUFFER, color);
		GL.readBuffer(GL.COLOR_ATTACHMENT0);
		es3.blitFramebuffer(0, 0, 8, 8, 0, 0, 8, 8, GL.COLOR_BUFFER_BIT, GL.NEAREST);
		gl.bindFramebuffer(GL.READ_FRAMEBUFFER, destination);
		checkDrawPixel(gl, "ff0000ff");

		#if !harness_capture
		var rejected = false;
		try webgl2.clearBufferfv(GL.COLOR, 0, new Float32Array([1.0]), 0) catch (_:haxe.io.Error) rejected = true;
		check(rejected, "An undersized color clear view must be rejected.");
		#end
		webgl2.invalidateSubFramebuffer(GL.DRAW_FRAMEBUFFER, [GL.COLOR_ATTACHMENT0], 2, 2, 4, 4);
		GL.invalidateFramebuffer(GL.DRAW_FRAMEBUFFER, [GL.COLOR_ATTACHMENT0]);
		gl.bindFramebuffer(GL.FRAMEBUFFER, null);
		gl.bindRenderbuffer(GL.RENDERBUFFER, null);
		gl.deleteFramebuffer(source);
		gl.deleteFramebuffer(destination);
		gl.deleteRenderbuffer(color);
		for (buffer in buffers) gl.deleteRenderbuffer(buffer);
		check(gl.getError() == GL.NO_ERROR, "Framebuffer operations must leave no driver errors.");
		Sys.println("PASS native GL framebuffer routing, typed clears and blit pixels");
	}

	private static function checkIntegerAttachment(gl:OpenGLRenderContext, type:Int, expected:Array<Int>):Void
	{
		final result = Bytes.alloc(16);
		#if harness_capture
		GL.readPixels(4, 4, 1, 1, GL.RGBA_INTEGER, type, result);
		#else
		final commands:lime._internal.flight.NativeGLCommands = gl;
		commands.readPixels(4, 4, 1, 1, GL.RGBA_INTEGER, type, result);
		#end
		final channels = [for (index in 0...4) result.getInt32(index * 4)];
		check(gl.getError() == GL.NO_ERROR && channels.join(",") == expected.join(","),
			'Expected integer attachment $expected, got $channels.');
	}

	private static function checkBlendState(gl:OpenGLRenderContext):Void
	{
		final equationRGB = gl.getInteger(GL.BLEND_EQUATION_RGB);
		final equationAlpha = gl.getInteger(GL.BLEND_EQUATION_ALPHA);
		final srcRGB = gl.getInteger(GL.BLEND_SRC_RGB);
		final dstRGB = gl.getInteger(GL.BLEND_DST_RGB);
		final srcAlpha = gl.getInteger(GL.BLEND_SRC_ALPHA);
		final dstAlpha = gl.getInteger(GL.BLEND_DST_ALPHA);
		final oldColor:Float32Array = gl.getParameter(GL.BLEND_COLOR);
		GL.blendEquationSeparate(GL.FUNC_REVERSE_SUBTRACT, GL.FUNC_ADD);
		gl.blendFuncSeparate(GL.SRC_ALPHA, GL.ONE_MINUS_SRC_ALPHA, GL.ONE, GL.ZERO);
		GL.blendColor(0.125, 0.25, 0.5, 0.75);
		check(gl.getInteger(GL.BLEND_EQUATION_RGB) == GL.FUNC_REVERSE_SUBTRACT && GL.getInteger(GL.BLEND_EQUATION_ALPHA) == GL.FUNC_ADD,
			"RGB and alpha must retain independent blend equations.");
		check(GL.getInteger(GL.BLEND_SRC_RGB) == GL.SRC_ALPHA && gl.getInteger(GL.BLEND_DST_RGB) == GL.ONE_MINUS_SRC_ALPHA
			&& GL.getInteger(GL.BLEND_SRC_ALPHA) == GL.ONE && gl.getInteger(GL.BLEND_DST_ALPHA) == GL.ZERO,
			"Blend factors must retain each of the four selected values.");
		final color:Float32Array = GL.getParameter(GL.BLEND_COLOR);
		check(color.length == 4 && color[0] == 0.125 && color[1] == 0.25 && color[2] == 0.5 && color[3] == 0.75,
			"The blend color query must retain all four fractional values.");
		gl.blendEquationSeparate(equationRGB, equationAlpha);
		GL.blendFuncSeparate(srcRGB, dstRGB, srcAlpha, dstAlpha);
		gl.blendColor(oldColor[0], oldColor[1], oldColor[2], oldColor[3]);
		check(gl.getError() == GL.NO_ERROR, "Valid blend state changes must reach the driver without an error.");
		Sys.println("PASS native GL separate blend equations, factors, and constant color");
	}

	private static function checkDepthAndStencilState(gl:OpenGLRenderContext):Void
	{
		final webgl2:WebGL2RenderContext = gl;
		final clear:Float = gl.getParameter(GL.DEPTH_CLEAR_VALUE);
		final range:Float32Array = gl.getParameter(GL.DEPTH_RANGE);
		GL.clearDepthf(0.25);
		webgl2.depthRange(0.25, 0.75);
		final depth:Float32Array = GL.getParameter(GL.DEPTH_RANGE);
		check(gl.getParameter(GL.DEPTH_CLEAR_VALUE) == 0.25 && depth.length == 2 && depth[0] == 0.25 && depth[1] == 0.75,
			"Depth clear and range queries must retain the fractional values.");
		GL.clearDepthf(clear);
		GL.depthRangef(range[0], range[1]);

		final front = [GL.STENCIL_FUNC, GL.STENCIL_REF, GL.STENCIL_VALUE_MASK, GL.STENCIL_WRITEMASK, GL.STENCIL_FAIL, GL.STENCIL_PASS_DEPTH_FAIL,
			GL.STENCIL_PASS_DEPTH_PASS];
		final back = [GL.STENCIL_BACK_FUNC, GL.STENCIL_BACK_REF, GL.STENCIL_BACK_VALUE_MASK, GL.STENCIL_BACK_WRITEMASK, GL.STENCIL_BACK_FAIL,
			GL.STENCIL_BACK_PASS_DEPTH_FAIL, GL.STENCIL_BACK_PASS_DEPTH_PASS];
		final originalFront = front.map(gl.getInteger);
		final originalBack = back.map(gl.getInteger);
		GL.stencilFuncSeparate(GL.FRONT, GL.EQUAL, 0, 0x78);
		gl.stencilFuncSeparate(GL.BACK, GL.NOTEQUAL, 0, 0x32);
		GL.stencilMaskSeparate(GL.FRONT, 0x12);
		gl.stencilMaskSeparate(GL.BACK, 0x56);
		GL.stencilOp(GL.KEEP, GL.INVERT, GL.REPLACE);
		gl.stencilOpSeparate(GL.BACK, GL.ZERO, GL.KEEP, GL.INCR);
		check(front.map(gl.getInteger).join(",") == [GL.EQUAL, 0, 0x78, 0x12, GL.KEEP, GL.INVERT, GL.REPLACE].join(",")
			&& back.map(gl.getInteger).join(",") == [GL.NOTEQUAL, 0, 0x32, 0x56, GL.ZERO, GL.KEEP, GL.INCR].join(","),
			"Front and back stencil functions, masks, and operations must remain independent.");
		gl.stencilFuncSeparate(GL.FRONT, originalFront[0], originalFront[1], originalFront[2]);
		gl.stencilFuncSeparate(GL.BACK, originalBack[0], originalBack[1], originalBack[2]);
		gl.stencilMaskSeparate(GL.FRONT, originalFront[3]);
		gl.stencilMaskSeparate(GL.BACK, originalBack[3]);
		gl.stencilOpSeparate(GL.FRONT, originalFront[4], originalFront[5], originalFront[6]);
		gl.stencilOpSeparate(GL.BACK, originalBack[4], originalBack[5], originalBack[6]);
		check(gl.getError() == GL.NO_ERROR, "The depth and stencil calls must reach the driver without an error.");
		Sys.println("PASS native GL depth range and separate stencil state");
	}

	private static function checkSamplerState(gl:OpenGLRenderContext):Void
	{
		final webgl2:WebGL2RenderContext = gl;
		final es3:OpenGLES3RenderContext = gl;
		final sampler = webgl2.createSampler();
		check(GL.isSampler(sampler) && es3.isSampler(sampler), "All views must recognize the same sampler object.");
		final activeTexture = gl.getInteger(GL.ACTIVE_TEXTURE);
		GL.activeTexture(GL.TEXTURE0);
		GL.bindSampler(0, sampler);
		check(gl.getInteger(GL.SAMPLER_BINDING) == @:privateAccess sampler.id, "The active texture unit must report the bound sampler.");
		webgl2.samplerParameteri(sampler, GL.TEXTURE_WRAP_S, GL.CLAMP_TO_EDGE);
		GL.samplerParameterf(sampler, GL.TEXTURE_MIN_LOD, -2.25);
		check(es3.getSamplerParameteri(sampler, GL.TEXTURE_WRAP_S) == GL.CLAMP_TO_EDGE && GL.getSamplerParameterf(sampler, GL.TEXTURE_MIN_LOD) == -2.25,
			"Sampler parameters must retain enum and fractional values.");
		final values = Bytes.ofHex("aabbccdd00000000aabbccdd");
		final pointer:DataPointer = values;
		GL.getSamplerParameterfv(sampler, GL.TEXTURE_MIN_LOD, pointer + 4);
		check(values.getFloat(4) == -2.25 && values.sub(0, 4).toHex() == "aabbccdd" && values.sub(8, 4).toHex() == "aabbccdd",
			"Sampler queries must write the selected pointer range.");
		GL.getSamplerParameteriv(sampler, GL.TEXTURE_WRAP_S, pointer + 4);
		check(values.getInt32(4) == GL.CLAMP_TO_EDGE && GL.getSamplerParameter(sampler, GL.TEXTURE_WRAP_S) == null,
			"Native Lime exposes the sampler value through its typed query.");
		webgl2.deleteSampler(sampler);
		check(!GL.isSampler(sampler) && gl.getInteger(GL.SAMPLER_BINDING) == 0 && gl.getError() == GL.NO_ERROR,
			"Deleting a sampler must clear its binding and identity.");
		GL.activeTexture(activeTexture);
		Sys.println("PASS native GL sampler lifetime and typed parameters");
	}

	private static function checkTextureAndVertexArray(gl:OpenGLRenderContext):Void
	{
		final texture = GL.createTexture();
		GL.bindTexture(GL.TEXTURE_2D, texture);
		check(gl.isTexture(texture) && gl.getParameter(GL.TEXTURE_BINDING_2D) == texture, "The texture query must preserve its typed identity.");
		GL.deleteTexture(texture);
		check(!gl.isTexture(texture), "Deleting a texture must invalidate its name.");
		final array = GL.createVertexArray();
		GL.bindVertexArray(array);
		check(gl.isVertexArray(array) && gl.getParameter(GL.VERTEX_ARRAY_BINDING) == (@:privateAccess array.id),
			"The native vertex array binding must query as an integer name.");
		GL.deleteVertexArray(array);
		check(!gl.isVertexArray(array) && gl.getError() == GL.NO_ERROR, "Deleting a vertex array must release its name.");
		#if !harness_capture
		final extension:OES_vertex_array_object = gl.getExtension("OES_vertex_array_object")
			?? NativeGLExtensions.create("OES_vertex_array_object", gl);
		final extended:GLVertexArrayObject = cast extension.createVertexArrayOES();
		extension.bindVertexArrayOES(extended);
		check(extension.isVertexArrayOES(extended) && gl.getParameter(extension.VERTEX_ARRAY_BINDING_OES) == (@:privateAccess extended.id),
			"The OES vertex array extension did not bind its own typed object.");
		extension.deleteVertexArrayOES(extended);
		check(!extension.isVertexArrayOES(extended), "The OES vertex array extension did not release its object.");
		#end
	}

	private static function checkDrawCommands(gl:OpenGLRenderContext):Void
	{
		final web:WebGLRenderContext = gl;
		final webgl2:WebGL2RenderContext = gl;
		final es3:OpenGLES3RenderContext = gl;
		final version:String = gl.getParameter(GL.VERSION);
		final header = StringTools.startsWith(version, "OpenGL ES") ? "#version 300 es\nprecision mediump float;\n" : "#version 150\n";
		final vertex = GLShader.fromSource(web, header
			+ "in vec2 pos; in int instance; flat out int selected; void main(){gl_Position=vec4(pos,0.0,1.0); selected=instance;}",
			GL.VERTEX_SHADER);
		final fragment = GLShader.fromSource(web, header
			+ "flat in int selected; out vec4 color;"
			+ "uniform float f1; uniform vec2 f2; uniform vec3 f3;"
			+ "uniform ivec2 i2; uniform ivec3 i3; uniform ivec4 i4;"
			+ "uniform uint u1; uniform uvec2 u2; uniform uvec3 u3; uniform uvec4 u4;"
			+ "uniform vec2 vectors[2]; uniform mat2 square; uniform mat2x3 columns;"
			+ "void main(){"
			+ "bool correct = f1==0.5 && f2==vec2(0.25,0.75) && f3==vec3(0.125,0.5,0.875)"
			+ " && i2==ivec2(-2,3) && i3==ivec3(4,-5,6) && i4==ivec4(7,8,-9,10)"
			+ " && u1==0xffffffffu && u2==uvec2(11,12) && u3==uvec3(13,14,15) && u4==uvec4(16,17,18,19);"
			+ "correct = correct && vectors[0]==vec2(1.5,2.5) && vectors[1]==vec2(3.5,4.5)"
			+ " && square[1]==vec2(3,4) && columns[1]==vec3(4,5,6);"
			+ "color=correct?(selected==0?vec4(1,0,0,1):vec4(0,1,0,1)):vec4(1,1,0,1);}",
			GL.FRAGMENT_SHADER);
		final program = gl.createProgram();
		gl.attachShader(program, vertex);
		gl.attachShader(program, fragment);
		gl.bindAttribLocation(program, 0, "pos");
		gl.bindAttribLocation(program, 1, "instance");
		gl.linkProgram(program);
		check(gl.getProgrami(program, GL.LINK_STATUS) == 1, gl.getProgramInfoLog(program));
		gl.useProgram(program);
		GL.uniform1f(gl.getUniformLocation(program, "f1"), 0.5);
		gl.uniform2f(gl.getUniformLocation(program, "f2"), 0.25, 0.75);
		GL.uniform3f(gl.getUniformLocation(program, "f3"), 0.125, 0.5, 0.875);
		webgl2.uniform2iv(gl.getUniformLocation(program, "i2"), new Int32Array([100, -2, 3]), 1, 2);
		GL.uniform3i(gl.getUniformLocation(program, "i3"), 4, -5, 6);
		gl.uniform4i(gl.getUniformLocation(program, "i4"), 7, 8, -9, 10);
		GL.uniform1ui(gl.getUniformLocation(program, "u1"), -1);
		gl.uniform2ui(gl.getUniformLocation(program, "u2"), 11, 12);
		es3.uniform3uiv(gl.getUniformLocation(program, "u3"), 1, new UInt32Array([13, 14, 15]));
		gl.uniform4ui(gl.getUniformLocation(program, "u4"), 16, 17, 18, 19);
		final vectors = gl.getUniformLocation(program, "vectors[0]");
		final values:DataPointer = new Float32Array([100.0, 1.5, 2.5, 3.5, 4.5]);
		GL.uniform2fv(vectors, 2, values + 4);
		web.uniformMatrix2fv(gl.getUniformLocation(program, "square"), false, new Float32Array([1.0, 2.0, 3.0, 4.0]));
		final columns = gl.getUniformLocation(program, "columns");
		final matrix = new Float32Array([100.0, 1.0, 2.0, 3.0, 4.0, 5.0, 6.0]);
		webgl2.uniformMatrix2x3fv(columns, false, matrix, 1, 6);
		final uniformReadback = Bytes.alloc(32);
		uniformReadback.fill(0, uniformReadback.length, 0xa5);
		final uniformOut:DataPointer = uniformReadback;
		GL.getUniformfv(program, columns, uniformOut + 4);
		final lastVector = gl.getUniformLocation(program, "vectors[1]");
		es3.getUniformfv(program, lastVector, uniformOut + 12);
		check(uniformReadback.getFloat(4) == 1 && uniformReadback.getFloat(8) == 2 && uniformReadback.getFloat(12) == 3.5
			&& uniformReadback.getFloat(16) == 4.5 && uniformReadback.getFloat(24) == 6
			&& uniformReadback.sub(0, 4).toHex() == "a5a5a5a5" && uniformReadback.sub(28, 4).toHex() == "a5a5a5a5",
			"Typed uniform queries must preserve matrix layout, array element values, and surrounding bytes.");
		final signedLocation = gl.getUniformLocation(program, "i2");
		final unsignedLocation = gl.getUniformLocation(program, "u1");
		GL.getUniformiv(program, signedLocation, uniformOut + 4);
		GL.getUniformuiv(program, unsignedLocation, uniformOut + 12);
		check(uniformReadback.getInt32(4) == -2 && uniformReadback.getInt32(8) == 3 && uniformReadback.getInt32(12) == -1
			&& GL.getUniformf(program, gl.getUniformLocation(program, "f1")) == 0.5,
			"Uniform queries must preserve unsigned bits, signed values and scalar floats.");
		#if !harness_capture
		final matrixResult:Float32Array = webgl2.getUniform(program, columns);
		final vectorResult:Float32Array = GL.getUniform(program, lastVector);
		check(matrixResult.length == 6 && matrixResult[5] == 6 && vectorResult.length == 2 && vectorResult[1] == 4.5,
			"Generic uniforms must use the shape of the linked location.");
		var readRejected = false;
		try GL.getUniformfv(program, columns, uniformOut + 12) catch (_:haxe.io.Error) readRejected = true;
		check(readRejected, "A uniform query must reject insufficient space for the linked type.");
		var vectorRejected = false;
		try GL.uniform2fv(vectors, 0x7fffffff, values + 4) catch (_:haxe.io.Error) vectorRejected = true;
		check(vectorRejected, "A raw uniform upload must reject a count beyond the source range.");
		// A WebGL 2 length past the view is kept within it, as Lime keeps it, so this uploads the six values left
		matrix[1] = 7.0;
		webgl2.uniformMatrix2x3fv(columns, false, matrix, 1, 12);
		final clampedMatrix:Float32Array = webgl2.getUniform(program, columns);
		check(gl.getError() == GL.NO_ERROR && clampedMatrix[0] == 7 && clampedMatrix[5] == 6,
			"A WebGL 2 uniform length past the view must upload what the view holds.");
		#end
		Sys.println("PASS native GL uniform value readback");

		final array = gl.createVertexArray();
		gl.bindVertexArray(array);
		final positions = gl.createBuffer();
		gl.bindBuffer(GL.ARRAY_BUFFER, positions);
		final vertices = Bytes.alloc(40);
		final corners = [-7.0, -1.0, -1.0, -1.0, 3.0, -1.0, -1.0, 3.0];
		for (index in 0...corners.length)
			vertices.setFloat(index * 4, corners[index]);
		vertices.setInt32(36, 1);
		GL.bufferData(GL.ARRAY_BUFFER, vertices.length, vertices, GL.STATIC_DRAW);
		GL.vertexAttribPointer(0, 2, GL.FLOAT, false, 8, 8);
		GL.vertexAttribIPointer(1, 1, GL.INT, 4, 32);
		GL.vertexAttribDivisor(1, 1);
		GL.enableVertexAttribArray(0);
		GL.enableVertexAttribArray(1);

		final indices = gl.createBuffer();
		gl.bindBuffer(GL.ELEMENT_ARRAY_BUFFER, indices);
		GL.bufferData(GL.ELEMENT_ARRAY_BUFFER, 8, Bytes.ofHex("ffff000001000200"), GL.STATIC_DRAW);

		gl.viewport(0, 0, 8, 8);
		gl.clearColor(0, 0, 1, 1);
		gl.clear(GL.COLOR_BUFFER_BIT);
		checkQueryState(gl);
		GL.drawArrays(GL.TRIANGLES, 0, 3);
		checkDrawPixel(gl, "ff0000ff");
		GL.drawArraysInstanced(GL.TRIANGLES, 0, 3, 2);
		checkDrawPixel(gl, "00ff00ff");
		final indexOffset:DataPointer = 2;
		webgl2.drawElements(GL.TRIANGLES, 3, GL.UNSIGNED_SHORT, indexOffset);
		checkDrawPixel(gl, "ff0000ff");
		GL.drawElementsInstanced(GL.TRIANGLES, 3, GL.UNSIGNED_SHORT, 2, 2);
		checkDrawPixel(gl, "00ff00ff");
		GL.drawRangeElements(GL.TRIANGLES, 0, 2, 3, GL.UNSIGNED_SHORT, 2);
		checkDrawPixel(gl, "ff0000ff");

		#if !harness_capture
		final extension:ANGLE_instanced_arrays = gl.getExtension("ANGLE_instanced_arrays")
			?? NativeGLExtensions.create("ANGLE_instanced_arrays", gl);
		extension.vertexAttribDivisorANGLE(1, 1);
		extension.drawArraysInstancedANGLE(GL.TRIANGLES, 0, 3, 2);
		checkDrawPixel(gl, "00ff00ff");
		extension.drawElementsInstancedANGLE(GL.TRIANGLES, 3, GL.UNSIGNED_SHORT, 2, 1);
		checkDrawPixel(gl, "ff0000ff");
		#end

		gl.deleteVertexArray(array);
		gl.deleteBuffer(positions);
		gl.deleteBuffer(indices);
		gl.useProgram(null);
		gl.deleteProgram(program);
		gl.deleteShader(vertex);
		gl.deleteShader(fragment);
		Sys.println("PASS native GL scalar, vector and matrix uniforms and array, indexed and instanced draw pixels");
	}

	private static function checkQueryState(gl:OpenGLRenderContext):Void
	{
		final webgl2:WebGL2RenderContext = gl;
		final es3:OpenGLES3RenderContext = gl;
		final target = GL.ANY_SAMPLES_PASSED;
		final query = webgl2.createQuery();
		check(query != null && !GL.isQuery(query), "A generated query name becomes an object on first use.");
		es3.beginQuery(target, query);
		check(GL.isQuery(query) && webgl2.getQuery(target, GL.CURRENT_QUERY) == query, "The active query must retain its name across views.");
		final values = Bytes.ofHex("aabbccdd00000000aabbccdd");
		final pointer:DataPointer = values;
		GL.getQueryiv(target, GL.CURRENT_QUERY, pointer + 4);
		check(values.getInt32(4) == @:privateAccess query.id && es3.getQueryi(target, GL.CURRENT_QUERY) == values.getInt32(4),
			"The scalar and pointer query target results must identify the active query.");
		GL.drawArrays(GL.TRIANGLES, 0, 3);
		GL.endQuery(target);
		gl.finish();
		check(GL.getQuery(target, GL.CURRENT_QUERY) == null && es3.getQueryObjectui(query, GL.QUERY_RESULT_AVAILABLE) == 1,
			"A completed query must become readable and release its active binding.");
		es3.getQueryObjectuiv(query, GL.QUERY_RESULT, pointer + 4);
		check(values.getInt32(4) == 1 && values.sub(0, 4).toHex() == "aabbccdd" && values.sub(8, 4).toHex() == "aabbccdd"
			&& webgl2.getQueryParameter(query, GL.QUERY_RESULT) == 1 && webgl2.getQueryParameter(query, GL.QUERY_RESULT_AVAILABLE) == true,
			"The native query must write its result through the selected pointer range, and Lime 8.4's getQueryParameter give it (#2677).");
		#if !harness_capture
		var rejected = false;
		try GL.getQueryObjectuiv(query, GL.QUERY_RESULT, pointer + 9) catch (_:haxe.io.Error) rejected = true;
		check(rejected, "An out-of-range query output must be rejected.");
		final commands:lime._internal.flight.NativeGLCommands = gl;
		final version:String = gl.getParameter(GL.VERSION);
		if (!StringTools.startsWith(version, "OpenGL ES") && (gl.getInteger(0x821B) > 4
			|| (gl.getInteger(0x821B) == 4 && gl.getInteger(0x821C) >= 4) || gl.getExtension("ARB_query_buffer_object") != null))
		{
			final queryBuffer = gl.createBuffer();
			gl.bindBuffer(0x9192, queryBuffer);
			check(GL.getQueryObjectui(query, GL.QUERY_RESULT) == 1 && commands.getInteger(0x9193) == @:privateAccess queryBuffer.id,
				"CPU query results must preserve a bound query buffer.");
			gl.deleteBuffer(queryBuffer);
		}
		#end
		webgl2.deleteQuery(query);
		check(!GL.isQuery(query) && gl.getError() == GL.NO_ERROR, "Deleting a completed query must release its name.");
		Sys.println("PASS native GL query identity and typed results");
	}

	private static function checkVertexState(gl:OpenGLRenderContext):Void
	{
		final es3:OpenGLES3RenderContext = gl;
		final webgl2:WebGL2RenderContext = gl;
		final index = 2;
		final data = Bytes.alloc(24);
		final pointer:DataPointer = data;
		data.setFloat(4, 0.5);
		data.setFloat(8, -0.25);
		webgl2.vertexAttrib2fv(index, pointer + 4);
		GL.getVertexAttribfv(index, GL.CURRENT_VERTEX_ATTRIB, pointer + 4);
		check(data.getFloat(4) == 0.5 && data.getFloat(8) == -0.25 && data.getFloat(12) == 0 && data.getFloat(16) == 1,
			"The current floating attribute must retain its supplied values and default components.");

		es3.vertexAttribI4i(index, -7, 9, -11, 13);
		data.fill(0, data.length, 0xa5);
		es3.getVertexAttribIiv(index, GL.CURRENT_VERTEX_ATTRIB, pointer + 4);
		check(data.getInt32(4) == -7 && data.getInt32(12) == -11 && data.getInt32(16) == 13
			&& data.sub(0, 4).toHex() == "a5a5a5a5" && data.sub(20, 4).toHex() == "a5a5a5a5",
			"The current signed attribute must preserve its values and surrounding bytes.");
		data.setInt32(4, -1);
		data.setInt32(8, 3);
		data.setInt32(12, 5);
		data.setInt32(16, 7);
		GL.vertexAttribI4uiv(index, pointer + 4);
		GL.getVertexAttribIuiv(index, GL.CURRENT_VERTEX_ATTRIB, pointer + 4);
		check(data.getInt32(4) == -1 && data.getInt32(8) == 3 && data.getInt32(16) == 7,
			"The unsigned attribute must preserve values across all 32 bits.");
		#if !harness_capture
		var rejected = false;
		try gl.vertexAttrib4fv(index, pointer + 12) catch (error:haxe.io.Error) rejected = error == haxe.io.Error.OutsideBounds;
		check(rejected, "The attribute upload must reject insufficient source bytes.");
		#end
		GL.vertexAttrib4f(index, 0, 0, 0, 1);

		final array = GL.createVertexArray();
		final buffer = gl.createBuffer();
		GL.bindVertexArray(array);
		gl.bindBuffer(GL.ARRAY_BUFFER, buffer);
		GL.bufferData(GL.ARRAY_BUFFER, 32, Bytes.alloc(32), GL.STATIC_DRAW);
		final offset:DataPointer = 8;
		es3.vertexAttribIPointer(index, 2, GL.INT, 8, offset);
		check(es3.getVertexAttribi(index, GL.VERTEX_ATTRIB_ARRAY_INTEGER) == 1
			&& GL.getVertexAttribf(index, GL.VERTEX_ATTRIB_ARRAY_STRIDE) == 8, "The integer vertex input must preserve its format and stride.");
		#if (!harness_capture || !hl)
		check(webgl2.getVertexAttribOffset(index, GL.VERTEX_ATTRIB_ARRAY_POINTER) == offset, "The integer input must retain its byte offset.");
		#end
		webgl2.vertexAttribPointer(index, 2, GL.FLOAT, false, 8, offset);
		check(webgl2.getVertexAttrib(index, GL.VERTEX_ATTRIB_ARRAY_INTEGER) == 0, "The floating vertex input must replace the integer format.");
		#if (!harness_capture || !hl)
		check(GL.getVertexAttribPointerv(index, GL.VERTEX_ATTRIB_ARRAY_POINTER) == offset, "The floating input must retain its byte offset.");
		#end
		GL.bindVertexArray(null);
		gl.bindBuffer(GL.ARRAY_BUFFER, null);
		GL.deleteVertexArray(array);
		gl.deleteBuffer(buffer);
		check(gl.getError() == GL.NO_ERROR, "Valid vertex state queries must succeed.");
		Sys.println("PASS native GL vertex attribute values and buffer inputs");
	}

	private static function checkSync(gl:OpenGLRenderContext):Void
	{
		final es3:OpenGLES3RenderContext = gl;
		final webgl2:WebGL2RenderContext = gl;
		final fence = GL.fenceSync(GL.SYNC_GPU_COMMANDS_COMPLETE, 0);
		check(fence != null && webgl2.isSync(fence), "Creating a fence must return a live handle.");
		final checks = Bytes.ofHex("aabbccdd00000000aabbccdd");
		final target:DataPointer = checks;
		es3.getSyncParameteriv(fence, GL.SYNC_CONDITION, target + 4);
		#if harness_capture
		check(checks.toHex() == "aabbccdd00000000aabbccdd" && webgl2.getSyncParameter(fence, GL.SYNC_CONDITION) == null,
			"The guarded Lime target leaves native sync parameters unimplemented.");
		#else
		check(checks.getInt32(4) == GL.SYNC_GPU_COMMANDS_COMPLETE && checks.sub(0, 4).toHex() == "aabbccdd"
			&& checks.sub(8, 4).toHex() == "aabbccdd", "A typed fence query must preserve surrounding bytes.");
		check(webgl2.getSyncParameter(fence, GL.SYNC_CONDITION) == GL.SYNC_GPU_COMMANDS_COMPLETE, "The WebGL view must query the same fence.");
		#end
		GL.waitSync(fence, 0, haxe.Int64.make(-1, -1));
		GL.finish();
		final result = webgl2.clientWaitSync(fence, 0, haxe.Int64.ofInt(0));
		check(result == GL.ALREADY_SIGNALED || result == GL.CONDITION_SATISFIED, "A finished fence must signal the client.");
		#if harness_capture
		check(GL.getSyncParameteri(fence, GL.SYNC_STATUS) == 0, "The guarded Lime target returns zero from the native sync status query.");
		#else
		check(GL.getSyncParameteri(fence, GL.SYNC_STATUS) == GL.SIGNALED, "The driver must report the signaled fence.");
		#end
		es3.deleteSync(fence);
		check(!GL.isSync(fence) && gl.getError() == GL.NO_ERROR, "Deleting a fence must expire its handle.");
		Sys.println("PASS native GL sync fences, typed parameters and waits");
	}

	private static function checkTransformFeedback(gl:OpenGLRenderContext):Void
	{
		final es3:OpenGLES3RenderContext = gl;
		final webgl2:WebGL2RenderContext = gl;
		final feedback = es3.genTransformFeedbacks(1)[0];
		webgl2.bindTransformFeedback(GL.TRANSFORM_FEEDBACK, feedback);
		check(GL.isTransformFeedback(feedback), "A bound transform feedback object must be valid.");
		#if !harness_capture
		check(GL.getParameter(GL.TRANSFORM_FEEDBACK_BINDING) == feedback, "The binding query must return the original object.");
		#end
		final source = gl.createBuffer();
		final copy = gl.createBuffer();
		final initial = Bytes.alloc(64);
		#if (harness_capture && hl)
		// Lime 8.3.2's HashLink varying-name marshaller passes only the first code point.
		initial.setFloat(20, 2);
		initial.setFloat(24, 3);
		initial.setFloat(28, 4);
		initial.setFloat(32, 1);
		initial.setFloat(36, 2);
		initial.setFloat(40, 3);
		initial.setFloat(44, 4);
		#end
		gl.bindBuffer(GL.TRANSFORM_FEEDBACK_BUFFER, source);
		GL.bufferData(GL.TRANSFORM_FEEDBACK_BUFFER, initial.length, initial, GL.STATIC_DRAW);
		GL.bindBufferBase(GL.TRANSFORM_FEEDBACK_BUFFER, 0, source);
		final start:DataPointer = 16;
		es3.bindBufferRange(GL.TRANSFORM_FEEDBACK_BUFFER, 0, source, start, 32);

		#if (!harness_capture || !hl)
		final web:WebGLRenderContext = gl;
		final version:String = gl.getParameter(GL.VERSION);
		final header = StringTools.startsWith(version, "OpenGL ES") ? "#version 300 es\nprecision mediump float;\n" : "#version 150\n";
		final vertex = GLShader.fromSource(web, header + "out vec4 outputValue; void main(){gl_Position=vec4(0,0,0,1);"
			+ "outputValue=vec4(float(gl_VertexID),2,3,4);}", GL.VERTEX_SHADER);
		final fragment = GLShader.fromSource(web, header + "out vec4 color; void main(){color=vec4(1.0);}", GL.FRAGMENT_SHADER);
		final program = gl.createProgram();
		gl.attachShader(program, vertex);
		gl.attachShader(program, fragment);
		webgl2.transformFeedbackVaryings(program, ["outputValue"], GL.INTERLEAVED_ATTRIBS);
		gl.linkProgram(program);
		check(gl.getProgrami(program, GL.LINK_STATUS) == 1, gl.getProgramInfoLog(program));
		final varying = GL.getTransformFeedbackVarying(program, 0);
		check(varying != null && varying.name == "outputValue" && varying.type == GL.FLOAT_VEC4 && varying.size == 1,
			"The driver must report the linked varying's name, type and size.");
		final array = GL.createVertexArray();
		GL.bindVertexArray(array);
		gl.useProgram(program);
		gl.enable(GL.RASTERIZER_DISCARD);
		es3.beginTransformFeedback(GL.POINTS);
		GL.drawArrays(GL.POINTS, 0, 1);
		webgl2.pauseTransformFeedback();
		webgl2.resumeTransformFeedback();
		GL.drawArrays(GL.POINTS, 1, 1);
		es3.endTransformFeedback();
		gl.disable(GL.RASTERIZER_DISCARD);
		gl.useProgram(null);
		GL.bindVertexArray(null);
		GL.deleteVertexArray(array);
		gl.deleteProgram(program);
		gl.deleteShader(vertex);
		gl.deleteShader(fragment);
		#end

		gl.bindBuffer(GL.COPY_READ_BUFFER, source);
		gl.bindBuffer(GL.COPY_WRITE_BUFFER, copy);
		GL.bufferData(GL.COPY_WRITE_BUFFER, 48, Bytes.alloc(48), GL.STATIC_DRAW);
		final destination:DataPointer = 8;
		webgl2.copyBufferSubData(GL.COPY_READ_BUFFER, GL.COPY_WRITE_BUFFER, start, destination, 32);
		final captured = Bytes.alloc(48);
		final zero:DataPointer = 0;
		webgl2.getBufferSubData(GL.COPY_WRITE_BUFFER, zero, captured);
		check(captured.getFloat(8) == 0 && captured.getFloat(12) == 2 && captured.getFloat(20) == 4 && captured.getFloat(24) == 1
			&& captured.getFloat(36) == 4 && captured.sub(0, 8).toHex() == "0000000000000000"
			&& captured.sub(40, 8).toHex() == "0000000000000000", "The copy must preserve both captured vertices and surrounding bytes.");

		gl.bindBuffer(GL.COPY_READ_BUFFER, null);
		gl.bindBuffer(GL.COPY_WRITE_BUFFER, null);
		GL.bindBufferBase(GL.TRANSFORM_FEEDBACK_BUFFER, 0, null);
		webgl2.bindTransformFeedback(GL.TRANSFORM_FEEDBACK, null);
		webgl2.deleteTransformFeedback(feedback);
		gl.deleteBuffer(source);
		gl.deleteBuffer(copy);
		check(!GL.isTransformFeedback(feedback) && gl.getError() == GL.NO_ERROR, "Deleting the transform feedback object must release its name.");
		Sys.println("PASS native GL transform feedback and indexed buffer ranges");
	}

	private static function checkDrawPixel(gl:OpenGLRenderContext, expected:String):Void
	{
		final pixels = Bytes.alloc(4);
		GL.readPixels(4, 4, 1, 1, GL.RGBA, GL.UNSIGNED_BYTE, pixels);
		check(gl.getError() == GL.NO_ERROR && pixels.toHex() == expected, 'Expected draw pixel $expected, got ${pixels.toHex()}.');
	}
}
