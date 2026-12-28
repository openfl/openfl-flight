package openfl.display;

#if !flash
import openfl.display3D.Context3D;
#if openfl_flight_web
import openfl.display._internal.FlightWebOpenGLShaders;
#elseif openfl_flight_native_host
import openfl.display._internal.FlightDesktopOpenGLShaders;
#end
import openfl.geom.ColorTransform;
import openfl.geom.Matrix;
#if lime
import lime.graphics.WebGLRenderContext;
import lime.math.Matrix4;
import lime.utils.Float32Array;
#end

#if !openfl_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
@:allow(openfl.display)
@:allow(openfl.display3D)
class OpenGLRenderer extends DisplayObjectRenderer
{
	@SuppressWarnings("checkstyle:Dynamic")
	public var gl:#if lime WebGLRenderContext #else Dynamic #end;

	#if openfl_flight_web
	private var __webShaders:FlightWebOpenGLShaders;
	#elseif openfl_flight_native_host
	private var __desktopShaders:FlightDesktopOpenGLShaders;
	// The GL the desktop renderer draws through; gl is Lime's context over the same one, as stock's renderer holds
	private var __nativeGl:openfl.display3D._internal.NativeStage3DGL;
	#end
	@:noCompletion private var __context3D:Context3D;
	@:noCompletion private var __currentRenderTarget:BitmapData;
	@:noCompletion private var __currentShader:Shader;
	@:noCompletion private var __defaultRenderTarget:BitmapData;
	@:noCompletion private var __displayHeight:Int;
	@:noCompletion private var __displayWidth:Int;
	@:noCompletion private var __flipped:Bool;
	@:noCompletion private var __height:Int;
	@:noCompletion private var __offsetX:Int;
	@:noCompletion private var __offsetY:Int;
	@:noCompletion private var __upscaled:Bool;
	@:noCompletion private var __width:Int;

	@:noCompletion private function new(context:Context3D, defaultRenderTarget:BitmapData = null)
	{
		super();
		__context3D = context;
		__defaultRenderTarget = defaultRenderTarget;
		#if lime
		__type = OPENGL;
		#end
	}

	public function applyAlpha(alpha:Float):Void
	{
		#if openfl_flight_web
		if (__webShaders != null) __webShaders.setAlpha(alpha);
		#elseif openfl_flight_native_host
		if (__desktopShaders != null) __desktopShaders.setAlpha(alpha);
		#end
	}
	public function applyBitmapData(bitmapData:BitmapData, smooth:Bool, repeat:Bool = false):Void
	{
		#if openfl_flight_web
		if (__webShaders != null) __webShaders.setBitmap(bitmapData, smooth, repeat);
		#elseif openfl_flight_native_host
		if (__desktopShaders != null) __desktopShaders.setBitmap(bitmapData, smooth && __allowSmoothing, repeat);
		#end
	}
	public function applyColorTransform(colorTransform:ColorTransform):Void
	{
		#if openfl_flight_web
		if (__webShaders != null) __webShaders.setColorTransform(colorTransform);
		#elseif openfl_flight_native_host
		if (__desktopShaders != null) __desktopShaders.setColor(colorTransform);
		#end
	}
	public function applyHasColorTransform(enabled:Bool):Void
	{
		#if openfl_flight_web
		if (__webShaders != null) __webShaders.setHasColorTransform(enabled);
		#elseif openfl_flight_native_host
		if (__desktopShaders != null) __desktopShaders.setHasColor(enabled);
		#end
	}
	public function applyMatrix(matrix:Array<Float>):Void
	{
		#if openfl_flight_web
		if (__webShaders != null) __webShaders.setMatrix(matrix);
		#elseif openfl_flight_native_host
		if (__desktopShaders != null) __desktopShaders.setMatrix(matrix);
		#end
	}

	@SuppressWarnings("checkstyle:Dynamic")
	public function getMatrix(transform:Matrix):#if lime Matrix4 #else Dynamic #end
	{
		#if openfl_flight_web
		if (__webShaders != null) return __matrix4(__webShaders.getMatrix(transform));
		#elseif openfl_flight_native_host
		if (__desktopShaders != null) return __matrix4(__desktopShaders.getMatrix(transform));
		#end
		return null;
	}

	@SuppressWarnings("checkstyle:Dynamic")
	@:noCompletion private static function __matrix4(values:Array<Float>):#if lime Matrix4 #else Dynamic #end
	{
		#if lime
		return values == null ? null : new Matrix4(new Float32Array(values));
		#else
		return values;
		#end
	}

	public function setShader(shader:Shader):Void
	{
		__currentShader = shader;
		#if openfl_flight_web
		if (__webShaders != null) __webShaders.setShader(shader);
		#elseif openfl_flight_native_host
		if (__desktopShaders != null) __desktopShaders.setShader(shader);
		#end
	}

	public function setViewport():Void
	{
		#if openfl_flight_native_host
		if (__desktopShaders != null) __desktopShaders.setViewport();
		#end
	}
	public function updateShader():Void
	{
		#if openfl_flight_web
		if (__webShaders != null) __webShaders.update();
		#elseif openfl_flight_native_host
		if (__desktopShaders != null) __desktopShaders.update();
		#end
	}
	public function useAlphaArray():Void
	{
		#if openfl_flight_native_host
		if (__desktopShaders != null) __desktopShaders.useAlphaArray();
		#end
	}
	public function useColorTransformArray():Void
	{
		#if openfl_flight_native_host
		if (__desktopShaders != null) __desktopShaders.useColorArray();
		#end
	}

	@:noCompletion private function __cleanup():Void {}
	@:noCompletion private function __clearShader():Void
	{
		__currentShader = null;
	}
	@:noCompletion private function __copyShader(other:OpenGLRenderer):Void
	{
		__currentShader = other.__currentShader;
	}
	@:noCompletion private function __getMatrix(transform:Matrix, pixelSnapping:PixelSnapping):Array<Float>
	{
		return [transform.a, transform.b, 0, transform.c, transform.d, 0, transform.tx, transform.ty, 1];
	}
	@:noCompletion private function __initShader(shader:Shader):Shader return shader;
	@:noCompletion private function __initDisplayShader(shader:Shader):Shader return shader;
	@:noCompletion private function __initGraphicsShader(shader:Shader):Shader return shader;
	@:noCompletion private function __renderDrawable(object:IBitmapDrawable):Void {}
	@:noCompletion private function __renderDrawableMask(object:IBitmapDrawable):Void {}
	@:noCompletion private function __renderFilterPass(source:BitmapData, shader:Shader, smooth:Bool, clear:Bool = true):Void {}
	@:noCompletion private function __resumeClipAndMask(childRenderer:OpenGLRenderer):Void {}
	@:noCompletion private function __scissorRect(clipRect:openfl.geom.Rectangle = null):Void {}
	@:noCompletion private function __setRenderTarget(renderTarget:BitmapData):Void
	{
		__currentRenderTarget = renderTarget;
	}
	@:noCompletion private function __suspendClipAndMask():Void {}
}
#else
typedef OpenGLRenderer = Dynamic;
#end
