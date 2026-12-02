import flight.HostSdl.beginGlRenderPass;
import flight.HostSdl.createGlRenderState;
import flight.HostSdl.createGlScreenRenderTarget;
import flight.HostSdl.createSdlHost;
import flight.HostSdl.createSdlHostOptions;
import flight.HostSdl.destroySdlHost;
import flight.HostSdl.endGlRenderPass;
import flight.HostSdl.explainSdlHostFailure;
import flight.HostSdl.freeSdlHostOptions;
import flight.HostSdl.makeSdlHostGlContextCurrent;
import flight.HostSdl.presentSdlHostGl;
import flight.HostSdl.readSdlHostGlPixels;
import haxe.io.Bytes;

class Stage3DSdlHostProbe {
	static function main():Void {
		var options = createSdlHostOptions("OpenFL SDL GL probe", 32, 32, true);
		var host = createSdlHost(options);
		freeSdlHostOptions(options);
		if (host == null) throw "Unable to create the Flight SDL GL host: " + explainSdlHostFailure();

		try {
			if (!makeSdlHostGlContextCurrent(host)) throw "Unable to select the Flight SDL GL context";
			var state = createGlRenderState(host, null);
			var target = createGlScreenRenderTarget(host, 32, 32);
			if (state == null || target == null) throw "Unable to create the Flight GL screen target";
			var pass = beginGlRenderPass(state, cast target, null);
			if (pass == null || !endGlRenderPass(state, pass)) throw "Flight could not complete the GL render pass";

			var pixels = Bytes.alloc(4);
			#if hl
			var pointer = pixels.getData().bytes;
			#else
			var pointer = cpp.Pointer.ofArray(pixels.getData()).raw;
			#end
			if (!readSdlHostGlPixels(host, 16, 16, 1, 1, cast pointer, pixels.length)) throw "Flight SDL GL readback failed";
			if (!presentSdlHostGl(host)) throw "Flight SDL GL present failed";
		} catch (error:Dynamic) {
			destroySdlHost(host);
			throw error;
		}
		destroySdlHost(host);
		Sys.println("PASS Flight SDL GL host, render pass, readback, and present");
	}
}
