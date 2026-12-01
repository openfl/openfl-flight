package harness.scenarios;

import openfl.Vector;
import openfl.display.*;
import openfl.geom.Matrix;

class GraphicsValuesScenario
{
	public static function run():Dynamic
	{
		final path = new GraphicsPath(null, null, GraphicsPathWinding.NON_ZERO);
		path.moveTo(1, 2);
		path.lineTo(3, 4);
		path.curveTo(5, 6, 7, 8);
		path.cubicCurveTo(9, 10, 11, 12, 13, 14);
		path.wideMoveTo(15, 16);
		path.wideLineTo(17, 18);

		final solid = new GraphicsSolidFill(0xabcdef, 0.75);
		final stroke = new GraphicsStroke(2, true, LineScaleMode.NONE, CapsStyle.SQUARE, JointStyle.BEVEL, 4, solid);
		final matrix = new Matrix(1, 0, 0, 1, 12, 14);
		final gradient = new GraphicsGradientFill(GradientType.RADIAL, [0, 0xffffff], [0.5, 1], [0, 255], matrix,
			SpreadMethod.REFLECT, InterpolationMethod.LINEAR_RGB, 0.25);
		final vertices = Vector.ofArray([0.0, 0.0, 1.0, 0.0, 0.0, 1.0]);
		final triangles = new GraphicsTrianglePath(vertices, Vector.ofArray([0, 1, 2]), null, TriangleCulling.POSITIVE);
		final end:IGraphicsData = new GraphicsEndFill();

		return {
			path: {commands: [for (v in path.commands) v], data: [for (v in path.data) v], winding: Std.string(path.winding)},
			solid: {color: solid.color, alpha: solid.alpha},
			stroke: {
				thickness: stroke.thickness, pixelHinting: stroke.pixelHinting, caps: Std.string(stroke.caps),
				joints: Std.string(stroke.joints), scaleMode: Std.string(stroke.scaleMode), miterLimit: stroke.miterLimit, retainsFill: stroke.fill == solid
			},
			gradient: {
				type: Std.string(gradient.type), colors: gradient.colors, alphas: gradient.alphas, ratios: gradient.ratios,
				retainsMatrix: gradient.matrix == matrix, spread: Std.string(gradient.spreadMethod),
				interpolation: Std.string(gradient.interpolationMethod), focalPointRatio: gradient.focalPointRatio
			},
			triangles: {
				vertices: [for (v in triangles.vertices) v], indices: [for (v in triangles.indices) v], uvIsNull: triangles.uvtData == null,
				culling: Std.string(triangles.culling)
			},
			endIsFill: Std.isOfType(end, IGraphicsFill),
			enums: {
				blendMode: [for (value in [
					BlendMode.ADD, BlendMode.ALPHA, BlendMode.DARKEN,
					BlendMode.DIFFERENCE, BlendMode.ERASE, BlendMode.HARDLIGHT,
					BlendMode.INVERT, BlendMode.LAYER, BlendMode.LIGHTEN,
					BlendMode.MULTIPLY, BlendMode.NORMAL, BlendMode.OVERLAY,
					BlendMode.SCREEN, BlendMode.SHADER, BlendMode.SUBTRACT
				]) Std.string(value)],
				stageAlign: [for (value in [
					StageAlign.BOTTOM, StageAlign.BOTTOM_LEFT, StageAlign.BOTTOM_RIGHT,
					StageAlign.LEFT, StageAlign.RIGHT, StageAlign.TOP,
					StageAlign.TOP_LEFT, StageAlign.TOP_RIGHT
				]) Std.string(value)],
				stageScaleMode: [for (value in [
					StageScaleMode.EXACT_FIT, StageScaleMode.NO_BORDER, StageScaleMode.NO_SCALE,
					StageScaleMode.SHOW_ALL
				]) Std.string(value)],
				stageQuality: [for (value in [
					StageQuality.BEST, StageQuality.HIGH, StageQuality.LOW,
					StageQuality.MEDIUM
				]) Std.string(value)],
				pixelSnapping: [for (value in [PixelSnapping.ALWAYS, PixelSnapping.AUTO, PixelSnapping.NEVER]) Std.string(value)],
				lineScaleMode: [for (value in [
					LineScaleMode.HORIZONTAL, LineScaleMode.NONE, LineScaleMode.NORMAL,
					LineScaleMode.VERTICAL
				]) Std.string(value)],
				capsStyle: [for (value in [CapsStyle.NONE, CapsStyle.ROUND, CapsStyle.SQUARE]) Std.string(value)],
				jointStyle: [for (value in [JointStyle.BEVEL, JointStyle.MITER, JointStyle.ROUND]) Std.string(value)],
				gradientType: [for (value in [GradientType.LINEAR, GradientType.RADIAL]) Std.string(value)],
				spreadMethod: [for (value in [SpreadMethod.PAD, SpreadMethod.REFLECT, SpreadMethod.REPEAT]) Std.string(value)],
				interpolationMethod: [for (value in [InterpolationMethod.LINEAR_RGB, InterpolationMethod.RGB]) Std.string(value)],
				triangleCulling: [for (value in [
					TriangleCulling.NEGATIVE, TriangleCulling.NONE, TriangleCulling.POSITIVE
				]) Std.string(value)],
				graphicsPathCommand: [for (value in [
					GraphicsPathCommand.CUBIC_CURVE_TO, GraphicsPathCommand.CURVE_TO, GraphicsPathCommand.LINE_TO,
					GraphicsPathCommand.MOVE_TO, GraphicsPathCommand.NO_OP, GraphicsPathCommand.WIDE_LINE_TO,
					GraphicsPathCommand.WIDE_MOVE_TO
				]) Std.string(value)],
				graphicsPathWinding: [for (value in [GraphicsPathWinding.EVEN_ODD, GraphicsPathWinding.NON_ZERO]) Std.string(value)],
				bitmapDataChannel: [for (value in [
					BitmapDataChannel.ALPHA, BitmapDataChannel.BLUE, BitmapDataChannel.GREEN,
					BitmapDataChannel.RED
				]) Std.string(value)]
			}
		};
	}
}
