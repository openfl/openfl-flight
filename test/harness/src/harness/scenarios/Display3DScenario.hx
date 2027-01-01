package harness.scenarios;

import openfl.Lib;
import openfl.display.Stage;
import openfl.display.Stage3D;
import openfl.display3D.Context3D;
import openfl.display3D.Context3DBlendFactor;
import openfl.display3D.Context3DBufferUsage;
import openfl.display3D.Context3DClearMask;
import openfl.display3D.Context3DCompareMode;
import openfl.display3D.Context3DMipFilter;
import openfl.display3D.Context3DProfile;
import openfl.display3D.Context3DProgramFormat;
import openfl.display3D.Context3DProgramType;
import openfl.display3D.Context3DRenderMode;
import openfl.display3D.Context3DStencilAction;
import openfl.display3D.Context3DTextureFilter;
import openfl.display3D.Context3DTextureFormat;
import openfl.display3D.Context3DTriangleFace;
import openfl.display3D.Context3DVertexBufferFormat;
import openfl.display3D.Context3DWrapMode;
import openfl.display3D.IndexBuffer3D;
import openfl.display3D.Program3D;
import openfl.display3D.VertexBuffer3D;
import openfl.display3D.textures.CubeTexture;
import openfl.display3D.textures.RectangleTexture;
import openfl.display3D.textures.Texture;
import openfl.display3D.textures.VideoTexture;
import openfl.events.ErrorEvent;
import openfl.events.Event;
#if harness_capture
import lime.graphics.RenderContextType;
#end

@:access(openfl.display.Stage3D)
@:access(openfl.display3D.Context3D)
class Display3DScenario {
	public static function runEagerSlots():Dynamic {
		final stage = createStage(320, 240);
		final count = #if mobile 2 #else 4 #end;
		var distinct = true;
		var defaults = true;
		for (index in 0...stage.stage3Ds.length) {
			final layer = stage.stage3Ds[index];
			for (earlier in 0...index) {
				if (stage.stage3Ds[earlier] == layer) distinct = false;
			}
			if (layer.context3D != null || !layer.visible || layer.x != 0 || layer.y != 0) defaults = false;
		}
		return {
			countMatchesTarget: stage.stage3Ds.length == count,
			distinct: distinct,
			defaults: defaults
		};
	}

	public static function run():Dynamic {
		var result:Dynamic = null;
		build(function(value) result = value);
		return result;
	}

	// A browser cannot pump Stage3D's context request synchronously: the same steps, continuing when its events arrive
	public static function runAsync(done:Dynamic->Void, fail:Dynamic->Void):Void {
		#if (js && !nodejs)
		asyncFail = fail;
		build(done);
		#else
		var result:Dynamic = null;
		try {
			result = run();
		} catch (error:Dynamic) {
			fail(error);
			return;
		}
		done(result);
		#end
	}

	#if (js && !nodejs)
	private static var asyncFail:Dynamic->Void;
	#end

	private static function build(then:Dynamic->Void):Void {
		var stage = createStage(320, 240);
		if (Lib.current != null && Lib.current.parent == stage) stage.removeChild(Lib.current);
		var first = stage.stage3Ds[0];
		var second = stage.stage3Ds[1];
		var defaults = captureStage3D(first);
		first.x = 12.5;
		first.y = -3.25;
		first.visible = false;
		captureAcquisition(stage, stage.stage3Ds[2], function(acquisition:Dynamic):Void {
		var context = createContext(stage);
		var contextDefaults = captureContext(context);
		#if harness_capture
		Reflect.setField(context, "__enableErrorChecking", true);
		Reflect.setField(context, "backBufferWidth", 96);
		Reflect.setField(context, "backBufferHeight", 48);
		#else
		context.enableErrorChecking = true;
		context.configureBackBuffer(96, 48, 2, false, true, true);
		#end
		var resources = captureResources(context);
		final driverInfo = context.driverInfo;
		context.dispose(false);
		context.dispose(false);

		then({
			stage3D: {
				count: stage.stage3Ds.length,
				distinct: first != second,
				defaults: defaults,
				values: captureStage3D(first)
			},
			context: {
				supportsVideoTexture: Context3D.supportsVideoTexture,
				defaults: contextDefaults,
				configured: captureContext(context),
				resources: resources,
				disposed: {
					driverInfoDisposed: context.driverInfo == driverInfo + " (Disposed) (Disposed)",
					stageReleased: context.__stage == null,
					stage3DReleased: context.__stage3D == null
				}
			},
			acquisition: acquisition,
			clearMask: {
				all: Context3DClearMask.ALL,
				color: Context3DClearMask.COLOR,
				depth: Context3DClearMask.DEPTH,
				stencil: Context3DClearMask.STENCIL
			},
			constants: {
				blendFactor: [
					Std.string(Context3DBlendFactor.DESTINATION_ALPHA),
					Std.string(Context3DBlendFactor.DESTINATION_COLOR),
					Std.string(Context3DBlendFactor.ONE),
					Std.string(Context3DBlendFactor.ONE_MINUS_DESTINATION_ALPHA),
					Std.string(Context3DBlendFactor.ONE_MINUS_DESTINATION_COLOR),
					Std.string(Context3DBlendFactor.ONE_MINUS_SOURCE_ALPHA),
					Std.string(Context3DBlendFactor.ONE_MINUS_SOURCE_COLOR),
					Std.string(Context3DBlendFactor.SOURCE_ALPHA),
					Std.string(Context3DBlendFactor.SOURCE_COLOR),
					Std.string(Context3DBlendFactor.ZERO)
				],
				bufferUsage: [Std.string(Context3DBufferUsage.DYNAMIC_DRAW), Std.string(Context3DBufferUsage.STATIC_DRAW)],
				compareMode: [
					Std.string(Context3DCompareMode.ALWAYS),
					Std.string(Context3DCompareMode.EQUAL),
					Std.string(Context3DCompareMode.GREATER),
					Std.string(Context3DCompareMode.GREATER_EQUAL),
					Std.string(Context3DCompareMode.LESS),
					Std.string(Context3DCompareMode.LESS_EQUAL),
					Std.string(Context3DCompareMode.NEVER),
					Std.string(Context3DCompareMode.NOT_EQUAL)
				],
				mipFilter: [Std.string(Context3DMipFilter.MIPLINEAR), Std.string(Context3DMipFilter.MIPNEAREST), Std.string(Context3DMipFilter.MIPNONE)],
				profile: [
					Std.string(Context3DProfile.BASELINE),
					Std.string(Context3DProfile.BASELINE_CONSTRAINED),
					Std.string(Context3DProfile.BASELINE_EXTENDED),
					Std.string(Context3DProfile.STANDARD),
					Std.string(Context3DProfile.STANDARD_CONSTRAINED),
					Std.string(Context3DProfile.STANDARD_EXTENDED)
				],
				programFormat: [Std.string(Context3DProgramFormat.AGAL), Std.string(Context3DProgramFormat.GLSL)],
				programType: [Std.string(Context3DProgramType.FRAGMENT), Std.string(Context3DProgramType.VERTEX)],
				renderMode: [Std.string(Context3DRenderMode.AUTO), Std.string(Context3DRenderMode.SOFTWARE)],
				stencilAction: [
					Std.string(Context3DStencilAction.DECREMENT_SATURATE),
					Std.string(Context3DStencilAction.DECREMENT_WRAP),
					Std.string(Context3DStencilAction.INCREMENT_SATURATE),
					Std.string(Context3DStencilAction.INCREMENT_WRAP),
					Std.string(Context3DStencilAction.INVERT),
					Std.string(Context3DStencilAction.KEEP),
					Std.string(Context3DStencilAction.SET),
					Std.string(Context3DStencilAction.ZERO)
				],
				textureFilter: [
					Std.string(Context3DTextureFilter.ANISOTROPIC16X),
					Std.string(Context3DTextureFilter.ANISOTROPIC2X),
					Std.string(Context3DTextureFilter.ANISOTROPIC4X),
					Std.string(Context3DTextureFilter.ANISOTROPIC8X),
					Std.string(Context3DTextureFilter.LINEAR),
					Std.string(Context3DTextureFilter.NEAREST)
				],
				textureFormat: [
					Std.string(Context3DTextureFormat.BGR_PACKED),
					Std.string(Context3DTextureFormat.BGRA),
					Std.string(Context3DTextureFormat.BGRA_PACKED),
					Std.string(Context3DTextureFormat.COMPRESSED),
					Std.string(Context3DTextureFormat.COMPRESSED_ALPHA),
					Std.string(Context3DTextureFormat.RGBA_HALF_FLOAT)
				],
				triangleFace: [
					Std.string(Context3DTriangleFace.BACK),
					Std.string(Context3DTriangleFace.FRONT),
					Std.string(Context3DTriangleFace.FRONT_AND_BACK),
					Std.string(Context3DTriangleFace.NONE)
				],
				vertexBufferFormat: [
					Std.string(Context3DVertexBufferFormat.BYTES_4),
					Std.string(Context3DVertexBufferFormat.FLOAT_1),
					Std.string(Context3DVertexBufferFormat.FLOAT_2),
					Std.string(Context3DVertexBufferFormat.FLOAT_3),
					Std.string(Context3DVertexBufferFormat.FLOAT_4)
				],
				wrapMode: [
					Std.string(Context3DWrapMode.CLAMP),
					Std.string(Context3DWrapMode.CLAMP_U_REPEAT_V),
					Std.string(Context3DWrapMode.REPEAT),
					Std.string(Context3DWrapMode.REPEAT_U_CLAMP_V)
				]
			}
		});
		});
	}

	private static function captureAcquisition(stage:Stage, stage3D:Stage3D, then:Dynamic->Void):Void {
		var events:Array<String> = [];
		stage3D.addEventListener(Event.CONTEXT3D_CREATE, function(_) events.push(Event.CONTEXT3D_CREATE));
		stage3D.addEventListener(ErrorEvent.ERROR, function(event:ErrorEvent) events.push('${event.type}:${event.text}'));

		#if harness_capture
		var renderer:Dynamic = Type.createEmptyInstance(openfl.display.CairoRenderer);
		Reflect.setField(renderer, "__type", RenderContextType.CAIRO);
		Reflect.setField(stage, "__renderer", renderer);
		#end
		stage3D.requestContext3D(Context3DRenderMode.AUTO, Context3DProfile.STANDARD);
		pumpUntil(function() return events.length == 1, function():Void {
		var firstRequest = {
			contextIsNull: stage3D.context3D == null,
			events: events.copy()
		};
		stage3D.requestContext3DMatchingProfiles(new openfl.Vector<Context3DProfile>([
			Context3DProfile.STANDARD_EXTENDED,
			Context3DProfile.BASELINE
		]));
		pumpUntil(function() return events.length == 2, function():Void {
		then({
			firstRequest: firstRequest,
			matchingProfiles: {
				contextIsNull: stage3D.context3D == null,
				events: events
			}
		});
		});
		});
	}

	private static function pumpUntil(done:Void->Bool, then:Void->Void):Void {
		var deadline = haxe.Timer.stamp() + 1;
		#if (js && !nodejs)
		function poll():Void {
			if (done()) {
				then();
			} else if (haxe.Timer.stamp() >= deadline) {
				asyncFail("Stage3D request timed out");
			} else {
				haxe.Timer.delay(poll, 2);
			}
		}
		poll();
		#else
		while (!done()) {
			if (haxe.Timer.stamp() >= deadline) throw "Stage3D request timed out";
			Sys.sleep(0.002);
			#if target.threaded
			sys.thread.Thread.current().events.progress();
			#end
			@:privateAccess haxe.MainLoop.tick();
		}
		then();
		#end
	}

	private static function captureContext(context:Context3D):Dynamic {
		return {
			backBufferHeight: context.backBufferHeight,
			backBufferWidth: context.backBufferWidth,
			driverInfoIsOpenGL: context.driverInfo != null && StringTools.startsWith(context.driverInfo, "OpenGL"),
			enableErrorChecking: context.enableErrorChecking,
			maxBackBufferHeight: context.maxBackBufferHeight,
			maxBackBufferWidth: context.maxBackBufferWidth,
			profile: Std.string(context.profile),
			totalGPUMemory: context.totalGPUMemory
		};
	}

	private static function captureResources(context:Context3D):Dynamic {
		var program:Program3D;
		var glslProgram:Program3D;
		var indexBuffer:IndexBuffer3D;
		var vertexBuffer:VertexBuffer3D;
		var texture:Texture;
		var cubeTexture:CubeTexture;
		var rectangleTexture:RectangleTexture;
		var videoTexture:VideoTexture;
		var videoTextureError:String = null;
		try context.createVideoTexture() catch (error:Dynamic) videoTextureError = Std.string(error);
		#if harness_capture
		// OpenFL's public factories require a live GL context. Construct typed shells
		// in capture mode so the headless oracle can still record public reads.
		program = Type.createEmptyInstance(Program3D);
		Reflect.setField(program, "__format", Context3DProgramFormat.AGAL);
		glslProgram = Type.createEmptyInstance(Program3D);
		Reflect.setField(glslProgram, "__format", Context3DProgramFormat.GLSL);
		Reflect.setField(glslProgram, "__glslAttribNames", []);
		Reflect.setField(glslProgram, "__glslUniformNames", []);
		indexBuffer = Type.createEmptyInstance(IndexBuffer3D);
		vertexBuffer = Type.createEmptyInstance(VertexBuffer3D);
		texture = Type.createEmptyInstance(Texture);
		cubeTexture = Type.createEmptyInstance(CubeTexture);
		rectangleTexture = Type.createEmptyInstance(RectangleTexture);
		videoTexture = Type.createEmptyInstance(VideoTexture);
		Reflect.setField(videoTexture, "videoHeight", 0);
		Reflect.setField(videoTexture, "videoWidth", 0);
		#else
		program = context.createProgram();
		glslProgram = context.createProgram(Context3DProgramFormat.GLSL);
		indexBuffer = context.createIndexBuffer(6, Context3DBufferUsage.DYNAMIC_DRAW);
		vertexBuffer = context.createVertexBuffer(4, 5, Context3DBufferUsage.STATIC_DRAW);
		texture = context.createTexture(8, 4, Context3DTextureFormat.BGRA, false, 1);
		cubeTexture = context.createCubeTexture(4, Context3DTextureFormat.BGRA, false, 0);
		rectangleTexture = context.createRectangleTexture(7, 3, Context3DTextureFormat.BGRA, false);
		videoTexture = Type.createEmptyInstance(VideoTexture);
		Reflect.setField(videoTexture, "videoHeight", 0);
		Reflect.setField(videoTexture, "videoWidth", 0);
		#end
		var nullUploadsSucceed = true;
		try
		{
			texture.uploadFromBitmapData(null);
			cubeTexture.uploadFromBitmapData(null, 0);
			rectangleTexture.uploadFromBitmapData(null);
		}
		catch (_:Dynamic) nullUploadsSucceed = false;

		return {
			program: {
				agalAttribute: program.getAttributeIndex("va3"),
				agalInvalidAttribute: program.getAttributeIndex("vaX"),
				agalFragmentConstant: program.getConstantIndex("fc7"),
				agalInvalidConstant: program.getConstantIndex("fcX"),
				agalVertexConstant: program.getConstantIndex("vc2"),
				glslMissingAttribute: glslProgram.getAttributeIndex("position"),
				glslMissingConstant: glslProgram.getConstantIndex("projection"),
				isProgram3D: Std.isOfType(program, Program3D)
			},
			buffers: {
				indexIsIndexBuffer3D: Std.isOfType(indexBuffer, IndexBuffer3D),
				vertexIsVertexBuffer3D: Std.isOfType(vertexBuffer, VertexBuffer3D)
			},
			textures: {
				cubeIsCubeTexture: Std.isOfType(cubeTexture, CubeTexture),
				rectangleIsRectangleTexture: Std.isOfType(rectangleTexture, RectangleTexture),
				textureIsTexture: Std.isOfType(texture, Texture),
				nullUploadsSucceed: nullUploadsSucceed,
				videoCreationError: videoTextureError,
				videoHeight: videoTexture.videoHeight,
				videoIsVideoTexture: Std.isOfType(videoTexture, VideoTexture),
				videoWidth: videoTexture.videoWidth
			}
		};
	}

	private static function createContext(stage:Stage):Context3D {
		#if harness_capture
		// The reference constructor dereferences a live WebGL context. Its public
		// defaults are initialized explicitly for this headless compatibility probe.
		var context:Context3D = Type.createEmptyInstance(Context3D);
		Reflect.setField(context, "backBufferHeight", 0);
		Reflect.setField(context, "backBufferWidth", 0);
		Reflect.setField(context, "driverInfo", "OpenGL (fixture)");
		Reflect.setField(context, "__enableErrorChecking", false);
		Reflect.setField(context, "maxBackBufferHeight", 0);
		Reflect.setField(context, "maxBackBufferWidth", 0);
		Reflect.setField(context, "profile", Context3DProfile.STANDARD);
		// OpenFL 9.6.0 counts the context's resources from zero (Context3D.__memoryUsage)
		Reflect.setField(context, "__memoryUsage", 0.0);
		return context;
		#else
		return Type.createInstance(Context3D, [stage, null, null]);
		#end
	}

	private static function captureStage3D(stage3D:Stage3D):Dynamic {
		var renderData = stage3D.__renderTransform.rawData;
		return {
			contextIsNull: stage3D.context3D == null,
			height: stage3D.__height,
			renderTransform: [for (value in renderData) value],
			visible: stage3D.visible,
			width: stage3D.__width,
			x: stage3D.x,
			y: stage3D.y
		};
	}

	private static function createStage(width:Int, height:Int):Stage {
		var window = ScenarioWindow.create(width, height, 1);
		return new Stage(window, 0);
	}
}
