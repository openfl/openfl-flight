package harness.scenarios;

import openfl.Lib;
import openfl.Vector;
import openfl.display.Bitmap;
import openfl.display.BitmapData;
import openfl.display.BitmapDataChannel;
import openfl.display.BlendMode;
import openfl.display.DisplayObject;
import openfl.display.GraphicsBitmapFill;
import openfl.display.GraphicsGradientFill;
import openfl.display.GraphicsPath;
import openfl.display.IGraphicsData;
import openfl.display.SimpleButton;
import openfl.display.Shader;
import openfl.display.Sprite;
import openfl.display.Stage;
import openfl.events.Event;
import openfl.events.MouseEvent;
import openfl.filters.BlurFilter;
import openfl.filters.DropShadowFilter;
import openfl.geom.Matrix;
import openfl.geom.Point;
import openfl.geom.Rectangle;
import openfl.text.TextField;
import openfl.ui.Mouse;

@:access(openfl.display.DisplayObject)
@:access(openfl.display.DisplayObjectContainer)
@:access(openfl.display.Graphics)
@:access(openfl.display.SimpleButton)
@:access(openfl.display.Stage)
@:access(openfl.ui.Mouse)
class DisplayAdvancedScenario
{
	public static function run():Dynamic
	{
		return {
			displayObject: testDisplayObject(),
			bounds: testBounds(),
			container: testContainer(),
			stageInvalidation: testStageInvalidation(),
			drag: testDrag(),
			graphics: testGraphics(),
			bitmapData: testBitmapData(),
			simpleButton: testSimpleButton()
		};
	}

	public static function runInvalidation():Dynamic
	{
		final parent = new Sprite();
		final child = new Sprite();
		final mask = new Sprite();
		parent.addChild(child);
		parent.addChild(mask);
		function check(change:Void->Void):Array<Bool>
		{
			@:privateAccess child.__renderDirty = false;
			@:privateAccess parent.__renderDirty = false;
			change();
			return [@:privateAccess child.__renderDirty, @:privateAccess parent.__renderDirty];
		}
		final matrix = new Matrix(2, 0, 0, 2);
		final grid = new Rectangle(2, 3, 12, 15);
		final filter = new BlurFilter(4, 6);
		final shader = new Shader();
		return {
			cache: check(() -> child.cacheAsBitmap = true),
			sameCache: check(() -> child.cacheAsBitmap = true),
			cacheMatrix: check(() -> child.cacheAsBitmapMatrix = matrix),
			sameCacheMatrix: check(() -> child.cacheAsBitmapMatrix = matrix),
			addMask: check(() -> child.mask = mask),
			sameMask: check(() -> child.mask = mask),
			removeMask: check(() -> child.mask = null),
			emptyFilters: check(() -> child.filters = []),
			addFilter: check(() -> child.filters = [filter]),
			removeFilter: check(() -> child.filters = null),
			sameEmptyFilters: check(() -> child.filters = null),
			addShader: check(() -> child.shader = shader),
			sameShader: check(() -> child.shader = shader),
			addScaleGrid: check(() -> child.scale9Grid = grid),
			equalScaleGrid: check(() -> child.scale9Grid = grid.clone()),
			removeScaleGrid: check(() -> child.scale9Grid = null),
			sameEmptyScaleGrid: check(() -> child.scale9Grid = null)
		};
	}

	private static function testDisplayObject():Dynamic
	{
		var stage = createStage();
		var parent = filledSprite(20, 20);
		var child = filledSprite(10, 10);
		stage.addChild(parent);
		parent.addChild(child);

		child.alpha = Math.NaN;
		var alphaNaN = child.alpha;
		var supplied = new Matrix(2, 0, 0, 3, 4, 5);
		child.cacheAsBitmapMatrix = supplied;
		supplied.tx = 99;
		var firstMatrix = child.cacheAsBitmapMatrix;
		firstMatrix.ty = 77;
		var secondMatrix = child.cacheAsBitmapMatrix;

		var nullFilterError = false;
		try child.filters = [null] catch (_:Dynamic) nullFilterError = true;

		var mask = filledSprite(5, 5);
		parent.addChild(mask);
		child.mask = mask;
		var firstMaskState = {isMask: mask.__isMask, target: mask.__maskTarget == child};
		var other = filledSprite(5, 5);
		parent.addChild(other);
		other.mask = mask;
		var transferredMask = {firstCleared: child.mask == null, secondSet: other.mask == mask, isMask: mask.__isMask};
		other.mask = null;
		var clearedMask = {isMask: mask.__isMask, targetNull: mask.__maskTarget == null};

		parent.__update(false, true);
		parent.__renderDirty = false;
		child.__renderDirty = false;
		stage.__invalidated = false;
		child.alpha = 0.5;
		var dirty = {child: child.__renderDirty, parent: parent.__renderDirty, stageInvalidated: stage.__invalidated};

		parent.__update(false, true);
		parent.x = 30;
		var beforeWorldRead = child.__worldTransformInvalid;
		var global = child.localToGlobal(new Point());
		child.__getWorldTransform();
		var transformDirty = {beforeWorldRead: beforeWorldRead, afterWorldRead: child.__worldTransformInvalid, globalX: global.x};

		parent.alpha = 0.5;
		parent.blendMode = BlendMode.ADD;
		parent.scale9Grid = new Rectangle(1, 2, 3, 4);
		child.blendMode = BlendMode.NORMAL;
		parent.__update(false, true);
		var derived = {
			renderable: child.__renderable,
			worldAlpha: child.__worldAlpha,
			worldBlendMode: child.__worldBlendMode,
			worldScale9Inherited: child.__worldScale9Grid == parent.__scale9Grid
		};

		return {
			alphaNaN: alphaNaN,
			cacheMatrix: {storedX: secondMatrix.tx, storedY: secondMatrix.ty, sameGetterReference: firstMatrix == secondMatrix},
			nullFilterError: nullFilterError,
			firstMaskState: firstMaskState,
			transferredMask: transferredMask,
			clearedMask: clearedMask,
			dirty: dirty,
			transformDirty: transformDirty,
			derived: derived,
			rootIsLibCurrent: child.root == Lib.current
		};
	}

	private static function testBounds():Dynamic
	{
		var sprite = filledSprite(20, 10);
		sprite.scrollRect = new Rectangle(2, 3, 4, 5);
		var logical = sprite.getBounds(sprite);
		var render = privateBounds(sprite, "render");
		sprite.filters = [new BlurFilter(4, 6, 1)];
		var filter = privateBounds(sprite, "filter");

		var container = new Sprite();
		var ordinary = filledSprite(10, 10);
		ordinary.x = 20;
		var mask = filledSprite(30, 30);
		mask.x = 50;
		var owner = filledSprite(5, 5);
		owner.mask = mask;
		var flat = filledSprite(10, 10);
		flat.x = 100;
		flat.scaleY = 0;
		container.addChild(ordinary);
		container.addChild(mask);
		container.addChild(owner);
		container.addChild(flat);
		final shadow = new DropShadowFilter(10, 0, 0, 1, 4, 4, 1, 1);
		final multipleFilters = filledSprite(20, 10);
		multipleFilters.filters = [new BlurFilter(8, 6), shadow];
		final emptyFiltered = new Sprite();
		emptyFiltered.filters = [new BlurFilter(6, 8)];
		final layered = filledSprite(12, 8);
		final filteredChild = filledSprite(10, 10);
		filteredChild.x = 20;
		filteredChild.y = 8;
		filteredChild.filters = [shadow];
		layered.addChild(filteredChild);
		layered.filters = [new BlurFilter(4, 6)];
		final prefilled = new Rectangle(-4, -6, 0, 15);
		sprite.__getRenderBounds(prefilled, new Matrix(2, 0, 0, 3, 10, 20));
		return {
			logical: rect(logical),
			render: rect(render),
			filter: rect(filter),
			containerLogical: rect(container.getBounds(container)),
			containerRender: rect(privateBounds(container, "render")),
			filterUnion: rect(privateBounds(multipleFilters, "filter")),
			emptyFiltered: rect(privateBounds(emptyFiltered, "filter")),
			childAndParentFilters: rect(privateBounds(layered, "filter")),
			scrollRectRenderUnion: rect(prefilled),
			edges: testBoundsEdges()
		};
	}

	private static function testBoundsEdges():Dynamic
	{
		final group = new Sprite();
		final box = filledSprite(10, 8);
		box.x = 17;
		box.y = 19;
		group.addChild(box);

		final empty = new Sprite();
		empty.x = 65;
		empty.y = -12;
		group.addChild(empty);
		final emptyChild = rect(group.getBounds(group));

		final line = new Sprite();
		line.x = 43;
		line.y = 34;
		line.graphics.lineStyle(0, 0);
		line.graphics.moveTo(0, 0);
		line.graphics.lineTo(15, 0);
		group.addChild(line);
		final lineChild = rect(group.getBounds(group));

		final field = new TextField();
		field.width = 21;
		field.height = 12;
		field.x = 70;
		field.y = -3;
		field.rotation = 90;
		group.addChild(field);
		final textBounds = rect(field.getBounds(group));

		final data = new BitmapData(12, 6);
		final bitmap = new Bitmap(data);
		bitmap.x = 85;
		bitmap.y = 48;
		group.addChild(bitmap);
		final bitmapBounds = rect(bitmap.getBounds(group));
		data.dispose();
		return {
			emptyChild: emptyChild,
			lineChild: lineChild,
			textBounds: textBounds,
			bitmapBounds: bitmapBounds,
			disposedBitmap: rect(bitmap.getBounds(group)),
			disposedBitmapInGroup: rect(group.getBounds(group))
		};
	}

	private static function testContainer():Dynamic
	{
		var container = new Sprite();
		var a = new Sprite();
		var b = new Sprite();
		container.addChild(a);
		container.addChild(b);
		container.setChildIndex(a, container.numChildren);

		var cycleError = false;
		var cycleErrorID:Null<Int> = null;
		#if harness_capture
		// OpenFL guards self-addition, but does not guard an ancestor cycle.
		// Observe its actual #2024 error without constructing an unsafe cycle.
		var cycleTarget = container;
		#else
		var descendant = new Sprite();
		container.addChild(descendant);
		var cycleTarget = descendant;
		#end
		try cycleTarget.addChild(container) catch (error:Dynamic)
		{
			cycleError = true;
			cycleErrorID = Std.isOfType(error, openfl.errors.Error) ? (cast error : openfl.errors.Error).errorID : null;
		}
		return {
			endpointOrder: [container.getChildIndex(b), container.getChildIndex(a)],
			cycleSafetyDeviation: {error: cycleError, errorID: cycleErrorID}
		};
	}

	private static function testStageInvalidation():Dynamic
	{
		var stage = createStage();
		var child = filledSprite(10, 10);
		stage.addChild(child);
		#if harness_capture
		stage.__renderDirty = false;
		#else
		stage.__clearRenderDirty();
		#end
		stage.__invalidated = false;
		child.x = 10;
		var propertyInvalidated = stage.__invalidated;
		var propertyDirty = stage.__renderDirty;
		stage.__renderDirty = false;
		child.__renderDirty = false;
		child.invalidate();
		final childInvalidate = {
			childDirty: child.__renderDirty,
			stageDirty: stage.__renderDirty,
			renderBroadcastRequested: stage.__invalidated
		};
		stage.__renderDirty = false;
		child.__renderDirty = false;
		child.graphics.beginFill(0xFF4400);
		child.graphics.drawRect(0, 0, 3, 3);
		child.graphics.endFill();
		final graphicsMutation = {
			childDirty: child.__renderDirty,
			stageDirty: stage.__renderDirty,
			renderBroadcastRequested: stage.__invalidated
		};
		final stageEvents:Array<Event> = [];
		final childEvents:Array<Event> = [];
		stage.addEventListener(Event.RENDER, event -> stageEvents.push(event));
		var renders = 0;
		child.addEventListener(Event.RENDER, function(event:Event):Void
		{
			childEvents.push(event);
			renders++;
			if (renders == 1)
			{
				child.alpha = 0.25;
				stage.invalidate();
			}
		});
		stage.invalidate();
		var invalidateDirty = stage.__renderDirty;
		#if harness_capture
		stage.__invalidated = false;
		stage.__renderDirty = false;
		stage.__broadcastEvent(new Event(Event.RENDER));
		stage.__update(false, true);
		final firstRenderAlpha = child.__worldAlpha;
		if (stage.__invalidated)
		{
			stage.__invalidated = false;
			stage.__renderDirty = false;
			stage.__broadcastEvent(new Event(Event.RENDER));
		}
		#else
		stage.__renderBeforeDraw();
		final firstRenderAlpha = child.__worldAlpha;
		stage.__renderBeforeDraw();
		stage.__renderBeforeDraw();
		#end
		return {
			propertyInvalidated: propertyInvalidated,
			propertyDirty: propertyDirty,
			childInvalidate: childInvalidate,
			graphicsMutation: graphicsMutation,
			sharedRenderEvents: stageEvents.length == 2 && childEvents.length == 2 && stageEvents[0] == childEvents[0]
				&& stageEvents[1] == childEvents[1] && stageEvents[0] != stageEvents[1],
			invalidateDirty: invalidateDirty,
			firstRenderAlpha: firstRenderAlpha,
			renders: renders,
			invalidatedAfter: stage.__invalidated
		};
	}

	private static function testDrag():Dynamic
	{
		Mouse.__hidden = true;
		var stage = createStage();
		var drop = filledSprite(100, 100);
		var dragged = filledSprite(10, 10);
		dragged.x = 10;
		dragged.y = 10;
		stage.addChild(drop);
		stage.addChild(dragged);
		stage.__onMouse(MouseEvent.MOUSE_MOVE, 5, 5, 0);
		dragged.startDrag(false, new Rectangle(20, 30, -10, -20));
		stage.__onMouse(MouseEvent.MOUSE_MOVE, 30, 40, 0);
		var moved = {x: dragged.x, y: dragged.y, dropTargetIsDrop: dragged.dropTarget == drop};
		var other = new Sprite();
		stage.addChild(other);
		other.stopDrag();
		stage.__onMouse(MouseEvent.MOUSE_MOVE, 0, 0, 0);
		return {moved: moved, stoppedGlobally: dragged.x == moved.x && dragged.y == moved.y};
	}

	private static function testGraphics():Dynamic
	{
		var sprite = new Sprite();
		sprite.graphics.__dirty = false;
		sprite.graphics.moveTo(3, 4);
		var moveDirty = sprite.graphics.__dirty;
		sprite.graphics.beginFill(0x123456, 0);
		var transparentVisible = sprite.graphics.__visible;
		sprite.graphics.beginFill(0x123456, 1);
		var fillDirty = sprite.graphics.__dirty;
		var opaqueVisible = sprite.graphics.__visible;
		sprite.graphics.drawRect(0, 0, 10, 10);
		var geometryDirty = sprite.graphics.__dirty;

		var gradient = new Sprite();
		gradient.graphics.beginGradientFill(cast 0, [0xFF0000, 0x00FF00, 0x0000FF], null, null);
		var gradientFill:GraphicsGradientFill = null;
		for (entry in gradient.graphics.readGraphicsData(false))
		{
			if (entry is GraphicsGradientFill)
			{
				gradientFill = cast entry;
				break;
			}
		}
		if (gradientFill == null) throw "Gradient fill missing from readGraphicsData.";
		var rejected = new Sprite();
		rejected.graphics.beginGradientFill(cast 0, [1, 2], [1], [0, 255]);

		var nullBitmap = new Sprite();
		nullBitmap.graphics.beginBitmapFill(null);
		var nullData = nullBitmap.graphics.readGraphicsData(false);

		var parent = new Sprite();
		parent.graphics.beginFill(1);
		parent.graphics.drawRect(0, 0, 2, 2);
		var child = new Sprite();
		child.graphics.beginFill(2);
		child.graphics.drawCircle(5, 5, 1);
		parent.addChild(child);

		var bitmap = new BitmapData(2, 2);
		var matrix = new Matrix(1, 0, 0, 1, 4, 5);
		var source = new Sprite();
		source.graphics.beginBitmapFill(bitmap, matrix);
		matrix.tx = 90;
		var copied = new Sprite();
		copied.graphics.copyFrom(source.graphics);
		var sourceFill:GraphicsBitmapFill = firstBitmapFill(source.graphics.readGraphicsData(false));
		var copiedFill:GraphicsBitmapFill = firstBitmapFill(copied.graphics.readGraphicsData(false));
		sourceFill.matrix.ty = 77;
		var copiedAfter:GraphicsBitmapFill = firstBitmapFill(copied.graphics.readGraphicsData(false));

		var curve = new Sprite();
		curve.graphics.lineStyle(4);
		curve.graphics.moveTo(0, 0);
		curve.graphics.curveTo(50, 100, 100, 0);
		curve.graphics.cubicCurveTo(150, -100, 200, 100, 250, 0);

		var omissions = new Sprite();
		omissions.graphics.beginFill(1);
		omissions.graphics.overrideBlendMode(BlendMode.ADD);
		omissions.graphics.drawTriangles(Vector.ofArray([0.0, 0, 10, 0, 0, 10]));

		return {
			dirtyAndVisible: {moveDirty: moveDirty, fillDirty: fillDirty, geometryDirty: geometryDirty, transparentVisible: transparentVisible, opaqueVisible: opaqueVisible},
			gradientDefaults: {alphas: gradientFill.alphas, ratios: gradientFill.ratios, rejectedCount: rejected.graphics.readGraphicsData(false).length},
			nullBitmap: {count: nullData.length, isBitmapFill: nullData.length > 0 && (nullData[0] is GraphicsBitmapFill)},
			recurse: {flatCount: parent.graphics.readGraphicsData(true).length, ownCount: parent.graphics.readGraphicsData(false).length},
			copyOwnership: {inputMatrixCloned: sourceFill.matrix.tx, initiallyShared: sourceFill.matrix == copiedFill.matrix, mutationVisible: copiedAfter.matrix.ty},
			curveBounds: rect(curve.getBounds(curve)),
			omittedReadbackTypes: typeNames(omissions.graphics.readGraphicsData(false))
		};
	}

	private static function testBitmapData():Dynamic
	{
		var low = new BitmapData(1, 1, true, 0x40ABCDEF);
		var high = new BitmapData(1, 1, true, 0x80ABCDEF);
		var reverseDifference:BitmapData = cast low.compare(high);

		var self = new BitmapData(4, 1, true, 0);
		for (x in 0...4) self.setPixel32(x, 0, 0xFF000000 | ((x + 1) << 16));
		self.copyPixels(self, new Rectangle(0, 0, 3, 1), new Point(1, 0));

		var source = new BitmapData(3, 1, true, 0xFF336699);
		var destination = new BitmapData(3, 1, true, 0xFF112233);
		var alpha = new BitmapData(1, 1, true, 0x80000000);
		destination.copyPixels(source, source.rect, new Point(), alpha, new Point(-1, 0), false);

		var colorBoundsSource = new BitmapData(2, 1, true, 0);
		colorBoundsSource.setPixel32(1, 0, 0xFF112233);
		var normalized = colorBoundsSource.getColorBoundsRect(0xFF000000, 0x00112233, false);

		var noise = new BitmapData(4, 2, true, 0);
		noise.noise(12345, 20, 200, BitmapDataChannel.RED | BitmapDataChannel.GREEN | BitmapDataChannel.BLUE);
		var noiseAlpha = new BitmapData(4, 1, true, 0);
		noiseAlpha.noise(12345, 20, 200, BitmapDataChannel.ALPHA);
		var perlin = new BitmapData(4, 3, true, 0);
		perlin.perlinNoise(7, 5, 3, 2468, true, false, BitmapDataChannel.RED | BitmapDataChannel.BLUE, false, [new Point(9, 9)]);
		return {
			reverseAlpha: reverseDifference.getPixel32(0, 0),
			selfOverlap: pixels(self),
			alphaIntersection: pixels(destination),
			normalizedColorBounds: rect(normalized),
			noisePixels: pixels(noise),
			noiseAlphaPixels: pixels(noiseAlpha),
			perlinPixels: pixels(perlin)
		};
	}

	private static function testSimpleButton():Dynamic
	{
		var stage = createStage();
		var up = filledSprite(20, 10);
		var button = new SimpleButton(up, null, null, null);
		button.hitTestState = null;
		stage.addChild(button);
		var fallback = button.hitTestPoint(5, 5, true);
		var interactiveHits = 0;
		button.addEventListener(MouseEvent.MOUSE_DOWN, function(_:MouseEvent):Void interactiveHits++);
		stage.__onMouse(MouseEvent.MOUSE_DOWN, 5, 5, 0);
		button.visible = false;
		var invisible = button.hitTestPoint(5, 5, true);
		final interactiveNullFallsBack = interactiveHits == 1;
		button.visible = true;
		final checkPress = (x:Float) -> {
			final before = interactiveHits;
			stage.__onMouse(MouseEvent.MOUSE_DOWN, x, 5, 0);
			stage.__onMouse(MouseEvent.MOUSE_UP, x, 5, 0);
			return interactiveHits == before + 1;
		};

		button.mouseEnabled = false;
		final disabledRejected = !checkPress(5);
		button.mouseEnabled = true;

		final maskedObject = filledSprite(5, 5);
		maskedObject.x = 30;
		stage.addChild(maskedObject);
		maskedObject.mask = button;
		final buttonAsMaskRejected = !checkPress(5);
		maskedObject.mask = null;

		final mask = filledSprite(10, 10);
		mask.x = 10;
		stage.addChild(mask);
		button.mask = mask;
		final buttonMaskRejectsOutside = !checkPress(5);
		final buttonMaskAcceptsInside = checkPress(15);
		button.mask = null;

		button.hitTestState = filledSprite(20, 10);
		final explicitTargetIsButton = checkPress(5);
		return {
			nullHitStateFallsBack: fallback,
			interactiveNullFallsBack: interactiveNullFallsBack,
			invisibleRejected: !invisible,
			disabledRejected: disabledRejected,
			buttonAsMaskRejected: buttonAsMaskRejected,
			buttonMaskRejectsOutside: buttonMaskRejectsOutside,
			buttonMaskAcceptsInside: buttonMaskAcceptsInside,
			explicitTargetIsButton: explicitTargetIsButton
		};
	}

	private static function privateBounds(object:DisplayObject, kind:String):Rectangle
	{
		var result = new Rectangle();
		if (kind == "filter") object.__getFilterBounds(result, new Matrix()); else object.__getRenderBounds(result, new Matrix());
		return result;
	}

	private static function firstBitmapFill(data:Vector<IGraphicsData>):GraphicsBitmapFill
	{
		for (item in data) if ((item is GraphicsBitmapFill)) return cast item;
		return null;
	}

	private static function typeNames(data:Vector<IGraphicsData>):Array<String>
	{
		return [for (item in data) Type.getClassName(Type.getClass(item)).split(".").pop()];
	}

	private static function pixels(bitmap:BitmapData):Array<Int>
	{
		var result:Array<Int> = [];
		for (y in 0...bitmap.height) for (x in 0...bitmap.width) result.push(bitmap.getPixel32(x, y));
		return result;
	}

	private static function rect(value:Rectangle):Dynamic
	{
		return {x: value.x, y: value.y, width: value.width, height: value.height};
	}

	private static function filledSprite(width:Float, height:Float):Sprite
	{
		var sprite = new Sprite();
		sprite.graphics.beginFill(0xFFFFFF);
		sprite.graphics.drawRect(0, 0, width, height);
		return sprite;
	}

	private static function createStage():Stage
	{
		var window = ScenarioWindow.create(320, 240, 1.0);
		var stage = new Stage(window, 0xFFFFFF);
		if (Lib.current != null && Lib.current.parent == stage) stage.removeChild(Lib.current);
		return stage;
	}
}
