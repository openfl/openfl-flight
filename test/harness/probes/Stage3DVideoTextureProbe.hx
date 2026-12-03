import haxe.Timer;
import js.Browser;
import js.html.MediaStream;
import js.Syntax;
import openfl.Vector;
import openfl.display3D.Context3D;
import openfl.display3D._internal.Stage3DGL.GLContext;
import openfl.display3D._internal.Stage3DGL.UInt8Array;
import openfl.events.Event;
import openfl.net.NetConnection;
import openfl.net.NetStream;
import openfl.utils.AGALMiniAssembler;

class Stage3DVideoTextureProbe
{
	public static function main():Void
	{
		var target = Browser.document.createCanvasElement();
		target.width = target.height = 64;
		Browser.document.body.appendChild(target);
		var gl:GLContext = cast target.getContextWebGL();
		var context = @:privateAccess new Context3D(null);
		@:privateAccess context.__attachGL(gl);
		context.configureBackBuffer(64, 64, 0, false);
		context.setBlendFactors(ONE, ZERO);
		var program = new AGALMiniAssembler().assemble2(context, 1, "mov op, va0\nmov v0, va1", "tex oc, v0, fs0 <2d,nearest,nomip>");
		context.setProgram(program);
		var vertices = context.createVertexBuffer(3, 8);
		vertices.uploadFromVector(Vector.ofArray([
			-1., -1., 0., 1., 0.5, 0.5, 0., 1.,
			3., -1., 0., 1., 0.5, 0.5, 0., 1.,
			-1., 3., 0., 1., 0.5, 0.5, 0., 1.
		]), 0, 3);
		context.setVertexBufferAt(0, vertices);
		context.setVertexBufferAt(1, vertices, 4);
		var indices = context.createIndexBuffer(3);
		indices.uploadFromVector(Vector.ofArray([0, 1, 2]), 0, 3);
		var texture = context.createVideoTexture();
		context.setTextureAt(0, texture);

		var source = Browser.document.createCanvasElement();
		source.width = source.height = 4;
		var painter = source.getContext2d();
		var stream:MediaStream = Syntax.code("{0}.captureStream(0)", source);
		var track = stream.getVideoTracks()[0];
		var connection = new NetConnection();
		connection.connect(null);
		var netStream = new NetStream(connection);
		@:privateAccess netStream.__video.muted = true;
		var ready = false;
		var readyWhenAttached = false;
		var firstFrame = false;
		texture.addEventListener(Event.TEXTURE_READY, function(event:Event):Void {
			if (event.bubbles || event.cancelable || texture.videoWidth != 4 || texture.videoHeight != 4)
				throw "VideoTexture readiness did not expose the decoded frame dimensions.";
			if (ready) return;
			ready = true;
			var readyTexture = context.createVideoTexture();
			readyTexture.addEventListener(Event.TEXTURE_READY, _ -> {
				if (readyTexture.videoWidth != 4 || readyTexture.videoHeight != 4)
					throw "An already-ready stream did not expose its dimensions after attachment.";
				readyWhenAttached = true;
				readyTexture.dispose();
			});
			readyTexture.attachNetStream(netStream);
			if (readyWhenAttached || readyTexture.videoWidth != null || readyTexture.videoHeight != null)
				throw "Ready dimensions were exposed synchronously when attaching a ready stream.";
		});
		texture.attachNetStream(netStream);
		netStream.play(cast stream);

		var pixel = new UInt8Array(4);
		var timer = new Timer(25);
		timer.run = function():Void {
			painter.fillStyle = firstFrame ? "#00ff00" : "#0000ff";
			painter.fillRect(0, 0, 4, 4);
			Syntax.code("{0}.requestFrame()", track);
			if (!readyWhenAttached) return;
			context.drawTriangles(indices);
			gl.readPixels(32, 32, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, pixel);
			if (!firstFrame && pixel[0] < 12 && pixel[1] < 12 && pixel[2] > 235) firstFrame = true;
			else if (firstFrame && pixel[0] < 12 && pixel[1] > 235 && pixel[2] < 12)
			{
				texture.attachNetStream(null);
				context.drawTriangles(indices);
				gl.readPixels(32, 32, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, pixel);
				if (texture.videoWidth != 4 || texture.videoHeight != 4 || (pixel[0] | pixel[1] | pixel[2]) != 0 || gl.getError() != gl.NO_ERROR)
					throw "Detached VideoTexture retained its video frame";
				if ((@:privateAccess netStream.__video.srcObject) != stream)
					throw "Detaching a VideoTexture stopped its borrowed NetStream.";
				timer.stop();
				track.stop();
				netStream.close();
				texture.dispose();
				Browser.document.body.setAttribute("data-stage3d-video", "pass");
			}
		};
	}
}
