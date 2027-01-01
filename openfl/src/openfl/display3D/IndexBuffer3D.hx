package openfl.display3D;

#if !flash
import openfl.utils._internal.ArrayBufferView;
#if ((js && html5) || openfl_flight_native_host)
import openfl.display3D._internal.Stage3DGL;
import openfl.display3D._internal.Stage3DGL.GLBuffer;
import openfl.display3D._internal.Stage3DGL.UInt16Array;
#end
import openfl.Vector;
import openfl.utils.ByteArray;
#if (openfl_flight_native_host && openfl_flight_stage3d_wgpu_preview)
import openfl.display3D._internal.Stage3DWgpuBuffer;
#end

/** Stores triangle indices for a Context3D draw call. **/
#if !openfl_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
@:access(openfl.display3D.Context3D)
@:final class IndexBuffer3D
{
	@:noCompletion private var __context:Context3D;
	#if (openfl_flight_native_host && openfl_flight_stage3d_wgpu_preview)
	private var __wgpuBuffer:Stage3DWgpuBuffer;
	#end
	#if ((js && html5) || openfl_flight_native_host)
	@:noCompletion private var __id:GLBuffer;
	@:noCompletion private var __usage:Int;
	private var __vectorValues:UInt16Array;
	#end
	@:noCompletion private var __numIndices:Int;

	@:noCompletion private function new(context3D:Context3D, numIndices:Int, bufferUsage:Context3DBufferUsage)
	{
		__context = context3D;
		__numIndices = numIndices;
		#if (openfl_flight_native_host && openfl_flight_stage3d_wgpu_preview)
		if (__context.__wgpu != null)
		{
			__wgpuBuffer = new Stage3DWgpuBuffer(__context.__wgpu.frame, numIndices * 2.0, true, __context.__wgpu.flushCommands);
			__context.__ownResource(this, dispose);
			return;
		}
		#end
		#if ((js && html5) || openfl_flight_native_host)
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
		#if (openfl_flight_native_host && openfl_flight_stage3d_wgpu_preview)
		__wgpuBuffer?.close();
		__wgpuBuffer = null;
		#end
		#if ((js && html5) || openfl_flight_native_host)
		final buffer = __id;
		__id = null;
		__vectorValues = null;
		__context.__forgetResource(this);
		if (buffer != null && __context.gl != null) __context.__activeGL().deleteBuffer(buffer);
		#end
	}

	public function uploadFromByteArray(data:ByteArray, byteArrayOffset:Int, startOffset:Int, count:Int):Void
	{
		#if ((js && html5) || openfl_flight_native_host)
		if (__id == null #if (openfl_flight_native_host && openfl_flight_stage3d_wgpu_preview) && __wgpuBuffer == null #end) return;
		final offset = byteArrayOffset + startOffset * 2.0;
		Stage3DGL.checkBufferUploadRange(data, offset, count, 2);
		uploadFromTypedArray(Stage3DGL.indicesFromBytes(data, Std.int(offset), count));
		#end
	}

	public function uploadFromTypedArray(data:ArrayBufferView, byteLength:Int = -1):Void
	{
		#if (openfl_flight_native_host && openfl_flight_stage3d_wgpu_preview)
		if (__wgpuBuffer != null)
		{
			__wgpuBuffer.upload(data);
			return;
		}
		#end
		#if ((js && html5) || openfl_flight_native_host)
		var gl = __context.__activeGL();
		if (__id == null || gl == null || data == null) return;
		Stage3DGL.uploadBuffer(gl, gl.ELEMENT_ARRAY_BUFFER, gl.ELEMENT_ARRAY_BUFFER_BINDING, __id, data, __usage);
		#end
	}

	/**
		Store in the graphics subsystem vertex indices.

		@param	data	an array of vertex indices. Only the low 16 bits of each index
		value are used. The length of the array must be greater than or equal to count.
		@param	startOffset	The index in this IndexBuffer3D object of the first index to
		be loaded. A value for startOffset not equal to zero may be used to load a
		sub-region of the index data.
		@param	count	The number of indices in `data`.
		@throws	TypeError	kNullPointerError when `data` is `null`.
		@throws	RangeError	kBadInputSize when `count is less than 0 or greater than the
		length of `data`, or when `startOffset + count` is greater than `numIndices`
		given in `context3D.createIndexBuffer()`.
		@throws	Error	3768: The Stage3D API may not be used during background execution.
	**/
	public function uploadFromArray(data:Array<UInt>, startOffset:Int, count:Int):Void
	{
		if (data == null) return;
		uploadFromVector(Vector.ofArray(data), startOffset, count);
	}

	public function uploadFromVector(data:Vector<UInt>, startOffset:Int, count:Int):Void
	{
		#if ((js && html5) || openfl_flight_native_host)
		if (data == null || (__id == null #if (openfl_flight_native_host && openfl_flight_stage3d_wgpu_preview) && __wgpuBuffer == null #end))
			return;
		if (__vectorValues == null || __vectorValues.length < count) __vectorValues = new UInt16Array(count);
		for (i in 0...count) __vectorValues[i] = data[startOffset + i];
		// OpenFL uploads the whole reusable array, including its tail after a shorter upload.
		uploadFromTypedArray(__vectorValues);
		#end
	}
}
#else
typedef IndexBuffer3D = flash.display3D.IndexBuffer3D;
#end
