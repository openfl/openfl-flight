import lime._internal.flight.HostRenderContext as RenderContext;
import haxe.Timer;
import openfl.Vector;
import openfl.display.Application;
import openfl.display.BitmapData;
import openfl.display3D.Context3D;
import openfl.display3D.IndexBuffer3D;
import openfl.display3D.Program3D;
import openfl.display3D.VertexBuffer3D;
import openfl.display3D.textures.CubeTexture;
import openfl.display3D.textures.Texture;
import openfl.events.ErrorEvent;
import openfl.events.Event;
import openfl.utils.AGALMiniAssembler;

@:access(NativeStage3DWgpuResourcesProbe)
class NativeStage3DWgpuLossProbe
{
	static function main():Void
	{
		final app = new Application();
		final window = app.createWindow(cast {width: 64, height: 48, title: "Winit Stage3D device loss",
			storageRoot: Sys.args()[0], flightBackend: "winit"});
		final stage = window.stage;
		final layer = stage.stage3Ds[0];
		final windowSignals = @:privateAccess window.__sharedWindow;
		final order = new Array<String>();
		var context:Context3D = null;
		var vertices:VertexBuffer3D = null;
		var indices:IndexBuffer3D = null;
		var texture:Texture = null;
		var cube:CubeTexture = null;
		var program:Program3D = null;
		var forced = false;
		var frames = 0;
		var lostAt = 0;
		var finished = false;
		final bitmap = new BitmapData(2, 2, false, 0x204080);
		layer.addEventListener(ErrorEvent.ERROR, (event:ErrorEvent) -> throw event.text);
		layer.addEventListener(Event.CONTEXT3D_CREATE, _ -> {
			if (context != null || forced) throw "Stage3D recreated a context on the lost device.";
			context = layer.context3D;
			context.configureBackBuffer(32, 32, 0, true);
			vertices = context.createVertexBuffer(3, 4);
			vertices.uploadFromVector(Vector.ofArray([-1., -1., 0., 1., 3., -1., 0., 1., -1., 3., 0., 1.]), 0, 3);
			indices = context.createIndexBuffer(3);
			indices.uploadFromVector(Vector.ofArray([0, 1, 2]), 0, 3);
			texture = context.createTexture(2, 2, BGRA, false);
			texture.uploadFromBitmapData(bitmap);
			cube = context.createCubeTexture(4, COMPRESSED, false);
			cube.addEventListener(Event.TEXTURE_READY, _ -> throw "A lost context delivered TEXTURE_READY.");
			program = new AGALMiniAssembler().assemble2(context, 1, "mov op, va0\nmov v0, vc0", "tex oc, v0, fs0 <2d,nearest,mipnone>");
			context.setProgram(program);
			context.setTextureAt(0, texture);
			context.setVertexBufferAt(0, vertices);
			context.setProgramConstantsFromVector(VERTEX, 0, Vector.ofArray([0.5, 0.5, 0., 1.]));
			if (@:privateAccess context.__wgpu == null || @:privateAccess vertices.__wgpuBuffer == null
				|| @:privateAccess indices.__wgpuBuffer == null || @:privateAccess texture.__wgpuTexture == null
				|| @:privateAccess cube.__wgpuTexture == null || @:privateAccess program.__wgpuProgram == null)
				throw "An initial Winit Stage3D resource was missing.";
			context.clear();
			context.drawTriangles(indices);
			context.present();
			order.push("create");
		});
		windowSignals.update.subscribe(_ -> {
			if (forced || context == null || frames < 4) return;
			forced = true;
			context.clear();
			context.drawTriangles(indices);
			cube.uploadCompressedTextureFromByteArray(NativeStage3DWgpuResourcesProbe.cubeAtf(), 1, true);
			if (!@:privateAccess window.__desktopHost.forceContextLoss()) throw "Could not destroy the Winit GPU device.";
		});
		(cast window.onRenderContextLost : lime.app.Event<Void->Void>).add(() -> {
			if (order.join(",") != "create" || window.context != null || layer.context3D != null)
				throw "The Winit loss event was duplicated or dispatched before disposal.";
			if (!StringTools.endsWith(context.driverInfo, " (Disposed)") || @:privateAccess context.__wgpu != null
				|| @:privateAccess vertices.__wgpuBuffer != null || @:privateAccess indices.__wgpuBuffer != null
				|| @:privateAccess texture.__wgpuTexture != null || @:privateAccess cube.__wgpuTexture != null
				|| @:privateAccess program.__wgpuProgram != null)
				throw "A Winit Stage3D resource survived device loss.";
			texture.uploadFromBitmapData(bitmap);
			vertices.uploadFromVector(Vector.ofArray([0., 0., 0., 1.]), 0, 1);
			context.clear();
			context.drawTriangles(indices);
			context.present();
			order.push("lost");
			lostAt = frames;
			layer.requestContext3D();
			stage.invalidate();
		});
		(cast window.onRenderContextRestored : lime.app.Event<RenderContext->Void>).add(_ -> throw "Winit reported a replacement without a new device.");
		windowSignals.renderContextChanged.subscribe(value -> {
			if (value != null || order.join(",") != "create,lost") throw "Unexpected shared window context notification.";
			order.push("retired");
		});
		stage.addEventListener(Event.ENTER_FRAME, _ -> {
			frames++;
			if (forced && lostAt == 0) throw "An application frame ran on the destroyed Winit device.";
			if (lostAt == 0 || frames < lostAt + 4) return;
			if (order.join(",") != "create,lost,retired" || !(@:privateAccess stage.__invalidated))
				throw 'Unexpected Winit terminal state after $order.';
			finished = true;
			window.close();
		});
		final watchdog = Timer.delay(() -> throw 'No Winit loss completion after $frames frames and $order.', 5000);
		layer.requestContext3D();
		final status = app.exec();
		watchdog.stop();
		bitmap.dispose();
		if (status != 0 || !finished) throw "The Winit Stage3D loss probe did not finish.";
		Sys.println('PASS Winit Stage3D device loss ' + order.join(","));
	}
}
