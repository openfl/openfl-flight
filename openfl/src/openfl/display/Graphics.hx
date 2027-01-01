package openfl.display;

#if !flash
#if (js && flight_esm && flight >= "0.6.0")
import flight.esm.Geometry as FlightGeometry;
import flight.esm.Interaction as FlightInteraction;
import flight.esm.Node as FlightNode;
import flight.esm.Path as FlightPath;
import flight.esm.Scene2D as FlightScene2D;
import flight.esm.Shape as FlightShape;
import flight.esm.shape.Contract as FlightShapeCommands;
import flight.esm.Texture as FlightTexture;
import flight.esm.types.path.Types.Path as FlightPathData;
import flight.esm.types.shape.Types.Shape as FlightShapeData;
import flight.esm.types.texture_contract.Types.Texture2D as FlightTextureData;
#if openfl_flight_web
import flight.esm.Clip as FlightClip;
import openfl.display._internal.FlightWebCanvasCommands;
import openfl.display._internal.FlightWebGraphicsShaders;
import openfl.display._internal.FlightWebScale9Paint;
#end
#elseif openfl_flight_native_host
import openfl.display._internal.FlightBlendGroups;
import openfl.display._internal.FlightDesktopDisplayNodes as FlightNode;
import openfl.display._internal.FlightDesktopGraphics as FlightShape;
import openfl.display._internal.FlightDesktopNodeOwner;
#end
#if !openfl_flight_native_host
import haxe.ds.ObjectMap;
#end
import openfl.Vector;
import openfl.errors.ArgumentError;
#if (openfl_flight_web || openfl_flight_native_host)
import openfl.display._internal.DisplayNode;
import openfl.display3D.Context3DTextureFilter;
import openfl.display3D.Context3DWrapMode;
#end
import openfl.display._internal.DrawCommandBuffer;
import openfl.display._internal.DrawCommandBuffer.DrawCommandRecord;
import openfl.display._internal.ShaderBuffer;
import openfl.geom.Matrix;
import openfl.geom.Rectangle;

#if openfl_flight_native_host
private typedef FlightShapeData = openfl.display._internal.DisplayNode;

private typedef NativeSegmentBounds =
{
	var owner:FlightDesktopNodeOwner;
	var revision:Int;
	var bounds:Rectangle;
}
#end

#if !openfl_flight_native_host
private typedef GraphicsBitmapPaint =
{
	var bitmapData:BitmapData;
	var matrix:Matrix;
	var repeat:Bool;
	var smooth:Bool;
}
#end

/**
	Records the OpenFL vector drawing API. Command tessellation and rendering
	are Flight integration points.
**/
#if !openfl_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
@:access(openfl.display.DisplayObject)
@:access(openfl.display.BitmapData)
@:access(openfl.display.GraphicsPath)
@:access(openfl.display.Shader)
@:access(openfl.geom.Matrix)
@:final class Graphics
{
	#if !openfl_flight_native_host
	@:noCompletion private var __bitmapPaints:ObjectMap<{}, GraphicsBitmapPaint>;
	@:noCompletion private var __flightPath:FlightPathData;
	private var __pendingBoundsMove:Bool = true;
	private var __triangleBounds:Rectangle;
	#else
	private var __shapeOwners:Array<FlightDesktopNodeOwner>;
	private var __shapeBlendModes:Array<BlendMode>;
	private var __segmentRootOwner:FlightDesktopNodeOwner;
	// Segment nodes kept from the last clear for the next drawing: HaxeFlixel clears and redraws one segment per shader
	// batch every frame, and making the nodes again cost more than drawing them
	private var __spareShapeOwners:Array<FlightDesktopNodeOwner>;
	// Each segment's local bounds, with and without strokes, as of its content revision (see __getNativeShapeBounds)
	private var __nativeFillBounds:Array<NativeSegmentBounds> = [];
	private var __nativeStrokeBounds:Array<NativeSegmentBounds> = [];
	private var __spareSegmentRootOwner:FlightDesktopNodeOwner;
	private var __scale9Owner:FlightDesktopNodeOwner;
	private var __desktopShader(get, set):Shader;
	private var __desktopShaderValue:Shader;
	private var __desktopShaderMatrix:Matrix;
	// A shader fill that ended defers its segment split: a next shader fill needs a segment of its own anyway, so the
	// split's empty segment is skipped then, and anything else that touches the shape makes the split first
	private var __shaderSplitPending:Bool = false;
	#end
	@:noCompletion private var __dirty:Bool;
	@:noCompletion private var __owner:DisplayObject;
	@:noCompletion private var __positionX:Float;
	@:noCompletion private var __positionY:Float;
	@:noCompletion private var __fillActive:Bool;
	#if openfl_flight_native_host
	// Reading the current shape (or __desktopShader) first makes the segment split a shader fill deferred
	@:noCompletion @:unreflective private var __flightShape(get, set):FlightShapeData;
	@:noCompletion @:unreflective private var __flightShapeNode:FlightShapeData;
	#else
	@:noCompletion @:unreflective private var __flightShape:FlightShapeData;
	#end
	#if (openfl_flight_web || openfl_flight_native_host)
	@:unreflective private var __segmentRoot:DisplayNode;
	@:unreflective private var __scale9Root:DisplayNode;
	@:unreflective private var __scale9Source:DisplayNode;
	private var __drawnScale9Grid:Rectangle;
	private var __drawnScale9X:Float;
	private var __drawnScale9Y:Float;
	private var __scale9Dirty:Bool = true;
	private var __hasBitmapStroke:Bool = false;
	private var __bitmapStrokeOriginDirty:Bool = false;
	#end
	#if openfl_flight_web
	private var __shapeSegments:Array<FlightShapeData>;
	#end
	#if (openfl_flight_web || openfl_flight_native_host)
	private var __renderRevision:Int = 0;
	#end
	@:noCompletion private var __softwareDirty:Bool = true;
	@:noCompletion private var __hardwareDirty:Bool = true;
	@:noCompletion private var __strokeBounds:Rectangle;
	@:noCompletion private var __commands:DrawCommandBuffer;
	@:noCompletion private var __records(get, never):Array<DrawCommandRecord>;
	@:noCompletion private var __strokePadding:Float;
	// The last lineStyle, which a gradient stroke takes its width and settings from, as in Flash. Null without a line.
	@:noCompletion private var __lineThickness:Null<Float>;
	@:noCompletion private var __lineHinting:Bool;
	@:noCompletion private var __lineScale:LineScaleMode;
	@:noCompletion private var __lineCaps:CapsStyle;
	@:noCompletion private var __lineJoints:JointStyle;
	@:noCompletion private var __lineMiter:Float;
	@:noCompletion private var __transformDirty:Bool;
	@:noCompletion private var __visible:Bool;

	@:noCompletion private function new(owner:DisplayObject)
	{
		__owner = owner;
		__positionX = 0;
		__positionY = 0;
		__fillActive = false;
		__dirty = true;
		__transformDirty = true;
		// -1 until a stroke is set; a stroke whose padding rounds to 0 still bounds by its geometry.
		__strokePadding = -1;
		__commands = new DrawCommandBuffer();
		#if (js && html5)
		__commands.moveTo(0, 0);
		#end
		#if !openfl_flight_native_host
		__bitmapPaints = new ObjectMap();
		FlightShape.registerDefaultShapeBoundsCommands();
		#if openfl_flight_web
		FlightShapeCommands.registerShapeBoundsCommand({key: "drawTriangles", fillBounds: FlightWebCanvasCommands.triangleBounds, strokeBounds: null});
		FlightShapeCommands.registerScale9ShapeCommand("drawTriangles", FlightShapeCommands.mapScale9ShapeDrawTriangles);
		FlightWebScale9Paint.register();
		FlightInteraction.registerShapeDrawTrianglesHitTest();
		#end
		FlightInteraction.registerDefaultHitTests();
		FlightInteraction.registerShapeHitTest();
		__flightPath = FlightPath.createPath();
		#end
		__flightShape = FlightShape.createShape();
		#if openfl_flight_native_host
		__shapeOwners = [FlightDesktopNodeOwner.adopt(__flightShape)];
		__shapeBlendModes = [BlendMode.NORMAL];
		#elseif openfl_flight_web
		__shapeSegments = [__flightShape];
		FlightWebGraphicsShaders.setShapeOwner(__flightShape, this);
		#end
		FlightNode.addNodeChildAt(owner.__flightNode, __flightShape, 0);
	}

	public function beginBitmapFill(bitmap:BitmapData, matrix:Matrix = null, repeat:Bool = true, smooth:Bool = false):Void
	{
		var storedMatrix = matrix == null ? null : matrix.clone();
		__commands.beginBitmapFill(bitmap, storedMatrix, repeat, smooth);
		__visible = true;
		#if openfl_flight_native_host
		if (bitmap == null || bitmap.__flightBitmap == null) return;
		__finishShaderFill();
		__fillActive = true;
		FlightShape.bitmapPaint(__flightShape, bitmap.__flightBitmap, matrix, repeat, smooth, false);
		#else
		var texture = __createBitmapTexture(bitmap, matrix, repeat, smooth);
		if (texture == null) return;
		__closeFlightPath();
		__fillActive = true;
		var paint = __bitmapPaints.get(cast texture);
		#if openfl_flight_web
		__splitShape(false);
		FlightWebGraphicsShaders.attachBitmap(__flightShape, paint.bitmapData, cast texture, paint.matrix);
		#end
		FlightShape.appendShapeBeginTextureFill(__flightShape, texture, cast paint.matrix);
		#end
	}

	public function beginFill(color:Int = 0, alpha:Float = 1):Void
	{
		__commands.beginFill(color & 0xFFFFFF, alpha);
		#if (openfl_flight_web || openfl_flight_native_host)
		__finishShaderFill();
		#end
		if (alpha > 0) __visible = true;
		__closeFlightPath();
		__fillActive = true;
		FlightShape.appendShapeBeginFill(__flightShape, __colorAlphaToFlight(color, alpha));
	}

	public function beginGradientFill(type:GradientType, colors:Array<Int>, alphas:Array<Float>, ratios:Array<Int>, matrix:Matrix = null,
			spreadMethod:SpreadMethod = SpreadMethod.PAD, interpolationMethod:InterpolationMethod = InterpolationMethod.RGB,
			focalPointRatio:Float = 0):Void
	{
		if (colors == null || colors.length == 0) return;
		if (alphas == null) alphas = [for (_ in colors) 1.0];
		if (ratios == null)
		{
			ratios = [];
			for (i in 0...colors.length) ratios.push(colors.length == 1 ? 0 : Math.ceil(i / (colors.length - 1) * 255));
		}
		if (alphas.length < colors.length || ratios.length < colors.length) return;
		__commands.beginGradientFill(type, colors, alphas, ratios, matrix, spreadMethod, interpolationMethod, focalPointRatio);
		final end = __gradientEnd(ratios, colors.length);
		if (end < colors.length)
		{
			colors = colors.slice(0, end);
			alphas = alphas.slice(0, end);
			ratios = ratios.slice(0, end);
		}
		#if js
		// A radial gradient whose matrix has no area is its end color everywhere, as AIR draws it. The browser and
		// Flight draw nothing for it
		if (type == GradientType.RADIAL && matrix != null && matrix.a * matrix.d - matrix.b * matrix.c == 0)
		{
			final last = colors.length - 1;
			colors = [colors[last], colors[last]];
			alphas = [alphas[last], alphas[last]];
			ratios = [0, 255];
			matrix = new Matrix();
			focalPointRatio = 0;
		}
		#end
		#if (openfl_flight_web || openfl_flight_native_host)
		__finishShaderFill();
		#end
		for (alpha in alphas) if (alpha > 0)
		{
			__visible = true;
			break;
		}
		__closeFlightPath();
		__fillActive = true;
		#if (js && flight_esm && flight >= "0.6.0")
		FlightShape.appendShapeBeginGradientFill(__flightShape, cast (type : String), __gradientColorsToFlight(colors, alphas), __colorsToFloat(ratios),
			cast __flightGradientMatrix(type, matrix, spreadMethod), cast (spreadMethod : String), cast (interpolationMethod : String), focalPointRatio);
		#else
		FlightShape.appendShapeBeginGradientFill(__flightShape, cast type, __gradientColorsToFlight(colors, alphas), __colorsToFloat(ratios), cast matrix,
			cast spreadMethod, cast interpolationMethod, focalPointRatio);
		#end
	}

	#if (js && flight_esm && flight >= "0.6.0")
	// Flight's canvas replay draws a linear gradient between two points, so its bands are square to the
	// gradient axis. Flash maps each point through the inverse matrix, so a skewed matrix tilts the bands.
	// Only the first row of the inverse places a point in a linear gradient: an orthogonal matrix with the
	// same origin and that row gives every point the same place, and Flight draws it exactly. Only a padded
	// gradient is drawn between two points: Flight tiles a repeating or reflecting one inside the gradient
	// box, which the whole matrix places, and draws a skewed one correctly already.
	@:noCompletion private static function __flightGradientMatrix(type:GradientType, matrix:Matrix, spreadMethod:SpreadMethod):Matrix
	{
		if (matrix == null || type != GradientType.LINEAR || (spreadMethod != null && spreadMethod != SpreadMethod.PAD)) return matrix;
		final determinant = matrix.a * matrix.d - matrix.b * matrix.c;
		if (determinant == 0 || matrix.a * matrix.c + matrix.b * matrix.d == 0) return matrix;
		final gx = matrix.d / determinant;
		final gy = -matrix.c / determinant;
		final squared = gx * gx + gy * gy;
		final a = gx / squared;
		final b = gy / squared;
		return new Matrix(a, b, -b, a, matrix.tx, matrix.ty);
	}
	#end

	public function beginShaderFill(shader:Shader, matrix:Matrix = null):Void
	{
		if (shader == null) return;
		__commands.beginShaderFill(new ShaderBuffer(shader, matrix));
		#if openfl_flight_web
		if (shader.glFragmentSource == null) return;
		__closeFlightPath();
		__splitShape(false);
		FlightWebGraphicsShaders.attach(__flightShape, shader, matrix);
		final input = shader.__inputBitmapData[0];
		final bitmap = input == null ? null : input.input;
		final fallback:Dynamic = if (bitmap == null) null else if (!bitmap.readable) true else
			__createBitmapTexture(bitmap, null, input.wrap != Context3DWrapMode.CLAMP, input.filter != Context3DTextureFilter.NEAREST);
		// The extra argument is the software paint used by the scale9 copy.
		final commands = __flightShape.data.commands;
		final fill = commands.length;
		FlightShape.appendShapeBeginFill(__flightShape, __colorAlphaToFlight(0xFFFFFF, 1));
		commands[fill + 1] = 2;
		commands.push(fallback);
		__fillActive = true;
		__visible = true;
		__invalidate();
		#elseif openfl_flight_native_host
		if (shader.glFragmentSource == null || FlightShape.shaderPaint == null) return;
		// HaxeFlixel begins a shader fill per quad batch: two segments per fill made the draw cost several times stock's
		__shaderSplitPending = false;
		if (__desktopShader == null) __splitDesktopShape(false); else __finishShaderFill();
		__desktopShader = shader;
		__desktopShaderMatrix = matrix == null ? null : matrix.clone();
		FlightShape.shaderPaint(__shapeOwners[__shapeOwners.length - 1], __desktopShader, __desktopShaderMatrix);
		final input = shader.__inputBitmapData[0];
		final bitmap = input == null ? null : input.input;
		FlightShape.appendShapeShaderFill(__flightShape, __colorToFlight(0xFFFFFF), bitmap,
			input != null && input.wrap != Context3DWrapMode.CLAMP, input != null && input.filter != Context3DTextureFilter.NEAREST);
		__fillActive = true;
		__visible = true;
		__invalidate();
		#end
	}

	public function clear():Void
	{
		__positionX = 0;
		__positionY = 0;
		__fillActive = false;
		__commands.clear();
		#if (js && html5)
		__commands.moveTo(0, 0);
		#end
		__visible = false;
		__strokeBounds = null;
		// -1 until a stroke is set; a stroke whose padding rounds to 0 still bounds by its geometry.
		__strokePadding = -1;
		__lineThickness = null;
		#if !openfl_flight_native_host
		__flightPath = FlightPath.createPath();
		__pendingBoundsMove = true;
		__bitmapPaints = new ObjectMap();
		__triangleBounds = null;
		#end
		#if (openfl_flight_web || openfl_flight_native_host)
		__resetShapeSegments();
		__hasBitmapStroke = false;
		#end
		FlightShape.clearShapeCommands(__flightShape);
		__dirty = true;
		__transformDirty = true;
		__invalidate();
	}

	public function copyFrom(sourceGraphics:Graphics):Void
	{
		if (sourceGraphics == null || sourceGraphics == this) return;
		__lineThickness = sourceGraphics.__lineThickness;
		__lineHinting = sourceGraphics.__lineHinting;
		__lineScale = sourceGraphics.__lineScale;
		__lineCaps = sourceGraphics.__lineCaps;
		__lineJoints = sourceGraphics.__lineJoints;
		__lineMiter = sourceGraphics.__lineMiter;
		#if (js && flight_esm && flight >= "0.6.0")
		FlightPath.copyPath(__flightPath, sourceGraphics.__flightPath);
		#elseif !openfl_flight_native_host
		FlightPath.copyPath(sourceGraphics.__flightPath, __flightPath);
		#end
		#if !openfl_flight_native_host
		__pendingBoundsMove = sourceGraphics.__pendingBoundsMove;
		__triangleBounds = sourceGraphics.__triangleBounds == null ? null : sourceGraphics.__triangleBounds.clone();
		#end
		#if openfl_flight_web
		__resetShapeSegments();
		for (index in 0...sourceGraphics.__shapeSegments.length)
		{
			final source = sourceGraphics.__shapeSegments[index];
			if (index > 0) __addShapeSegment();
			__flightShape.blendMode = source.blendMode;
			FlightNode.invalidateNodeAppearance(__flightShape);
			FlightShape.copyShapeCommands(__flightShape, source);
			FlightWebGraphicsShaders.copy(source, __flightShape);
		}
		#elseif openfl_flight_native_host
		if (sourceGraphics.__shaderSplitPending) sourceGraphics.__splitPendingShaderFill();
		__resetShapeSegments();
		for (index in 0...sourceGraphics.__shapeOwners.length)
		{
			final source = sourceGraphics.__shapeOwners[index].node;
			if (index > 0) __addShapeSegment();
			final mode = source.node2dBlendMode;
			__flightShape.setNode2dBlendMode(mode < 0 ? 4 : mode, mode >= 0);
			FlightShape.copyShapeCommands(__flightShape, source);
			if (FlightShape.copyShaderPaint != null) FlightShape.copyShaderPaint(sourceGraphics.__shapeOwners[index], __shapeOwners[index]);
		}
		__shapeBlendModes = sourceGraphics.__shapeBlendModes.copy();
		__desktopShader = sourceGraphics.__desktopShader;
		__desktopShaderMatrix = sourceGraphics.__desktopShaderMatrix == null ? null : sourceGraphics.__desktopShaderMatrix.clone();
		#else
		FlightShape.copyShapeCommands(__flightShape, sourceGraphics.__flightShape);
		#end
		#if !openfl_flight_native_host
		__bitmapPaints = new ObjectMap();
		for (texture in sourceGraphics.__bitmapPaints.keys())
		{
			var paint = sourceGraphics.__bitmapPaints.get(texture);
			__bitmapPaints.set(texture, {
				bitmapData: paint.bitmapData,
				matrix: paint.matrix == null ? null : paint.matrix.clone(),
				repeat: paint.repeat,
				smooth: paint.smooth
			});
		}
		#end
		__positionX = sourceGraphics.__positionX;
		__positionY = sourceGraphics.__positionY;
		__fillActive = sourceGraphics.__fillActive;
		__commands = sourceGraphics.__commands.copy();
		#if (openfl_flight_web || openfl_flight_native_host)
		__hasBitmapStroke = sourceGraphics.__hasBitmapStroke;
		#end
		__visible = sourceGraphics.__visible;
		__dirty = true;
		__transformDirty = true;
		__strokeBounds = sourceGraphics.__strokeBounds == null ? null : sourceGraphics.__strokeBounds.clone();
		__strokePadding = sourceGraphics.__strokePadding;
		__invalidate();
	}

	public function cubicCurveTo(controlX1:Float, controlY1:Float, controlX2:Float, controlY2:Float, anchorX:Float, anchorY:Float):Void
	{
		__commands.cubicCurveTo(controlX1, controlY1, controlX2, controlY2, anchorX, anchorY);
		__expandCubicStrokeBounds(controlX1, controlY1, controlX2, controlY2, anchorX, anchorY);
		#if !openfl_flight_native_host
		__appendBoundsMove();
		FlightPath.appendPathCubicCurveTo(__flightPath, controlX1, controlY1, controlX2, controlY2, anchorX, anchorY);
		#end
		__positionX = anchorX;
		__positionY = anchorY;
		FlightShape.appendShapeCubicCurveTo(__flightShape, controlX1, controlY1, controlX2, controlY2, anchorX, anchorY);
		__invalidate();
	}

	public function curveTo(controlX:Float, controlY:Float, anchorX:Float, anchorY:Float):Void
	{
		__commands.curveTo(controlX, controlY, anchorX, anchorY);
		__appendPathCurveTo(controlX, controlY, anchorX, anchorY);
		__positionX = anchorX;
		__positionY = anchorY;
		#if (openfl_flight_native_host || (js && flight_esm && flight >= "0.6.0"))
		FlightShape.appendShapeQuadraticCurveTo(__flightShape, controlX, controlY, anchorX, anchorY);
		#else
		FlightShape.appendShapeCurveTo(__flightShape, controlX, controlY, anchorX, anchorY);
		#end
		__invalidate();
	}

	public function drawCircle(x:Float, y:Float, radius:Float):Void
	{
		if (radius <= 0) return;
		__commands.drawCircle(x, y, radius);
		__expandRectStrokeBounds(x - radius, y - radius, radius * 2, radius * 2);
		#if !openfl_flight_native_host
		FlightPath.appendPathCircle(__flightPath, x, y, radius);
		__pendingBoundsMove = true;
		#end
		#if (openfl_flight_native_host || openfl_flight_web)
		// A circle can acquire different horizontal and vertical radii when sliced.
		FlightShape.appendShapeEllipse(__flightShape, x, y, radius, radius);
		#else
		FlightShape.appendShapeCircle(__flightShape, x, y, radius);
		#end
		__invalidate();
	}

	public function drawEllipse(x:Float, y:Float, width:Float, height:Float):Void
	{
		if (width <= 0 || height <= 0) return;
		__commands.drawEllipse(x, y, width, height);
		__expandRectStrokeBounds(x, y, width, height);
		#if !openfl_flight_native_host
		FlightPath.appendPathEllipse(__flightPath, x + width / 2, y + height / 2, width / 2, height / 2);
		__pendingBoundsMove = true;
		#end
		#if (openfl_flight_native_host || (js && flight_esm && flight >= "0.6.0"))
		FlightShape.appendShapeEllipse(__flightShape, x + width / 2, y + height / 2, width / 2, height / 2);
		#else
		FlightShape.appendShapeEllipse(__flightShape, x, y, width, height);
		#end
		__invalidate();
	}

	public function drawGraphicsData(graphicsData:Vector<IGraphicsData>):Void
	{
		if (graphicsData == null) return;
		for (item in graphicsData)
		{
			if ((item is GraphicsSolidFill))
			{
				var fill:GraphicsSolidFill = cast item;
				beginFill(fill.color, fill.alpha);
			}
			else if ((item is GraphicsGradientFill))
			{
				var fill:GraphicsGradientFill = cast item;
				beginGradientFill(fill.type, fill.colors, fill.alphas, fill.ratios, fill.matrix, fill.spreadMethod, fill.interpolationMethod,
					fill.focalPointRatio);
			}
			else if ((item is GraphicsBitmapFill))
			{
				var fill:GraphicsBitmapFill = cast item;
				beginBitmapFill(fill.bitmapData, fill.matrix, fill.repeat, fill.smooth);
			}
			else if ((item is GraphicsShaderFill))
			{
				final fill:GraphicsShaderFill = cast item;
				beginShaderFill(fill.shader, fill.matrix);
			}
			else if ((item is GraphicsStroke))
			{
				var stroke:GraphicsStroke = cast item;
				var thickness:Null<Float> = Math.isNaN(stroke.thickness) ? null : stroke.thickness;
				if (stroke.fill == null) lineStyle();
				else if ((stroke.fill is GraphicsSolidFill))
				{
					var fill:GraphicsSolidFill = cast stroke.fill;
					lineStyle(thickness, fill.color, fill.alpha, stroke.pixelHinting, stroke.scaleMode, stroke.caps, stroke.joints, stroke.miterLimit);
				}
				else if ((stroke.fill is GraphicsBitmapFill))
				{
					final fill:GraphicsBitmapFill = cast stroke.fill;
					lineStyle(thickness, 0, 1, stroke.pixelHinting, stroke.scaleMode, stroke.caps, stroke.joints, stroke.miterLimit);
					lineBitmapStyle(fill.bitmapData, fill.matrix, fill.repeat, fill.smooth);
				}
				else if ((stroke.fill is GraphicsGradientFill))
				{
					final fill:GraphicsGradientFill = cast stroke.fill;
					lineStyle(thickness, 0, 1, stroke.pixelHinting, stroke.scaleMode, stroke.caps, stroke.joints, stroke.miterLimit);
					lineGradientStyle(fill.type, fill.colors, fill.alphas, fill.ratios, fill.matrix, fill.spreadMethod, fill.interpolationMethod,
						fill.focalPointRatio);
				}
			}
			else if ((item is GraphicsPath))
			{
				var path:GraphicsPath = cast item;
				drawPath(path.commands, path.data, path.winding);
			}
			else if ((item is GraphicsTrianglePath))
			{
				var path:GraphicsTrianglePath = cast item;
				drawTriangles(path.vertices, path.indices, path.uvtData, path.culling);
			}
			else if ((item is GraphicsQuadPath))
			{
				var path:GraphicsQuadPath = cast item;
				drawQuads(path.rects, path.indices, path.transforms);
			}
			else if ((item is GraphicsEndFill))
			{
				endFill();
			}
		}
	}

	public function drawPath(commands:Vector<Int>, data:Vector<Float>, winding:GraphicsPathWinding = GraphicsPathWinding.EVEN_ODD):Void
	{
		if (commands == null || data == null) return;
		if (winding == GraphicsPathWinding.NON_ZERO) __commands.windingNonZero();
		var dataIndex = 0;
		for (command in commands)
		{
				switch (command)
				{
					case GraphicsPathCommand.MOVE_TO:
						__movePen(data[dataIndex], data[dataIndex + 1]);
					dataIndex += 2;
					case GraphicsPathCommand.LINE_TO:
						__commands.lineTo(data[dataIndex], data[dataIndex + 1]);
						__trackLineTo(data[dataIndex], data[dataIndex + 1]);
					dataIndex += 2;
					case GraphicsPathCommand.CURVE_TO:
						__commands.curveTo(data[dataIndex], data[dataIndex + 1], data[dataIndex + 2], data[dataIndex + 3]);
						__appendPathCurveTo(data[dataIndex], data[dataIndex + 1], data[dataIndex + 2], data[dataIndex + 3]);
						__positionX = data[dataIndex + 2];
						__positionY = data[dataIndex + 3];
					dataIndex += 4;
					case GraphicsPathCommand.CUBIC_CURVE_TO:
						__commands.cubicCurveTo(data[dataIndex], data[dataIndex + 1], data[dataIndex + 2], data[dataIndex + 3], data[dataIndex + 4], data[dataIndex + 5]);
						__expandCubicStrokeBounds(data[dataIndex], data[dataIndex + 1], data[dataIndex + 2], data[dataIndex + 3], data[dataIndex + 4],
							data[dataIndex + 5]);
					#if !openfl_flight_native_host
						__appendBoundsMove();
					FlightPath.appendPathCubicCurveTo(__flightPath, data[dataIndex], data[dataIndex + 1], data[dataIndex + 2], data[dataIndex + 3],
						data[dataIndex + 4], data[dataIndex + 5]);
					#end
						__positionX = data[dataIndex + 4];
						__positionY = data[dataIndex + 5];
					dataIndex += 6;
					case GraphicsPathCommand.WIDE_MOVE_TO:
						__movePen(data[dataIndex + 2], data[dataIndex + 3]);
					dataIndex += 4;
					case GraphicsPathCommand.WIDE_LINE_TO:
						__commands.lineTo(data[dataIndex + 2], data[dataIndex + 3]);
						__trackLineTo(data[dataIndex + 2], data[dataIndex + 3]);
					dataIndex += 4;
				default:
			}
		}
		FlightShape.appendShapePath(__flightShape, __intVectorToArray(commands), __vectorToArray(data), cast winding);
		__invalidate();
	}

	public function drawQuads(rects:Vector<Float>, indices:Vector<Int> = null, transforms:Vector<Float> = null):Void
	{
		if (rects == null) return;
		__commands.drawQuads(rects, indices, transforms);
		__visible = true;
		var hasIndices = indices != null;
		var length = hasIndices ? indices.length : Math.floor(rects.length / 4);
		if (length == 0) return;
		var transformABCD = transforms != null && transforms.length >= length * 4;
		var transformXY = transforms != null && (transforms.length >= length * 6 || (!transformABCD && transforms.length >= length * 2));

		#if openfl_flight_web
		final texturedQuads = FlightWebGraphicsShaders.isShaderShape(__flightShape);
		final shaderQuads = FlightWebGraphicsShaders.isCustomShaderShape(__flightShape);
		if (texturedQuads) __splitShape(true);
		#elseif openfl_flight_native_host
		final shaderQuads = __desktopShader != null;
		#else
		final shaderQuads = false;
		#end
		for (i in 0...length)
		{
			var rectIndex = (hasIndices ? indices[i] : i) * 4;
			if (rectIndex < 0 || rectIndex + 3 >= rects.length) continue;
			var width = rects[rectIndex + 2];
			var height = rects[rectIndex + 3];
			if (width <= 0 || height <= 0) continue;

			var a = 1.0;
			var b = 0.0;
			var c = 0.0;
			var d = 1.0;
			var tx = 0.0;
			var ty = 0.0;
			if (transformABCD)
			{
				var transformIndex = i * (transformXY ? 6 : 4);
				a = transforms[transformIndex];
				b = transforms[transformIndex + 1];
				c = transforms[transformIndex + 2];
				d = transforms[transformIndex + 3];
				if (transformXY)
				{
					tx = transforms[transformIndex + 4];
					ty = transforms[transformIndex + 5];
				}
			}
			else if (transformXY)
			{
				var transformIndex = i * 2;
				tx = transforms[transformIndex];
				ty = transforms[transformIndex + 1];
			}
			if (!transformXY)
			{
				// Without x and y transforms a quad sits at its rectangle's own x and y, as OpenFL draws it (and, since
				// 9.6.0, bounds it)
				tx = rects[rectIndex];
				ty = rects[rectIndex + 1];
			}

			var points = [tx, ty, a * width + tx, b * width + ty, a * width + c * height + tx, b * width + d * height + ty,
				c * height + tx, d * height + ty];
			#if openfl_flight_web
			if (texturedQuads)
				FlightWebGraphicsShaders.appendQuad(__flightShape, i, length, rects[rectIndex], rects[rectIndex + 1], width, height, a, b, c, d, tx, ty);
			#end
			#if !openfl_flight_native_host
			FlightPath.appendPathMoveTo(__flightPath, points[0], points[1]);
			for (point in 1...4)
				FlightPath.appendPathLineTo(__flightPath, points[point * 2], points[point * 2 + 1]);
			FlightPath.appendPathLineTo(__flightPath, points[0], points[1]);
			FlightPath.appendPathClose(__flightPath);
			__pendingBoundsMove = true;
			#end
			if (shaderQuads)
			{
				#if (openfl_flight_web || openfl_flight_native_host)
				final sx = rects[rectIndex];
				final sy = rects[rectIndex + 1];
				final atlasQuad = [sx, sy, width, height, a, b, c, d, transformXY ? tx : sx, transformXY ? ty : sy, __positionX, __positionY];
				points.push(points[0]);
				points.push(points[1]);
				#if openfl_flight_web
				final commands = __flightShape.data.commands;
				final index = commands.length;
				FlightShape.appendShapePath(__flightShape, [1., 2., 2., 2., 2.], points, cast "evenOdd");
				commands[index + 1] = 4;
				commands.push(atlasQuad);
				#else
				atlasQuad.push(i);
				FlightShape.appendShapeShaderQuad(__flightShape, points, atlasQuad);
				#end
				#end
			}
			else
			{
				FlightShape.appendShapeMoveTo(__flightShape, points[0], points[1]);
				for (point in 1...4)
					FlightShape.appendShapeLineTo(__flightShape, points[point * 2], points[point * 2 + 1]);
				FlightShape.appendShapeLineTo(__flightShape, points[0], points[1]);
			}
		}
		#if openfl_flight_web
		if (texturedQuads) __splitShape(true);
		#end
		__invalidate();
	}

	public function drawRect(x:Float, y:Float, width:Float, height:Float):Void
	{
		if (width == 0 && height == 0) return;
		__commands.drawRect(x, y, width, height);
		__expandRectStrokeBounds(x, y, width, height);
		#if !openfl_flight_native_host
		FlightPath.appendPathRectangle(__flightPath, x, y, width, height);
		__pendingBoundsMove = true;
		#end
		FlightShape.appendShapeRectangle(__flightShape, x, y, width, height);
		__invalidate();
	}

	public function drawRoundRect(x:Float, y:Float, width:Float, height:Float, ellipseWidth:Float, ellipseHeight:Null<Float> = null):Void
	{
		if (width == 0 && height == 0) return;
		__commands.drawRoundRect(x, y, width, height, ellipseWidth, ellipseHeight == null ? ellipseWidth : ellipseHeight);
		__expandRectStrokeBounds(x, y, width, height);
		#if (openfl_flight_native_host || (js && flight_esm && flight >= "0.6.0"))
		#if !openfl_flight_native_host
		FlightPath.appendPathRoundedRectangle(__flightPath, x, y, width, height, ellipseWidth / 2);
		__pendingBoundsMove = true;
		#end
		__appendRoundedRectangle(x, y, width, height, ellipseWidth, ellipseHeight == null ? ellipseWidth : ellipseHeight);
		#else
		FlightPath.appendPathRoundRectangle(__flightPath, x, y, width, height, ellipseWidth / 2);
		__pendingBoundsMove = true;
		FlightShape.appendShapeRoundRectangle(__flightShape, x, y, width, height, ellipseWidth, ellipseHeight == null ? ellipseWidth : ellipseHeight);
		#end
		__invalidate();
	}

	public function drawRoundRectComplex(x:Float, y:Float, width:Float, height:Float, topLeftRadius:Float, topRightRadius:Float,
			bottomLeftRadius:Float, bottomRightRadius:Float):Void
	{
		if (width <= 0 || height <= 0) return;
		final right = x + width;
		final bottom = y + height;
		final maximumRadius = (width < height ? width : height) * 2;
		topLeftRadius = topLeftRadius < maximumRadius ? topLeftRadius : maximumRadius;
		topRightRadius = topRightRadius < maximumRadius ? topRightRadius : maximumRadius;
		bottomLeftRadius = bottomLeftRadius < maximumRadius ? bottomLeftRadius : maximumRadius;
		bottomRightRadius = bottomRightRadius < maximumRadius ? bottomRightRadius : maximumRadius;
		// OpenFL describes each corner with two quadratic segments. Recording
		// those segments also leaves the pen at the end of the returned path.
		final previousStrokeBounds = __strokeBounds;
		__strokeBounds = null;
		final anchor = 1 - Math.sin(Math.PI / 4);
		final control = 1 - Math.tan(Math.PI / 8);
		moveTo(right, bottom - bottomRightRadius);
		curveTo(right, bottom - control * bottomRightRadius, right - anchor * bottomRightRadius, bottom - anchor * bottomRightRadius);
		curveTo(right - control * bottomRightRadius, bottom, right - bottomRightRadius, bottom);
		lineTo(x + bottomLeftRadius, bottom);
		curveTo(x + control * bottomLeftRadius, bottom, x + anchor * bottomLeftRadius, bottom - anchor * bottomLeftRadius);
		curveTo(x, bottom - control * bottomLeftRadius, x, bottom - bottomLeftRadius);
		lineTo(x, y + topLeftRadius);
		curveTo(x, y + control * topLeftRadius, x + anchor * topLeftRadius, y + anchor * topLeftRadius);
		curveTo(x + control * topLeftRadius, y, x + topLeftRadius, y);
		lineTo(right - topRightRadius, y);
		curveTo(right - control * topRightRadius, y, right - anchor * topRightRadius, y + anchor * topRightRadius);
		curveTo(right, y + control * topRightRadius, right, y + topRightRadius);
		lineTo(right, bottom - bottomRightRadius);
		__strokeBounds = previousStrokeBounds;
		__expandRectStrokeBounds(x, y, width, height);
	}

	private inline function __closeFlightPath():Void
	{
		#if !openfl_flight_native_host
		if (__fillActive) FlightPath.appendPathClose(__flightPath);
		#end
	}

	@:noCompletion private inline function __appendPathCurveTo(controlX:Float, controlY:Float, x:Float, y:Float):Void
	{
		if (__strokePadding >= 0)
		{
			final curveX = __quadraticExtremum(__positionX, controlX, x);
			final curveY = __quadraticExtremum(__positionY, controlY, y);
			final left = Math.min(Math.min(__positionX, x), curveX);
			final top = Math.min(Math.min(__positionY, y), curveY);
			final right = Math.max(Math.max(__positionX, x), curveX);
			final bottom = Math.max(Math.max(__positionY, y), curveY);
			__expandStrokeBounds(left - __strokePadding, top - __strokePadding);
			__expandStrokeBounds(right + __strokePadding, bottom + __strokePadding);
		}
		#if !openfl_flight_native_host
		__appendBoundsMove();
		#end
		#if (js && flight_esm && flight >= "0.6.0")
		FlightPath.appendPathQuadraticCurveTo(__flightPath, controlX, controlY, x, y);
		#elseif !openfl_flight_native_host
		FlightPath.appendPathCurveTo(__flightPath, controlX, controlY, x, y);
		#end
	}

	#if (openfl_flight_native_host || (js && flight_esm && flight >= "0.6.0"))
	@:noCompletion private function __appendRoundedRectangle(x:Float, y:Float, width:Float, height:Float, ellipseWidth:Float, ellipseHeight:Float):Void
	{
		var left = Math.min(x, x + width);
		var top = Math.min(y, y + height);
		var right = Math.max(x, x + width);
		var bottom = Math.max(y, y + height);
		var rx = Math.min(Math.abs(width), Math.max(0, ellipseWidth)) / 2;
		var ry = Math.min(Math.abs(height), Math.max(0, ellipseHeight)) / 2;
		if (rx == ry)
		{
			FlightShape.appendShapeRoundedRectangle(__flightShape, left, top, right - left, bottom - top, rx);
			return;
		}
		FlightShape.appendShapeMoveTo(__flightShape, left + rx, top);
		FlightShape.appendShapeLineTo(__flightShape, right - rx, top);
		FlightShape.appendShapeEllipticalArcTo(__flightShape, rx, ry, 0, false, true, right, top + ry);
		FlightShape.appendShapeLineTo(__flightShape, right, bottom - ry);
		FlightShape.appendShapeEllipticalArcTo(__flightShape, rx, ry, 0, false, true, right - rx, bottom);
		FlightShape.appendShapeLineTo(__flightShape, left + rx, bottom);
		FlightShape.appendShapeEllipticalArcTo(__flightShape, rx, ry, 0, false, true, left, bottom - ry);
		FlightShape.appendShapeLineTo(__flightShape, left, top + ry);
		FlightShape.appendShapeEllipticalArcTo(__flightShape, rx, ry, 0, false, true, left + rx, top);
	}
	#end

	public function drawTriangles(vertices:Vector<Float>, indices:Vector<Int> = null, uvtData:Vector<Float> = null,
			culling:TriangleCulling = TriangleCulling.NONE):Void
	{
		if (vertices == null || vertices.length == 0) return;
		final count = vertices.length >> 1;
		if (indices == null && count % 3 != 0) throw new ArgumentError("Not enough vertices to close a triangle.");
		if (culling == null) culling = TriangleCulling.NONE;
		__commands.drawTriangles(vertices, indices, uvtData, culling);
		__visible = true;
		#if !openfl_flight_native_host
		var minX = Math.POSITIVE_INFINITY;
		var minY = Math.POSITIVE_INFINITY;
		var maxX = Math.NEGATIVE_INFINITY;
		var maxY = Math.NEGATIVE_INFINITY;
		for (index in 0...count)
		{
			final x = vertices[2 * index];
			final y = vertices[2 * index + 1];
			if (!Math.isFinite(x) || !Math.isFinite(y)) continue;
			minX = Math.min(minX, x);
			minY = Math.min(minY, y);
			maxX = Math.max(maxX, x);
			maxY = Math.max(maxY, y);
		}
		if (minX <= maxX && minY <= maxY)
		{
			final bounds = new Rectangle(minX, minY, maxX - minX, maxY - minY);
			__triangleBounds = __triangleBounds == null ? bounds : __triangleBounds.union(bounds);
		}
		#end
		final positions = __vectorToArray(vertices);
		final faces = __intVectorToArray(indices);
		final textureCoordinates = __vectorToArray(uvtData);
		#if openfl_flight_web
		final triangles = FlightWebGraphicsShaders.createTriangles(__flightShape, positions, faces, textureCoordinates, culling);
		if (triangles != null) __splitShape(true);
		#elseif openfl_flight_native_host
		final triangleFill = textureCoordinates == null ? __desktopTriangleFill() : null;
		if (triangleFill != null) __splitDesktopShape(true);
		#end
		FlightShape.appendShapeDrawTriangles(__flightShape, positions, faces, textureCoordinates,
			#if (js && flight_esm && flight >= "0.6.0") cast (culling : String) #else cast culling #end
			#if openfl_flight_native_host , triangleFill #end);
		#if openfl_flight_web
		if (triangles != null)
		{
			FlightWebGraphicsShaders.attachTriangles(__flightShape, triangles);
			__splitShape(true);
		}
		#elseif openfl_flight_native_host
		if (triangleFill != null) __splitDesktopShape(true);
		#end
		__invalidate();
	}

	public function endFill():Void
	{
		__commands.endFill();
		__closeFlightPath();
		__fillActive = false;
		FlightShape.appendShapeEndFill(__flightShape);
		#if openfl_flight_native_host
		if (__desktopShaderValue != null)
		{
			__desktopShaderValue = null;
			__desktopShaderMatrix = null;
			__shaderSplitPending = true;
			return;
		}
		#end
		#if (openfl_flight_web || openfl_flight_native_host)
		__finishShaderFill();
		#end
	}

	public function lineBitmapStyle(bitmap:BitmapData, matrix:Matrix = null, repeat:Bool = true, smooth:Bool = false):Void
	{
		__commands.lineBitmapStyle(bitmap, matrix == null ? null : matrix.clone(), repeat, smooth);
		#if openfl_flight_native_host
		if (bitmap == null || bitmap.__flightBitmap == null) return;
		FlightShape.bitmapPaint(__flightShape, bitmap.__flightBitmap, matrix, repeat, smooth, true);
		#else
		var texture = __createBitmapTexture(bitmap, matrix, repeat, smooth);
		if (texture == null) return;
		var paint = __bitmapPaints.get(cast texture);
		#if openfl_flight_web
		final commands = __flightShape.data.commands;
		final index = commands.length;
		#end
		FlightShape.appendShapeLineTextureStyle(__flightShape, texture, cast paint.matrix);
		#if openfl_flight_web
		// The drawing origin can change when commands are appended after this style.
		commands[index + 1] = 3;
		commands.push(null);
		#end
		#end
		#if (openfl_flight_web || openfl_flight_native_host)
		__hasBitmapStroke = true;
		__bitmapStrokeOriginDirty = true;
		#end
	}

	public function lineGradientStyle(type:GradientType, colors:Array<Int>, alphas:Array<Float>, ratios:Array<Int>, matrix:Matrix = null,
			spreadMethod:SpreadMethod = SpreadMethod.PAD, interpolationMethod:InterpolationMethod = InterpolationMethod.RGB,
			focalPointRatio:Float = 0):Void
	{
		if (colors == null || colors.length == 0) return;
		if (alphas == null) alphas = [for (_ in colors) 1.0];
		if (ratios == null)
		{
			ratios = [];
			for (i in 0...colors.length) ratios.push(colors.length == 1 ? 0 : Math.ceil(i / (colors.length - 1) * 255));
		}
		if (alphas.length < colors.length || ratios.length < colors.length) return;
		__commands.lineGradientStyle(type, colors, alphas, ratios, matrix, spreadMethod, interpolationMethod, focalPointRatio);
		final end = __gradientEnd(ratios, colors.length);
		if (end < colors.length)
		{
			colors = colors.slice(0, end);
			alphas = alphas.slice(0, end);
			ratios = ratios.slice(0, end);
		}
		// Flight's gradient stroke carries its own width and settings, which Flash takes from the last lineStyle;
		// without one there is no line to paint.
		if (__lineThickness == null) return;
		#if (js && flight_esm && flight >= "0.6.0")
		FlightShape.appendShapeLineGradientStyle(__flightShape, __lineThickness, cast (type : String), __gradientColorsToFlight(colors, alphas),
			__colorsToFloat(ratios), cast __flightGradientMatrix(type, matrix, spreadMethod), cast (spreadMethod : String),
			cast (interpolationMethod : String), focalPointRatio, __flightLineOptions());
		#else
		FlightShape.appendShapeLineGradientStyle(__flightShape, __lineThickness, cast type, __gradientColorsToFlight(colors, alphas), __colorsToFloat(ratios),
			cast matrix, cast spreadMethod, cast interpolationMethod, focalPointRatio, __lineHinting, __lineScale, __lineCaps, __lineJoints, __lineMiter);
		#end
	}

	public function lineStyle(thickness:Null<Float> = null, color:Int = 0, alpha:Float = 1, pixelHinting:Bool = false,
			scaleMode:LineScaleMode = LineScaleMode.NORMAL, caps:CapsStyle = null, joints:JointStyle = null, miterLimit:Float = 3):Void
	{
		if (caps == null) caps = CapsStyle.ROUND;
		if (joints == null) joints = JointStyle.ROUND;
		if (thickness != null)
		{
			// Flash's bounds take half the thickness rounded to a whole pixel, half to even, whatever the joints
			// (OpenFL 9.6 asserts it; 9.5.2 padded by ceil(thickness / 2), or ceil(thickness) for miter joints).
			var rounded = Math.fround(thickness);
			if (rounded - thickness == 0.5 && rounded % 2 != 0) rounded--;
			var padding = rounded / 2;
			if (padding > __strokePadding) __strokePadding = padding;
		}
		__commands.lineStyle(thickness, color, alpha, pixelHinting, scaleMode, caps, joints, miterLimit);
		if (thickness != null) __visible = true;
		if (thickness == null || Math.isNaN(thickness))
		{
			__lineThickness = null;
			FlightShape.appendShapeEndStroke(__flightShape);
			return;
		}
		__lineThickness = thickness;
		__lineHinting = pixelHinting;
		__lineScale = scaleMode;
		__lineCaps = caps;
		__lineJoints = joints;
		__lineMiter = miterLimit;
		#if (js && flight_esm && flight >= "0.6.0")
		FlightShape.appendShapeLineStyle(__flightShape, thickness, __colorAlphaToFlight(color, alpha), __flightLineOptions());
		#else
		FlightShape.appendShapeLineStyle(__flightShape, thickness, __colorAlphaToFlight(color, alpha), pixelHinting, scaleMode, caps, joints, miterLimit);
		#end
	}

	public function lineTo(x:Float, y:Float):Void
	{
		if (!Math.isFinite(x) || !Math.isFinite(y)) return;
		// Flash draws no line to the pen's own position, not even a cap, as OpenFL's renderers skip it; it still
		// counts in the bounds and the commands
		final moves = x != __positionX || y != __positionY;
		__trackLineTo(x, y);
		__commands.lineTo(x, y);
		if (moves) FlightShape.appendShapeLineTo(__flightShape, x, y);
		__invalidate();
	}

	public function moveTo(x:Float, y:Float):Void
	{
		__movePen(x, y);
		FlightShape.appendShapeMoveTo(__flightShape, x, y);
	}

	private inline function __movePen(x:Float, y:Float):Void
	{
		__commands.moveTo(x, y);
		#if !openfl_flight_native_host
		__pendingBoundsMove = true;
		#end
		__positionX = x;
		__positionY = y;
	}

	@SuppressWarnings("checkstyle:FieldDocComment")
	@:dox(hide) @:noCompletion public function overrideBlendMode(blendMode:BlendMode):Void
	{
		if (blendMode == null) blendMode = BlendMode.NORMAL;
		__commands.overrideBlendMode(blendMode);
		#if openfl_flight_web
		final mode = BitmapData.__flightBlendMode(blendMode);
		if (__flightShape.blendMode == mode) return;
		if (!__hasOpenContour()) __splitShape(true);
		__flightShape.blendMode = mode;
		FlightNode.invalidateNodeAppearance(__flightShape);
		__invalidate();
		#elseif openfl_flight_native_host
		// As on the web: an unchanged mode needs no new segment (HaxeFlixel sets it before every batch)
		if (__shapeBlendModes[__shapeBlendModes.length - 1] == blendMode) return;
		if (!__hasOpenContour()) __splitDesktopShape(true);
		__shapeBlendModes[__shapeBlendModes.length - 1] = blendMode;
		__setDesktopShapeBlendMode(blendMode);
		__invalidate();
		#else
		__flightShape.blendMode = switch (blendMode)
		{
			case BlendMode.ADD: "Add";
			case BlendMode.DARKEN: "Darken";
			case BlendMode.DIFFERENCE: "Difference";
			case BlendMode.HARDLIGHT: "HardLight";
			case BlendMode.LIGHTEN: "Lighten";
			case BlendMode.MULTIPLY: "Multiply";
			case BlendMode.OVERLAY: "Overlay";
			case BlendMode.SCREEN: "Screen";
			default: "Normal";
		};
		FlightNode.invalidateNodeAppearance(__flightShape);
		#end
	}

	#if (openfl_flight_web || openfl_flight_native_host)
	private function __hasOpenContour():Bool
	{
		// The software Graphics renderer keeps accumulating the contour
		// when the paint operator changes in the middle of its path.
		var drewSegment = false;
		var index = __records.length;
		while (index > 0)
		{
			final record = __records[--index];
			switch (record.name)
			{
				case "lineTo", "curveTo", "cubicCurveTo":
					drewSegment = true;
				case "moveTo":
					return drewSegment && (record.values[0] != __positionX || record.values[1] != __positionY);
				case "lineStyle", "lineBitmapStyle", "lineGradientStyle", "overrideBlendMode":
					continue;
				default:
					return drewSegment;
			}
		}
		return drewSegment;
	}
	#end

	#if openfl_flight_web
	private function __finishShaderFill():Void
	{
		if (FlightWebGraphicsShaders.isShaderShape(__flightShape)) __splitShape(false);
	}

	private function __splitShape(copyFill:Bool):Void
	{
		final previous = __flightShape;
		final commands = previous.data.commands;
		final activeStyles = new Array<Int>();
		var fill = -1;
		var stroke = -1;
		var strokePaint = -1;
		var index = 0;
		while (index < commands.length)
		{
			switch (commands[index])
			{
				case "beginFill", "beginTextureFill", "beginGradientFill": fill = index;
				case "endFill": fill = -1;
				case "lineStyle":
					stroke = index;
					strokePaint = -1;
				case "endStroke":
					stroke = -1;
					strokePaint = -1;
				case "lineGradientStyle":
					// A complete stroke in Flight's stream, carrying the width the lineStyle before it set
					stroke = -1;
					strokePaint = index;
				case "lineTextureStyle": strokePaint = index;
				default:
			}
			index += 2 + Std.int(commands[index + 1]);
		}
		if (copyFill && fill >= 0) activeStyles.push(fill);
		if (stroke >= 0) activeStyles.push(stroke);
		if (strokePaint >= 0) activeStyles.push(strokePaint);
		activeStyles.sort((left, right) -> left - right);
		__addShapeSegment();
		for (style in activeStyles)
		{
			final end = style + 2 + Std.int(commands[style + 1]);
			for (token in style...end) __flightShape.data.commands.push(commands[token]);
		}
		FlightShape.appendShapeMoveTo(__flightShape, __positionX, __positionY);
		__flightShape.blendMode = previous.blendMode;
		if (copyFill) FlightWebGraphicsShaders.copy(previous, __flightShape, false);
	}
	#elseif openfl_flight_native_host
	private function __desktopTriangleFill():Array<Float>
	{
		if (!__fillActive || __desktopShader != null) return null;
		var fill:Array<Float> = null;
		var sawFill = false;
		var sawStroke = false;
		var index = __records.length;
		while (index > 0 && !(sawFill && sawStroke))
		{
			final command = __records[--index];
			switch (command.name)
			{
				case "lineStyle" if (!sawStroke):
					final width:Null<Float> = command.values[0];
					if (width != null && !Math.isNaN(width)) return null;
					sawStroke = true;
				case "beginFill" if (!sawFill):
					final alpha:Float = command.values[1];
					if (!Math.isFinite(alpha) || alpha <= 0 || alpha > 1) return null;
					fill = [__colorToFlight(command.values[0]), alpha];
					sawFill = true;
				case "beginBitmapFill", "beginGradientFill", "beginShaderFill", "endFill" if (!sawFill): return null;
				default:
			}
		}
		return fill;
	}

	private inline function get___flightShape():FlightShapeData
	{
		if (__shaderSplitPending) __splitPendingShaderFill();
		return __flightShapeNode;
	}

	private inline function set___flightShape(value:FlightShapeData):FlightShapeData return __flightShapeNode = value;

	private inline function get___desktopShader():Shader
	{
		if (__shaderSplitPending) __splitPendingShaderFill();
		return __desktopShaderValue;
	}

	private inline function set___desktopShader(value:Shader):Shader return __desktopShaderValue = value;

	private function __splitPendingShaderFill():Void
	{
		__shaderSplitPending = false;
		__splitDesktopShape(false);
	}

	private function __finishShaderFill():Void
	{
		if (__desktopShader == null) return;
		__splitDesktopShape(false);
		__desktopShader = null;
		__desktopShaderMatrix = null;
	}

	private function __splitDesktopShape(copyFill:Bool):Void
	{
		final previous = __flightShape;
		__addShapeSegment();
		FlightShape.copyActiveStyles(__flightShape, previous, copyFill);
		FlightShape.appendShapeMoveTo(__flightShape, __positionX, __positionY);
		__setDesktopShapeBlendMode(__shapeBlendModes[__shapeBlendModes.length - 1]);
		if (copyFill && __desktopShader != null && FlightShape.shaderPaint != null)
			FlightShape.shaderPaint(__shapeOwners[__shapeOwners.length - 1], __desktopShader, __desktopShaderMatrix);
	}

	private function __setDesktopShapeBlendMode(mode:BlendMode):Void
	{
		if (FlightBlendGroups.backdropMode(mode) != null) mode = BlendMode.NORMAL;
		FlightNode.setBlendMode(__flightShape, mode);
	}
	#end

	#if (openfl_flight_web || openfl_flight_native_host)
	private function __addShapeSegment():Void
	{
		if (__segmentRoot == null)
		{
			__clearScale9();
			FlightNode.removeNodeChild(__owner.__flightNode, __flightShape);
			#if openfl_flight_native_host
			if (__spareSegmentRootOwner != null)
			{
				__segmentRootOwner = __spareSegmentRootOwner;
				__spareSegmentRootOwner = null;
				__segmentRoot = __segmentRootOwner.node;
			}
			else
			{
				__segmentRoot = flight.Scene2D.createDisplayObject();
				__segmentRootOwner = FlightDesktopNodeOwner.adopt(__segmentRoot);
			}
			#else
			__segmentRoot = FlightScene2D.createDisplayObject();
			#end
			FlightNode.addNodeChildAt(__owner.__flightNode, __segmentRoot, 0);
			FlightNode.addNodeChildAt(__segmentRoot, __flightShape, 0);
		}
		#if openfl_flight_native_host
		final spare = __spareShapeOwners == null ? null : __spareShapeOwners.pop();
		if (spare != null)
		{
			// As fresh as a new shape, the way clear() resets the first segment
			__flightShape = spare.node;
			FlightShape.clearShapeCommands(__flightShape);
			__flightShape.setNode2dBlendMode(4, false);
			if (FlightShape.clearShaderPaint != null) FlightShape.clearShaderPaint(spare);
		}
		else __flightShape = FlightShape.createShape();
		FlightNode.addNodeChildAt(__segmentRoot, __flightShape, __shapeOwners.length);
		__shapeOwners.push(spare != null ? spare : FlightDesktopNodeOwner.adopt(__flightShape));
		__shapeBlendModes.push(__shapeBlendModes[__shapeBlendModes.length - 1]);
		#else
		__flightShape = FlightShape.createShape();
		FlightNode.addNodeChildAt(__segmentRoot, __flightShape, __shapeSegments.length);
		__shapeSegments.push(__flightShape);
		FlightWebGraphicsShaders.setShapeOwner(__flightShape, this);
		#end
	}

	private function __resetShapeSegments():Void
	{
		#if openfl_flight_native_host
		__shaderSplitPending = false;
		#end
		__clearScale9();
		#if openfl_flight_native_host
		__flightShape = __shapeOwners[0].node;
		__flightShape.setNode2dBlendMode(4, false);
		__shapeBlendModes.resize(1);
		__shapeBlendModes[0] = BlendMode.NORMAL;
		__desktopShader = null;
		__desktopShaderMatrix = null;
		#else
		__flightShape = __shapeSegments[0];
		__flightShape.blendMode = null;
		FlightNode.invalidateNodeAppearance(__flightShape);
		#end
		if (__segmentRoot == null)
		{
			#if openfl_flight_native_host
			// A drawing without segments needs no spares
			if (__spareShapeOwners != null) while (__spareShapeOwners.length > 0) __spareShapeOwners.pop().close();
			if (__spareSegmentRootOwner != null)
			{
				__spareSegmentRootOwner.close();
				__spareSegmentRootOwner = null;
			}
			#end
			return;
		}
		FlightNode.removeNodeChild(__segmentRoot, __flightShape);
		FlightNode.removeNodeChild(__owner.__flightNode, __segmentRoot);
		FlightNode.addNodeChildAt(__owner.__flightNode, __flightShape, 0);
		__segmentRoot = null;
		#if openfl_flight_native_host
		if (__spareShapeOwners == null) __spareShapeOwners = [];
		for (index in 1...__shapeOwners.length)
		{
			final owner = __shapeOwners[index];
			FlightNode.removeNodeChild(__segmentRootOwner.node, owner.node);
			__spareShapeOwners.push(owner);
		}
		// Keep only as many as the drawing just cleared used, so one large drawing does not hold nodes for good
		final keep = __shapeOwners.length - 1;
		while (__spareShapeOwners.length > keep) __spareShapeOwners.pop().close();
		if (__spareSegmentRootOwner != null) __spareSegmentRootOwner.close();
		__spareSegmentRootOwner = __segmentRootOwner;
		__segmentRootOwner = null;
		__shapeOwners.resize(1);
		#else
		__shapeSegments = [__flightShape];
		#end
	}

	@:noCompletion private function __syncScale9():Void
	{
		final grid = __owner.__scale9Grid;
		final scaleX = __owner.__scaleX;
		final scaleY = __owner.__scaleY;
		if (grid == null && __scale9Source == null)
		{
			__syncBitmapStrokeOrigin();
			return;
		}
		if (grid == null || grid.isEmpty() || __owner.__isMask || Math.abs(__owner.__rotation) >= 0.02
			|| !Math.isFinite(grid.right) || !Math.isFinite(grid.bottom)
			|| scaleX == 0 || scaleY == 0 || !Math.isFinite(scaleX) || !Math.isFinite(scaleY) || (scaleX == 1 && scaleY == 1))
		{
			__clearScale9();
			__syncBitmapStrokeOrigin();
			return;
		}
		if (!__scale9Dirty && __drawnScale9Grid == grid && __drawnScale9X == scaleX && __drawnScale9Y == scaleY) return;
		__clearScale9();
		__scale9Dirty = false;
		__drawnScale9Grid = grid;
		__drawnScale9X = scaleX;
		__drawnScale9Y = scaleY;

		final sourceNode = __segmentRoot == null ? __flightShape : __segmentRoot;
		if (scaleX < 0 || scaleY < 0)
		{
			__scale9Source = sourceNode;
			__setScale9SourceVisible(false);
			return;
		}
		var shaderFillActive = false;
		var hasShaderQuads = false;
		for (record in __records)
		{
			switch (record.name)
			{
				case "beginGradientFill":
					shaderFillActive = false;
					#if !(openfl_flight_native_host || (js && flight_esm))
					if (record.values[0] != GradientType.LINEAR || record.values[5] != SpreadMethod.PAD) return;
					#end
				case "drawTriangles", "lineGradientStyle", "lineBitmapStyle":
					#if !(openfl_flight_native_host || (js && flight_esm))
					return;
					#end
				case "beginShaderFill":
					#if (openfl_flight_web || openfl_flight_native_host)
					shaderFillActive = true;
					#else
					return;
					#end
				case "beginFill", "beginBitmapFill", "endFill":
					shaderFillActive = false;
				case "drawQuads":
					hasShaderQuads = hasShaderQuads || shaderFillActive;
				default:
			}
		}
		final bounds = new Rectangle();
		__getBounds(bounds, new Matrix(), false);
		if (bounds.isEmpty()) return;
		final strokeBounds = __hasBitmapStroke ? __bitmapStrokeBounds() : new Rectangle();
		// Keep the original drawing commands and transform for bounds, hits and masks.
		// The render copy uses one grid for every segment and applies the local scale once.
		final inverseX = 1 / scaleX;
		final inverseY = 1 / scaleY;
		final inverseScale = new Matrix(inverseX, 0, 0, inverseY, bounds.x * (1 - inverseX), bounds.y * (1 - inverseY));
		#if openfl_flight_native_host
		final renderRoot = flight.Scene2D.createDisplayObject();
		final renderOwner = FlightDesktopNodeOwner.adopt(renderRoot);
		FlightNode.setLocalTransform(renderRoot, inverseScale);
		for (index in 0...__shapeOwners.length)
		{
			final source = __shapeOwners[index];
			final shape = FlightShape.createShape();
			final mapped = FlightDesktopNodeOwner.adopt(shape);
			if (!FlightShape.mapScale9(shape, source.node, grid, bounds, scaleX, scaleY, strokeBounds.x, strokeBounds.y))
			{
				mapped.close();
				renderOwner.close();
				return;
			}
			final mode = source.node.node2dBlendMode;
			shape.setNode2dBlendMode(mode < 0 ? 4 : mode, mode >= 0);
			FlightNode.addNodeChildAt(renderRoot, shape, index);
			mapped.close();
		}
		__scale9Owner = renderOwner;
		#else
		final renderRoot = FlightScene2D.createDisplayObject();
		FlightNode.setNodeLocalMatrix(cast renderRoot, cast inverseScale);
		final mapper = {mapX: __scale9Axis(grid.x, grid.width, bounds.width, scaleX), mapY: __scale9Axis(grid.y, grid.height, bounds.height, scaleY)};
		#if openfl_flight_web
		var bitmapRepeat = false;
		#end
		for (index in 0...__shapeSegments.length)
		{
			final source = __shapeSegments[index];
			final shape = FlightShape.createShape();
			FlightShape.mapScale9ShapeCommands(shape.data.commands, source.data.commands, mapper);
			#if openfl_flight_web
			bitmapRepeat = __setScale9TextureBounds(shape, bounds, strokeBounds, bitmapRepeat, mapper);
			FlightWebGraphicsShaders.setShapeOwner(shape, this);
			#end
			shape.blendMode = source.blendMode;
			FlightNode.invalidateContent(shape);
			FlightWebGraphicsShaders.copyScale9(source, shape);
			FlightNode.addNodeChildAt(renderRoot, shape, index);
		}
		#end
		#if (openfl_flight_web || openfl_flight_native_host)
		if (hasShaderQuads)
		{
			// A quad can extend past the software graphics surface when the grid shrinks.
			final stage = __owner.stage;
			final ratio = stage == null || stage.window == null ? 1.0 : stage.window.scale;
			final clip = new Rectangle(bounds.x, bounds.y, Math.ceil(bounds.width * scaleX * ratio + 1) / ratio,
				Math.ceil(bounds.height * scaleY * ratio + 1) / ratio);
			#if openfl_flight_native_host
			FlightNode.setClip(renderRoot, clip);
			#else
			FlightScene2D.setNode2DClip(cast renderRoot, FlightClip.createClipRegionFromRectangle(cast clip));
			#end
		}
		#end
		FlightNode.addNodeChildAt(__owner.__flightNode, renderRoot, 0);
		__scale9Root = renderRoot;
		__scale9Source = sourceNode;
		__setScale9SourceVisible(false);
	}

	private function __bitmapStrokeBounds():Rectangle
	{
		final bounds = new Rectangle();
		#if openfl_flight_native_host
		__getNativeShapeBounds(bounds, new Matrix(), true);
		#elseif openfl_flight_web
		final segmentBounds = new Rectangle();
		for (segment in __shapeSegments)
		{
			if (FlightShape.getShapeBounds(cast segmentBounds, segment, cast "ink"))
				bounds.copyFrom(bounds.union(segmentBounds));
		}
		#end
		return bounds;
	}

	private function __syncBitmapStrokeOrigin():Void
	{
		if (!__bitmapStrokeOriginDirty) return;
		__bitmapStrokeOriginDirty = false;
		final bounds = __bitmapStrokeBounds();
		#if openfl_flight_native_host
		for (shape in __shapeOwners) FlightShape.setBitmapStrokeOrigin(shape.node, bounds.x, bounds.y);
		#elseif openfl_flight_web
		final origin = bounds.x == 0 && bounds.y == 0 ? null : [bounds.x, bounds.y];
		for (shape in __shapeSegments)
		{
			final commands:Array<Dynamic> = shape.data.commands;
			var index = 0;
			var changed = false;
			while (index < commands.length)
			{
				final length:Int = commands[index + 1];
				if (commands[index] == "lineTextureStyle" && length == 3)
				{
					final previous:Array<Float> = commands[index + 4];
					if (previous == null ? origin != null : origin == null || previous[0] != bounds.x || previous[1] != bounds.y)
					{
						commands[index + 4] = origin;
						changed = true;
					}
				}
				index += length + 2;
			}
			if (changed) FlightNode.invalidateContent(shape);
		}
		#end
	}

	#if openfl_flight_web
	private static function __setScale9TextureBounds(shape:FlightShapeData, bounds:Rectangle, strokeBounds:Rectangle, bitmapRepeat:Bool,
			mapper:{mapX:Float->Float, mapY:Float->Float}):Bool
	{
		final commands:Array<Dynamic> = shape.data.commands;
		var index = 0;
		var shaderBitmap = false;
		while (index < commands.length)
		{
			final name = commands[index];
			var length:Int = commands[index + 1];
			if (name == "beginFill" || name == "beginTextureFill" || name == "beginGradientFill" || name == "endFill") shaderBitmap = false;
			if (name == "beginTextureFill") bitmapRepeat = commands[index + 2].sampler.wrapU == "repeat";
			if (name == "beginFill" && length == 2)
			{
				final fallback = commands[index + 3];
				if (fallback == null || fallback == true)
				{
					commands[index + 2] = __colorAlphaToFlight(0, fallback == true ? 1 : 0);
					commands.splice(index + 3, 1);
					commands[index + 1] = length = 1;
				}
				else
				{
					shaderBitmap = true;
					commands[index] = "beginTextureFill";
					commands[index + 2] = fallback;
					commands[index + 3] = null;
				}
			}
			if (name == "lineTextureStyle")
			{
				if (length == 3) commands[index + 4] = null;
				if (strokeBounds.x != 0 || strokeBounds.y != 0)
				{
					// The mapped copy places the pattern relative to the original drawing bounds.
					final matrix = commands[index + 3] == null ? new Matrix() : __matrix(commands[index + 3]);
					matrix.translate(strokeBounds.x, strokeBounds.y);
					commands[index + 3] = matrix;
				}
			}
			if (shaderBitmap && name == "drawPath" && length == 4)
			{
				final quad:Array<Float> = commands[index + 5];
				final mapped = quad.copy();
				// The software renderer keeps the atlas quad at its authored size.
				// An explicit moveTo still supplies the drawing position through the grid.
				final tx = quad[8] + mapper.mapX(quad[10]);
				final ty = quad[9] + mapper.mapY(quad[11]);
				mapped[8] = tx;
				mapped[9] = ty;
				commands[index + 5] = mapped;
				final dx = quad[4] * quad[2], dy = quad[5] * quad[2];
				final ex = quad[6] * quad[3], ey = quad[7] * quad[3];
				commands[index + 3] = [tx, ty, tx + dx, ty + dy, tx + dx + ex, ty + dy + ey, tx + ex, ty + ey, tx, ty];
			}
			if (name == "drawTriangles" && commands[index + 4] != null)
			{
				final vertices:Array<Float> = commands[index + 2];
				final uvt:Array<Float> = commands[index + 4];
				final stride = uvt.length == vertices.length ? 2 : 3;
				var uv = 0;
				while (uv + 1 < uvt.length)
				{
					if (uvt[uv] > 1 || uvt[uv + 1] > 1)
					{
						// Canvas uses a pattern the size of the original graphics bounds for these vertices.
						commands.insert(index + 2 + length, Std.int(bounds.width));
						commands.insert(index + 3 + length, Std.int(bounds.height));
						length += 2;
						if (shaderBitmap)
						{
							// The reference retains the prior bitmap fill's repeat setting for the temporary triangle image.
							commands.insert(index + 2 + length, bitmapRepeat);
							length++;
						}
						commands[index + 1] = length;
						break;
					}
					uv += stride;
				}
			}
			index += length + 2;
		}
		return bitmapRepeat;
	}
	#end

	#if openfl_flight_native_host
	// A test assertion: whether Flight's nine-slice mapping reaches every paint of every segment under the grid and
	// scale last drawn. True when nothing is sliced.
	@:noCompletion private function __explainScale9():Bool
	{
		if (__drawnScale9Grid == null || __scale9Owner == null) return true;
		final bounds = new Rectangle();
		__getBounds(bounds, new Matrix(), false);
		for (source in __shapeOwners)
			if (FlightShape.explainScale9(source.node, __drawnScale9Grid, bounds, __drawnScale9X, __drawnScale9Y) != 1) return false;
		return true;
	}
	#end

	private function __clearScale9():Void
	{
		if (__scale9Root != null)
		{
			FlightNode.removeNodeChild(__owner.__flightNode, __scale9Root);
			#if openfl_flight_native_host
			__scale9Owner.close();
			__scale9Owner = null;
			#elseif openfl_flight_web
			final clip = __scale9Root.clip;
			if (clip != null)
			{
				FlightScene2D.setNode2DClip(cast __scale9Root, null);
				FlightClip.releaseClipRegion(clip);
			}
			#end
			__scale9Root = null;
		}
		if (__scale9Source != null)
		{
			__setScale9SourceVisible(true);
			__scale9Source = null;
		}
		__drawnScale9Grid = null;
	}

	private inline function __setScale9SourceVisible(visible:Bool):Void
	{
		#if openfl_flight_native_host
		__scale9Source.node2dVisible = visible;
		flight.Node.invalidateNodeAppearance(__scale9Source);
		#else
		__scale9Source.visible = visible;
		FlightNode.invalidateNodeAppearance(__scale9Source);
		#end
	}

	#if openfl_flight_web
	private static function __scale9Axis(start:Float, center:Float, size:Float, scale:Float):Float->Float
	{
		final border = size - center;
		final room = size * scale - border;
		return position -> {
			if (position <= start) return room < 0 ? position * size * scale / border : position;
			if (position >= start + center)
			{
				final edge = position - center;
				return room < 0 ? edge * size * scale / border : edge + room;
			}
			return room < 0 ? start * size * scale / border : start + room * (position - start) / center;
		};
	}
	#end
	#end

	@:noCompletion private static function __cloneMatrix(value:Dynamic):Matrix
	{
		final matrix:Matrix = cast value;
		return matrix != null ? matrix.clone() : null;
	}

	@:noCompletion private static function __copyInts(value:Dynamic):Array<Int>
	{
		final array:Array<Int> = cast value;
		return array != null ? array.copy() : null;
	}

	@:noCompletion private static function __copyFloats(value:Dynamic):Array<Float>
	{
		final array:Array<Float> = cast value;
		return array != null ? array.copy() : null;
	}

		public function readGraphicsData(recurse:Bool = true):Vector<IGraphicsData>
	{
		var result = new Vector<IGraphicsData>();
		var path:GraphicsPath = null;
		var flushPath = function():Void
		{
			if (path != null)
			{
				result.push(path);
				path = null;
			}
		};

		final records = __records;
		// The HTML5 origin move that the constructor and clear() record for the cursor and bounds is not a drawing
		// command: Flash returns no path for it.
		for (index in #if (js && html5) 1 #else 0 #end...records.length)
		{
			final record = records[index];
			var name = record.name;
			var values = record.values;
			var geometry = name == "moveTo" || name == "lineTo" || name == "curveTo" || name == "cubicCurveTo" || name == "drawCircle"
				|| name == "drawEllipse" || name == "drawRect" || name == "drawRoundRect";
			if (geometry)
			{
				if (path == null) path = new GraphicsPath();
			}
			else
			{
				flushPath();
			}

			switch (name)
			{
				case "beginFill":
					result.push(new GraphicsSolidFill(values[0], values[1]));
				// As OpenFL 9.6.0, each read-back fill has its own matrix and arrays, so changing one changes neither the
				// recorded command nor a copy of it
				case "beginGradientFill":
					result.push(new GraphicsGradientFill(cast values[0], __copyInts(values[1]), __copyFloats(values[2]), __copyInts(values[3]),
						__cloneMatrix(values[4]), cast values[5], cast values[6], values[7]));
				case "beginBitmapFill":
					result.push(new GraphicsBitmapFill(cast values[0], __cloneMatrix(values[1]), values[2], values[3]));
				case "lineStyle":
					var stroke = new GraphicsStroke(values[0], values[3], cast values[4], cast values[5], cast values[6], values[7]);
					stroke.fill = new GraphicsSolidFill(values[1], values[2]);
					result.push(stroke);
				case "endFill":
					result.push(new GraphicsEndFill());
				case "moveTo":
					path.moveTo(values[0], values[1]);
				case "lineTo":
					path.lineTo(values[0], values[1]);
				case "curveTo":
					path.curveTo(values[0], values[1], values[2], values[3]);
				case "cubicCurveTo":
					path.cubicCurveTo(values[0], values[1], values[2], values[3], values[4], values[5]);
				case "drawCircle":
					path.__drawCircle(values[0], values[1], values[2]);
				case "drawEllipse":
					path.__drawEllipse(values[0], values[1], values[2], values[3]);
				case "drawRect":
					path.__drawRect(values[0], values[1], values[2], values[3]);
				case "drawRoundRect":
					path.__drawRoundRect(values[0], values[1], values[2], values[3], values[4], values[5]);
				default:
			}
		}
		flushPath();
		if (recurse && (__owner is DisplayObjectContainer))
		{
			for (child in cast(__owner, DisplayObjectContainer).__children) child.__readGraphicsData(result, true);
		}
		return result;
	}

	@:noCompletion private inline function get___records():Array<DrawCommandRecord>
	{
		return __commands.getRecords();
	}

	@:noCompletion private static function __matrix(value:Dynamic):Matrix
	{
		return value == null ? null : new Matrix(value.a, value.b, value.c, value.d, value.tx, value.ty);
	}

	#if !openfl_flight_native_host
	@:noCompletion private function __createBitmapTexture(bitmap:BitmapData, matrix:Matrix, repeat:Bool, smooth:Bool):FlightTextureData
	{
		if (bitmap == null || bitmap.__flightBitmap == null) return null;
		var sampler = FlightTexture.createSampler({
			magFilter: smooth ? cast "linear" : cast "nearest",
			minFilter: smooth ? cast "linear" : cast "nearest",
			mipmaps: false,
			wrapU: repeat ? cast "repeat" : cast "clamp-to-edge",
			wrapV: repeat ? cast "repeat" : cast "clamp-to-edge"
		});
		var texture = FlightTexture.createTexture2D({source: bitmap.__flightBitmap, sampler: sampler});
		__bitmapPaints.set(cast texture, {
			bitmapData: bitmap,
			matrix: matrix == null ? null : matrix.clone(),
			repeat: repeat,
			smooth: smooth
		});
		return texture;
	}
	#end

	@:noCompletion private function __getBounds(rect:Rectangle, matrix:Matrix, includeStroke:Bool = true):Void
	{
		#if openfl_flight_native_host
		__getNativeShapeBounds(rect, matrix, includeStroke && __strokeBounds == null);
		#else
		var bounds = FlightGeometry.createRectangle();
		final hasPath = FlightPath.getPathBounds(__flightPath, bounds);
		if (!hasPath && __triangleBounds == null) return;
		var local = hasPath ? new Rectangle(bounds.x, bounds.y, bounds.width, bounds.height) : __triangleBounds.clone();
		if (hasPath && __triangleBounds != null) local = local.union(__triangleBounds);
		var transformed = DisplayObject.__transformRectangle(local, matrix);
		rect.copyFrom(transformed);
		#end
		if (includeStroke && __strokeBounds != null)
		{
			rect.copyFrom(rect.union(DisplayObject.__transformRectangle(__strokeBounds, matrix)));
		}
	}

	#if openfl_flight_native_host
	private function __getNativeShapeBounds(rect:Rectangle, matrix:Matrix, includeStroke:Bool):Void
	{
		// Each segment's local bounds are kept with the node and content revision they were read at, so repeated hit
		// tests and bounds reads (one per pending mouse event) don't ask Flight again until a segment's drawing changes
		final cache = includeStroke ? __nativeStrokeBounds : __nativeFillBounds;
		var bounds:flight.Rectangle = null;
		var index = 0;
		for (owner in __shapeOwners)
		{
			final revision = flight.Node.getNodeLocalContentRevision(owner.node);
			var entry = index < cache.length ? cache[index] : null;
			if (entry == null || entry.owner != owner || entry.revision != revision)
			{
				if (bounds == null) bounds = flight.Geometry.createRectangle(0, 0, 0, 0);
				final found = flight.Shape.getShapeBounds(bounds, owner.node, includeStroke ? 1 : 0) && (bounds.width != 0 || bounds.height != 0);
				entry = {owner: owner, revision: revision, bounds: found ? new Rectangle(bounds.x, bounds.y, bounds.width, bounds.height) : null};
				cache[index] = entry;
			}
			index++;
			if (entry.bounds == null) continue;
			if (matrix.a == 1 && matrix.b == 0 && matrix.c == 0 && matrix.d == 1 && matrix.tx == 0 && matrix.ty == 0)
			{
				__unionInto(rect, entry.bounds);
			}
			else
			{
				__unionInto(rect, DisplayObject.__transformRectangle(entry.bounds, matrix));
			}
		}
		if (cache.length > index) cache.resize(index);
		if (bounds != null) flight.Geometry.freeRectangle(bounds);
	}

	// As rect.copyFrom(rect.union(other)) without the new Rectangle union makes
	private static inline function __unionInto(rect:Rectangle, other:Rectangle):Void
	{
		if (rect.width == 0 || rect.height == 0)
		{
			rect.copyFrom(other);
		}
		else if (other.width != 0 && other.height != 0)
		{
			final left = Math.min(rect.x, other.x);
			final top = Math.min(rect.y, other.y);
			final right = Math.max(rect.x + rect.width, other.x + other.width);
			final bottom = Math.max(rect.y + rect.height, other.y + other.height);
			rect.setTo(left, top, right - left, bottom - top);
		}
	}
	#end

	@:noCompletion private function __hitTest(x:Float, y:Float, shapeFlag:Bool):Bool
	{
		// OpenFL 9.5.2 performs precise vector hit tests only through its HTML5
		// canvas and Lime CFFI renderers; other targets fall back to bounds.
		#if openfl_flight_web
		if (__segmentRoot != null)
		{
			if (!shapeFlag) return FlightInteraction.hitTestNodeRegion(__segmentRoot, x, y, false);
			for (shape in __shapeSegments)
			{
				if (FlightInteraction.hitTestNodeRegion(shape, x, y, true)) return true;
			}
			return false;
		}
		#elseif openfl_flight_native_host
		// As OpenFL 9.6.0 Graphics.__hitTest: test the point in local space, excluding the left and top edges, then
		// the shape itself: rectangles in solid fills by OpenFL's rule, anything else by its coverage, where OpenFL
		// asks Cairo (agents/flight-gaps.md, Graphics shape hit tests on native)
		final bounds = new Rectangle();
		__getBounds(bounds, new Matrix());
		final transform = __owner.__getRenderTransform();
		final px = transform.__transformInverseX(x, y);
		final py = transform.__transformInverseY(x, y);
		if (!(px > bounds.x && py > bounds.y && bounds.contains(px, py))) return false;
		if (!shapeFlag) return true;
		final hit = __hitTestFilledRects(px, py);
		if (hit >= 0) return hit == 1;
		final pixel = haxe.io.Bytes.alloc(4);
		pixel.fill(0, 4, 0);
		if (!FlightShape.rasterize(__flightShape, pixel, 1, 1, new Matrix(1, 0, 0, 1, 0.5 - px, 0.5 - py))) return true;
		return pixel.get(3) != 0;
		#end
		#if !openfl_flight_native_host
		return FlightInteraction.hitTestNodeRegion(__flightShape, x, y, #if ((js && html5) || lime_cffi) shapeFlag #else false #end);
		#end
	}

	#if openfl_flight_native_host
	// Carried from OpenFL 9.6.0 Graphics: 1 for a hit, 0 for a miss, -1 for graphics not made only of rectangles in
	// fills. The rectangles are kept until the commands change.
	@:noCompletion private var __hitTestRects:Array<Float>;
	@:noCompletion private var __hitTestRectsLength:Int = -1;

	@:noCompletion private function __hitTestFilledRects(x:Float, y:Float):Int
	{
		if (__owner.__scale9Grid != null) return -1;
		if (__hitTestRectsLength != __commands.length)
		{
			__hitTestRects = __getFilledRects();
			__hitTestRectsLength = __commands.length;
		}
		final rects = __hitTestRects;
		if (rects == null) return -1;
		x = __toHitTestGrid(x);
		y = __toHitTestGrid(y);
		var inside = false;
		var i = 0;
		while (i < rects.length)
		{
			final left = rects[i];
			if (left != left)
			{
				// the end of a fill
				if (inside) return 1;
			}
			else
			{
				final top = rects[i + 1], right = rects[i + 2], bottom = rects[i + 3];
				if (x >= left && x <= right && y >= top && y <= bottom)
				{
					// A point on an edge is in the fill, even that of an empty rectangle, and elsewhere a rectangle
					// over another makes a hole
					if (x == left || x == right || y == top || y == bottom) return 1;
					inside = !inside;
				}
			}
			i += 4;
		}
		return inside ? 1 : 0;
	}

	// The rectangles of each fill, four values each, with NaN after a fill, or null if the graphics have anything else
	@:noCompletion private function __getFilledRects():Array<Float>
	{
		final rects:Array<Float> = [];
		var filling = false;
		var simple = true;
		final data = new openfl.display._internal.DrawCommandReader(__commands);
		for (type in __commands.types)
		{
			switch (type)
			{
				case BEGIN_FILL, END_FILL:
					data.skip(type);
					if (rects.length > 0 && rects[rects.length - 4] == rects[rects.length - 4])
					{
						rects.push(Math.NaN);
						rects.push(0);
						rects.push(0);
						rects.push(0);
					}
					filling = (type == BEGIN_FILL);
				case DRAW_RECT:
					final c = data.readDrawRect();
					final left = __toHitTestGrid(c.x), top = __toHitTestGrid(c.y);
					final right = __toHitTestGrid(c.x + c.width), bottom = __toHitTestGrid(c.y + c.height);
					if (left != left || top != top || right != right || bottom != bottom) simple = false;
					else if (filling)
					{
						rects.push(left < right ? left : right);
						rects.push(top < bottom ? top : bottom);
						rects.push(left < right ? right : left);
						rects.push(top < bottom ? bottom : top);
					}
				case MOVE_TO, WINDING_EVEN_ODD:
					data.skip(type);
				default:
					data.skip(type);
					simple = false;
			}
			if (!simple) break;
		}
		data.destroy();
		return simple ? rects : null;
	}

	// The grid of 1/256 that Cairo places its paths on, a value halfway between two steps going to the even one
	@:noCompletion private static inline function __toHitTestGrid(value:Float):Float
	{
		value *= 256;
		final rounded = Math.ffloor(value + 0.5);
		return (rounded - value == 0.5 && rounded % 2 != 0) ? rounded - 1 : rounded;
	}
	#end

	@:noCompletion private function __invalidate():Void
	{
		#if (openfl_flight_web || openfl_flight_native_host)
		__scale9Dirty = true;
		__bitmapStrokeOriginDirty = __hasBitmapStroke;
		#end
		__dirty = true;
		__softwareDirty = true;
		__hardwareDirty = true;
		__markTransformDirty();
		__owner.__setRenderDirty();
	}

	@:noCompletion private function __markTransformDirty():Void
	{
		__transformDirty = true;
		#if (openfl_flight_web || openfl_flight_native_host)
		__renderRevision++;
		#end
	}

	@:noCompletion private function __acknowledgeRender(software:Bool, hardware:Bool):Void
	{
		if (software) __softwareDirty = false;
		if (hardware) __hardwareDirty = false;
		__dirty = false;
	}

	private function __expandRectStrokeBounds(x:Float, y:Float, width:Float, height:Float):Void
	{
		if (__strokePadding < 0) return;
		final right = x + width;
		final bottom = y + height;
		__expandStrokeBounds(Math.min(x, right) - __strokePadding, Math.min(y, bottom) - __strokePadding);
		__expandStrokeBounds(Math.max(x, right) + __strokePadding, Math.max(y, bottom) + __strokePadding);
	}

	private function __expandCubicStrokeBounds(controlX1:Float, controlY1:Float, controlX2:Float, controlY2:Float, x:Float, y:Float):Void
	{
		if (__strokePadding < 0) return;
		final horizontal = __cubicExtrema(__positionX, controlX1, controlX2, x);
		final vertical = __cubicExtrema(__positionY, controlY1, controlY2, y);
		__expandStrokeBounds(horizontal.min - __strokePadding, vertical.min - __strokePadding);
		__expandStrokeBounds(horizontal.max + __strokePadding, vertical.max + __strokePadding);
	}

	private static function __quadraticExtremum(start:Float, control:Float, end:Float):Float
	{
		final t = (start - control) / (start - 2 * control + end);
		if (!(t > 0 && t < 1)) return end;
		final remaining = 1 - t;
		return remaining * remaining * start + 2 * remaining * t * control + t * t * end;
	}

	private static function __cubicExtrema(start:Float, control1:Float, control2:Float, end:Float):{min:Float, max:Float}
	{
		var min = Math.min(start, end);
		var max = Math.max(start, end);
		final a = -start + 3 * control1 + end - 3 * control2;
		final b = 2 * start - 4 * control1 + 2 * control2;
		final c = control1 - start;
		final discriminant = b * b - 4 * a * c;
		final roots = a == 0 ? [-c / b]
			: discriminant < 0 ? [] : [(-b + Math.sqrt(discriminant)) / (2 * a), (-b - Math.sqrt(discriminant)) / (2 * a)];
		for (t in roots)
		{
			if (!(t > 0 && t < 1)) continue;
			final remaining = 1 - t;
			final value = start * remaining * remaining * remaining + 3 * control1 * t * remaining * remaining
				+ 3 * control2 * t * t * remaining + end * t * t * t;
			min = Math.min(min, value);
			max = Math.max(max, value);
		}
		return {min: min, max: max};
	}

	/**
		The number of gradient records that paint: Flash ends a gradient at its first record with ratio 255, so the
		records after it never show, not even where the gradient pads past its end.
	**/
	@:noCompletion private static function __gradientEnd(ratios:Array<Int>, count:Int):Int
	{
		for (index in 0...count)
			if (ratios[index] >= 255) return index + 1;
		return count;
	}

	private function __expandStrokeBounds(x:Float, y:Float):Void
	{
		if (__strokeBounds == null)
		{
			__strokeBounds = new Rectangle(x, y, 0, 0);
		}
		else
		{
			var minX = Math.min(__strokeBounds.x, x);
			var minY = Math.min(__strokeBounds.y, y);
			var maxX = Math.max(__strokeBounds.right, x);
			var maxY = Math.max(__strokeBounds.bottom, y);
			__strokeBounds.setTo(minX, minY, maxX - minX, maxY - minY);
		}
	}

	private function __trackLineTo(x:Float, y:Float):Void
	{
		#if !openfl_flight_native_host
		__appendBoundsMove();
		FlightPath.appendPathLineTo(__flightPath, x, y);
		#end
		if (__strokePadding >= 0)
		{
			// Flash pads both ends evenly (OpenFL 9.5.2 padded the ending x by twice the stroke padding).
			__expandStrokeBounds(__positionX - __strokePadding, __positionY - __strokePadding);
			__expandStrokeBounds(__positionX + __strokePadding, __positionY + __strokePadding);
			__expandStrokeBounds(x - __strokePadding, y - __strokePadding);
			__expandStrokeBounds(x + __strokePadding, y + __strokePadding);
		}
		__positionX = x;
		__positionY = y;
	}

	#if !openfl_flight_native_host
	private inline function __appendBoundsMove():Void
	{
		// Flight's path bounds include isolated moves. Add the pen only when
		// a line or curve uses it, while retaining all moves in the draw stream.
		if (__pendingBoundsMove)
		{
			FlightPath.appendPathMoveTo(__flightPath, __positionX, __positionY);
			__pendingBoundsMove = false;
		}
	}
	#end

	@:noCompletion private static function __colorsToFloat(values:Array<Int>):Array<Float>
	{
		if (values == null) return null;
		var result:Array<Float> = [];
		for (i in 0...values.length) result.push(values[i]);
		return result;
	}

	private static function __intVectorToArray(values:Vector<Int>):Array<Float>
	{
		if (values == null) return null;
		return [for (value in values) value];
	}

	@:noCompletion private static inline function __colorToFlight(value:Int):Float
	{
		return (value & 0xFFFFFF) * 256.0 + 0xFF;
	}

	/** Flight's packed 0xRRGGBBAA, with Flash's 0-1 alpha clamped and rounded to a byte as Flight packs one. **/
	@:noCompletion private static function __colorAlphaToFlight(value:Int, alpha:Float):Float
	{
		final clamped = !(alpha > 0) ? 0.0 : alpha > 1 ? 1.0 : alpha;
		return (value & 0xFFFFFF) * 256.0 + Math.round(clamped * 255);
	}

	@:noCompletion private static function __gradientColorsToFlight(colors:Array<Int>, alphas:Array<Float>):Array<Float>
	{
		if (colors == null) return null;
		return [for (i in 0...colors.length) __colorAlphaToFlight(colors[i], alphas == null || i >= alphas.length ? 1 : alphas[i])];
	}

	#if (js && flight_esm && flight >= "0.6.0")
	@:noCompletion private function __flightLineOptions():flight.esm.types.shape.Types.ShapeLineOptions
	{
		return {
			pixelHinting: __lineHinting,
			scaleMode: (__lineScale : String),
			caps: (__lineCaps : String),
			joints: (__lineJoints : String),
			miterLimit: __lineMiter
		};
	}
	#end

	@:noCompletion private static inline function __colorFromFlight(value:Float):Int
	{
		return Std.int(Math.floor(value / 256.0)) & 0xFFFFFF;
	}

	@:noCompletion private static function __colorsToFlight(values:Dynamic):Array<Float>
	{
		if (values == null) return null;
		var result:Array<Float> = [];
		for (i in 0...values.length) result.push(__colorToFlight(values[i]));
		return result;
	}

	@:noCompletion private static function __vectorToArray(values:Vector<Float>):Array<Float>
	{
		if (values == null) return null;
		return [for (i in 0...values.length) values[i]];
	}
}
#else
typedef Graphics = flash.display.Graphics;
#end
