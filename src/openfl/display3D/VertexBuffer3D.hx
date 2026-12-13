package openfl.display3D;

#if !flash
import openfl.utils._internal.ArrayBufferView;
#if ((!lime_flight && lime) || (js && html5) || openfl_flight_native_host)
import openfl.display3D._internal.Stage3DGL;
import openfl.display3D._internal.Stage3DGL.GLBuffer;
import openfl.display3D._internal.Stage3DGL.Float32Array;
#end
import openfl.Vector;
import openfl.utils.ByteArray;
#if (openfl_flight_desktop_stage3d_wgpu_buffers && openfl_flight_stage3d_wgpu_preview)
import openfl.display3D._internal.Stage3DWgpuBuffer;
#end

/** Stores vertex attributes for a Context3D draw call. **/
#if !openfl_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
@:access(openfl.display3D.Context3D)
class VertexBuffer3D
{
	@:noCompletion private var __context:Context3D;
	#if (openfl_flight_desktop_stage3d_wgpu_buffers && openfl_flight_stage3d_wgpu_preview)
	private var __wgpuBuffer:Stage3DWgpuBuffer;
	#end
	#if ((!lime_flight && lime) || (js && html5) || openfl_flight_native_host)
	@:noCompletion private var __id:GLBuffer;
	@:noCompletion private var __usage:Int;
	private var __vectorValues:Float32Array;
	#end
	@:noCompletion private var __numVertices:Int;
	@:noCompletion private var __vertexSize:Int;

	@:noCompletion private function new(context3D:Context3D, numVertices:Int, dataPerVertex:Int, bufferUsage:String)
	{
		__context = context3D;
		__numVertices = numVertices;
		__vertexSize = dataPerVertex;
		#if (openfl_flight_desktop_stage3d_wgpu_buffers && openfl_flight_stage3d_wgpu_preview)
		if (__context.__wgpu != null)
		{
			__wgpuBuffer = new Stage3DWgpuBuffer(__context.__wgpu.frame, numVertices * 4.0 * dataPerVertex, false, __context.__wgpu.flushCommands);
			__context.__ownResource(this, dispose);
			return;
		}
		#end
		#if ((!lime_flight && lime) || (js && html5) || openfl_flight_native_host)
		var gl = __context.__activeGL();
		if (gl != null)
		{
			__id = gl.createBuffer();
			__usage = bufferUsage == Context3DBufferUsage.DYNAMIC_DRAW ? gl.DYNAMIC_DRAW : gl.STATIC_DRAW;
			if (__id != null) __context.__ownResource(this, dispose);
		}
		#end
	}

	public function dispose():Void
	{
		#if (openfl_flight_desktop_stage3d_wgpu_buffers && openfl_flight_stage3d_wgpu_preview)
		__wgpuBuffer?.close();
		__wgpuBuffer = null;
		#end
		#if ((!lime_flight && lime) || (js && html5) || openfl_flight_native_host)
		final buffer = __id;
		__id = null;
		__vectorValues = null;
		__context.__forgetResource(this);
		if (buffer != null && __context.gl != null) __context.__activeGL().deleteBuffer(buffer);
		#end
	}

	public function uploadFromByteArray(data:ByteArray, byteArrayOffset:Int, startVertex:Int, numVertices:Int):Void
	{
		#if ((!lime_flight && lime) || (js && html5) || openfl_flight_native_host)
		if (__id == null #if (openfl_flight_desktop_stage3d_wgpu_buffers && openfl_flight_stage3d_wgpu_preview) && __wgpuBuffer == null #end) return;
		final offset = byteArrayOffset + startVertex * 4.0 * __vertexSize;
		final count = numVertices * (__vertexSize : Float);
		Stage3DGL.checkBufferUploadRange(data, offset, count, 4);
		uploadFromTypedArray(Stage3DGL.floatsFromBytes(data, Std.int(offset), Std.int(count)));
		#end
	}

	public function uploadFromTypedArray(data:ArrayBufferView, byteLength:Int = -1):Void
	{
		#if (openfl_flight_desktop_stage3d_wgpu_buffers && openfl_flight_stage3d_wgpu_preview)
		if (__wgpuBuffer != null)
		{
			__wgpuBuffer.upload(data);
			return;
		}
		#end
		#if ((!lime_flight && lime) || (js && html5) || openfl_flight_native_host)
		var gl = __context.__activeGL();
		if (__id == null || gl == null || data == null) return;
		Stage3DGL.uploadBuffer(gl, gl.ARRAY_BUFFER, gl.ARRAY_BUFFER_BINDING, __id, data, __usage);
		#end
	}

	public function uploadFromVector(data:Vector<Float>, startVertex:Int, numVertices:Int):Void
	{
		#if ((!lime_flight && lime) || (js && html5) || openfl_flight_native_host)
		if (data == null || (__id == null #if (openfl_flight_desktop_stage3d_wgpu_buffers && openfl_flight_stage3d_wgpu_preview) && __wgpuBuffer == null #end))
			return;
		var first = startVertex * __vertexSize;
		var length = numVertices * __vertexSize;
		if (__vectorValues == null || __vectorValues.length < length) __vectorValues = new Float32Array(length);
		for (i in 0...length) __vectorValues[i] = data[first + i];
		// OpenFL uploads the whole reusable array, including its tail after a shorter upload.
		uploadFromTypedArray(__vectorValues);
		#end
	}
}
#else
typedef VertexBuffer3D = flash.display3D.VertexBuffer3D;
#end
