import js.Browser;
import lime.graphics.WebGL2RenderContext;
import lime.graphics.opengl.GL;
import lime.graphics.opengl.GLQuery;
import lime.graphics.opengl.GLSampler;
import lime.graphics.opengl.GLSync;
import lime.graphics.opengl.GLTransformFeedback;
import lime.graphics.opengl.GLVertexArrayObject;

class LimeWebGLHandlesSmoke
{
	static function main():Void
	{
		#if harness_capture
		trace(harness.CaptureProvenance.requireReference());
		#end
		final canvas = Browser.document.createCanvasElement();
		final gl:WebGL2RenderContext = cast canvas.getContext("webgl2");
		check(gl != null, "A WebGL 2 context is required for this probe.");
		final query:GLQuery = gl.createQuery();
		gl.beginQuery(GL.ANY_SAMPLES_PASSED, query);
		check(gl.isQuery(query) && gl.getQuery(GL.ANY_SAMPLES_PASSED, GL.CURRENT_QUERY) == query, "The active query must retain its identity.");
		gl.endQuery(GL.ANY_SAMPLES_PASSED);
		gl.deleteQuery(query);

		final sampler:GLSampler = gl.createSampler();
		gl.samplerParameteri(sampler, GL.TEXTURE_MAG_FILTER, GL.NEAREST);
		gl.bindSampler(0, sampler);
		check(gl.isSampler(sampler) && gl.getSamplerParameter(sampler, GL.TEXTURE_MAG_FILTER) == GL.NEAREST, "The sampler must retain its filter.");
		gl.bindSampler(0, null);
		gl.deleteSampler(sampler);

		final feedback:GLTransformFeedback = gl.createTransformFeedback();
		gl.bindTransformFeedback(GL.TRANSFORM_FEEDBACK, feedback);
		check(gl.isTransformFeedback(feedback), "The feedback handle must belong to its context.");
		gl.bindTransformFeedback(GL.TRANSFORM_FEEDBACK, null);
		gl.deleteTransformFeedback(feedback);

		final vertexArray:GLVertexArrayObject = gl.createVertexArray();
		gl.bindVertexArray(vertexArray);
		check(gl.isVertexArray(vertexArray), "The vertex array must become valid on bind.");
		gl.bindVertexArray(null);
		gl.deleteVertexArray(vertexArray);

		final sync:GLSync = gl.fenceSync(GL.SYNC_GPU_COMMANDS_COMPLETE, 0);
		check(gl.isSync(sync) && gl.getSyncParameter(sync, GL.SYNC_CONDITION) == GL.SYNC_GPU_COMMANDS_COMPLETE, "The fence must retain its condition.");
		gl.deleteSync(sync);
		check(!gl.isQuery(query) && !gl.isSampler(sampler) && !gl.isTransformFeedback(feedback) && !gl.isVertexArray(vertexArray)
			&& !gl.isSync(sync) && gl.getError() == GL.NO_ERROR, "Deleted handles must expire.");
		Browser.document.body.textContent = "PASS Lime WebGL 2 typed handles";
	}

	private static function check(condition:Bool, message:String):Void
	{
		if (!condition) throw message;
	}
}
