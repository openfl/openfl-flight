import lime.net.oauth.OAuthClient;
import lime.net.oauth.OAuthConsumer;
import lime.net.oauth.OAuthToken.OAuth1AccessToken;
import lime.net.oauth.OAuthToken.OAuth2AccessToken;
import lime.net.oauth.OAuthVersion;
import lime.tools.Dependency;

#if (hl || cpp || html5)
import lime.graphics.WebGLRenderContext;
import lime.graphics.opengl.ext.EXT_texture_filter_anisotropic;
#end

#if (hl || cpp)
import haxe.Int64;
import haxe.io.Bytes;
import lime.graphics.Image;
import lime.graphics.cairo.Cairo;
import lime.graphics.cairo.CairoImageSurface;
import lime.media.AudioManager;
import lime.media.openal.AL;
import lime.media.vorbis.VorbisFile;
import lime.net.curl.CURL;
import lime.text.Font;
import lime.text.harfbuzz.HBBuffer;
import lime.graphics.RenderContext;
import lime.graphics.opengl.GL;
import lime.utils.ArrayBuffer;
import lime.utils.BytePointer;
import lime.utils.DataPointer;
import lime.utils.UInt8Array;
#elseif (js && html5)
import lime.media.howlerjs.Howl;
import lime.media.howlerjs.Howler;
#end

class LimePackageBehavior
{
	#if (hl || cpp || html5)
	public static function gl(context:WebGLRenderContext):Dynamic
	{
		final buffer = context.createBuffer();
		context.bindBuffer(context.ARRAY_BUFFER, buffer);
		final bound = context.getParameter(context.ARRAY_BUFFER_BINDING) == buffer;
		final live = context.isBuffer(buffer);
		context.disable(context.SCISSOR_TEST);
		final disabled = !context.isEnabled(context.SCISSOR_TEST);
		context.enable(context.SCISSOR_TEST);
		final enabled = context.isEnabled(context.SCISSOR_TEST);
		context.disable(context.SCISSOR_TEST);
		context.deleteBuffer(buffer);
		return {bound: bound, live: live, scissor: [disabled, enabled], deleted: !context.isBuffer(buffer)};
	}

	public static function glExtensions(context:WebGLRenderContext):Dynamic
	{
		final name = "EXT_texture_filter_anisotropic";
		final extension:EXT_texture_filter_anisotropic = context.getExtension(name);
		if (extension == null) throw 'The behavior fixture needs $name.';
		return {
			tokens: [extension.TEXTURE_MAX_ANISOTROPY_EXT, extension.MAX_TEXTURE_MAX_ANISOTROPY_EXT],
			available: context.getParameter(extension.MAX_TEXTURE_MAX_ANISOTROPY_EXT) >= 1,
			unknown: context.getExtension("OPENFL_missing_fixture") == null
		};
	}
	#end

	public static function tools():Dynamic
	{
		final dependency = new Dependency("fixture", "deps/fixture");
		dependency.embed = true;
		dependency.forceLoad = true;
		final clone = dependency.clone();
		final fields = {name: clone.name, path: clone.path, embed: clone.embed, forceLoad: clone.forceLoad};
		clone.path = "deps/copy";
		return {fields: fields, independent: dependency.path == "deps/fixture" && clone != dependency};
	}

	#if (hl || cpp)
	/**
		DataPointer's conversions and operators, and a raw native address (a number cast to DataPointer, as memory
		from another native library arrives) used in GL calls. Addresses differ per run, so only their differences
		and the bytes read through them are recorded.
	**/
	public static function dataPointer(context:RenderContext):Dynamic
	{
		final five:DataPointer = 5;
		final two:DataPointer = 2;
		final bytes = Bytes.ofHex("0102030405060708");
		final fromBytes:DataPointer = bytes;
		final fromData:DataPointer = bytes.getData();
		final buffer:ArrayBuffer = bytes;
		final fromBuffer:DataPointer = buffer;
		final view = new UInt8Array(buffer, 2, 4);
		final fromView:DataPointer = view;
		final fromPointer:DataPointer = new BytePointer(bytes, 3);
		final none:DataPointer = (null : Bytes);
		final base:Float = fromBytes;
		final difference = (pointer:DataPointer) -> (pointer : Float) - base;

		final gl = context.gles2;
		final pixels = Bytes.ofHex("102030ff405060ff");
		final address:Float = (pixels : DataPointer);
		final raw:DataPointer = cast address;
		final texture = gl.createTexture();
		gl.bindTexture(GL.TEXTURE_2D, texture);
		gl.texParameteri(GL.TEXTURE_2D, GL.TEXTURE_MIN_FILTER, GL.NEAREST);
		gl.texParameteri(GL.TEXTURE_2D, GL.TEXTURE_MAG_FILTER, GL.NEAREST);
		gl.texImage2D(GL.TEXTURE_2D, 0, GL.RGBA, 2, 1, 0, GL.RGBA, GL.UNSIGNED_BYTE, raw);
		final framebuffer = gl.createFramebuffer();
		gl.bindFramebuffer(GL.FRAMEBUFFER, framebuffer);
		gl.framebufferTexture2D(GL.FRAMEBUFFER, GL.COLOR_ATTACHMENT0, GL.TEXTURE_2D, texture, 0);
		final complete = gl.checkFramebufferStatus(GL.FRAMEBUFFER) == GL.FRAMEBUFFER_COMPLETE;
		final read = Bytes.alloc(8);
		final readAddress:Float = (read : DataPointer);
		gl.readPixels(0, 0, 2, 1, GL.RGBA, GL.UNSIGNED_BYTE, (cast readAddress : DataPointer));
		gl.bindFramebuffer(GL.FRAMEBUFFER, null);
		gl.deleteFramebuffer(framebuffer);
		gl.deleteTexture(texture);

		final vertices = gl.createBuffer();
		gl.bindBuffer(GL.ARRAY_BUFFER, vertices);
		final data = Bytes.alloc(64);
		final dataAddress:Float = (data : DataPointer);
		gl.bufferData(GL.ARRAY_BUFFER, 64, (cast dataAddress : DataPointer), GL.STATIC_DRAW);
		final size = gl.getBufferParameteri(GL.ARRAY_BUFFER, GL.BUFFER_SIZE);
		final offset:Float = 12;
		gl.vertexAttribPointer(0, 2, GL.FLOAT, false, 16, (cast offset : DataPointer));
		final attribOffset:Float = gl.getVertexAttribPointerv(0, GL.VERTEX_ATTRIB_ARRAY_POINTER);
		gl.bindBuffer(GL.ARRAY_BUFFER, null);
		gl.deleteBuffer(vertices);

		return {
			int: [(five : Float), (five + 3 : Float), (five - 2 : Float), (five + two : Float), (five - two : Float)],
			compare: [five == 5, five != 4, five > 4, five >= 5, five < 6, five <= 5, five == two, five != two],
			fromBytes: ([base != 0, difference(fromBytes + 4), difference(fromPointer), difference(fromView), difference(fromData),
				difference(fromBuffer), fromBytes == fromData] : Array<Dynamic>),
			none: ([(none : Float), none == 0] : Array<Dynamic>),
			glRaw: ([complete, read.toHex(), size, attribOffset, gl.getError()] : Array<Dynamic>)
		};
	}

	public static function openal():Dynamic
	{
		AudioManager.init();
		final buffer = AL.createBuffer();
		final samples = UInt8Array.fromBytes(Bytes.ofHex("0000112233440000"));
		AL.bufferData(buffer, AL.FORMAT_MONO16, samples, samples.length, 8000);
		final metadata = [AL.getBufferi(buffer, AL.FREQUENCY), AL.getBufferi(buffer, AL.BITS), AL.getBufferi(buffer, AL.CHANNELS),
			AL.getBufferi(buffer, AL.SIZE)];
		final live = AL.isBuffer(buffer);
		AL.deleteBuffer(buffer);
		return {metadata: metadata, live: live, deleted: !AL.isBuffer(buffer)};
	}

	public static function harfbuzz():Dynamic
	{
		final buffer = new HBBuffer();
		buffer.addUTF8("AéB", 1, -1);
		buffer.guessSegmentProperties();
		return {
			glyphs: [for (glyph in buffer.getGlyphInfo()) [glyph.codepoint, glyph.cluster]],
			direction: Std.string(buffer.direction),
			script: Std.string(buffer.script)
		};
	}

	public static function cairo():Dynamic
	{
		final image = new Image(null, 0, 0, 4, 4, 0, DATA);
		image.format = BGRA32;
		image.premultiplied = true;
		final surface:CairoImageSurface = CairoImageSurface.fromImage(image);
		final context = new Cairo(surface);
		context.save();
		context.rectangle(1, 1, 2, 2);
		context.clip();
		context.setSourceRGB(0, 1, 0);
		context.paint();
		context.restore();
		surface.flush();
		return {
			layout: [surface.width, surface.height, surface.stride],
			pixels: [image.getPixel32(0, 0), image.getPixel32(1, 1), image.getPixel32(2, 2), image.getPixel32(3, 3)]
		};
	}

	public static function vorbis():Dynamic
	{
		final file = VorbisFile.fromFile("test/fixtures/media/vorbis-chained.ogg");
		final pcm = Bytes.alloc(24);
		final seek = file.pcmSeek(3);
		final count = file.read(pcm, 0, pcm.length);
		final result = {
			streams: file.streams(),
			rates: [file.info(0).rate, file.info(1).rate],
			total: Int64.toStr(file.pcmTotal()),
			seek: seek,
			count: count,
			pcm: pcm.toHex()
		};
		file.clear();
		return result;
	}

	public static function curl():Dynamic
	{
		final handle = new CURL();
		final escaped = handle.escape("A B/~", 0);
		final clone = handle.clone();
		final result = {
			date: CURL.getDate("Sat, 01 Jan 2000 00:00:00 GMT", 0),
			escaped: escaped,
			roundTrip: clone.unescape(escaped, 0, 0),
			independent: clone != handle
		};
		clone.cleanup();
		handle.cleanup();
		return result;
	}

	public static function font():Dynamic
	{
		final font = Font.fromFile("openfl/assets/fonts/NotoSerif-Regular.ttf");
		final glyph = font.getGlyph("A");
		final metrics = font.getGlyphMetrics(glyph);
		return {glyphs: [glyph, font.getGlyph("é")], advance: metrics.advance.x, height: metrics.height};
	}
	#elseif (js && html5)
	public static function howler():Dynamic
	{
		final volume:Float = cast Howler.volume();
		Howler.volume(0.4);
		final adjusted:Float = cast Howler.volume();
		Howler.volume(volume);
		final sound = new Howl({src: ["fixture.wav"], preload: false});
		final state = sound.state();
		sound.unload();
		return {wav: Howler.codecs("wav"), volume: adjusted, state: state};
	}
	#end

	public static function oauth():Dynamic
	{
		final consumer = new OAuthConsumer("fixture", "secret");
		final client = new OAuthClient(OAuthVersion.V1, consumer);
		final initial = Std.string(client.version);
		client.version = OAuthVersion.V2;
		return {
			consumer: client.consumer == consumer,
			versions: [initial, Std.string(client.version)],
			optionalSecret: new OAuth1AccessToken("fixture").secret,
			accessExpiry: new OAuth2AccessToken("fixture", 900).expires
		};
	}
}
