package harness.scenarios;

import openfl.display.Sprite;
import openfl.geom.ColorTransform;
import openfl.geom.Matrix;
import openfl.geom.Matrix3D;

class WholeTransformAssignmentScenario
{
	public static function run():Dynamic
	{
		final source = new Sprite();
		final matrix3D = new Matrix3D();
		matrix3D.appendTranslation(12, -7, 3);
		source.transform.matrix3D = matrix3D;
		source.transform.colorTransform = new ColorTransform(0.5, 0.75, 1, 0.25);
		final target = new Sprite();
		target.x = 47;
		target.y = -9;
		target.alpha = 0.8;
		final targetTransform = target.transform;
		target.transform = source.transform;
		final assigned3D = {
			matrix2D: target.transform.matrix != null,
			matrix3D: target.transform.matrix3D != null,
			position: [target.x, target.y],
			alpha: target.alpha,
			color: [target.transform.colorTransform.redMultiplier, target.transform.colorTransform.alphaMultiplier]
		};

		target.transform.matrix3D = matrix3D;
		source.transform.matrix = new Matrix(2, 0, 0, 3, 21, 29);
		target.transform = source.transform;
		final assigned2DTo3D = {
			matrix2D: target.transform.matrix != null,
			matrix3D: target.transform.matrix3D != null,
			position: [target.x, target.y],
			scale: [target.scaleX, target.scaleY]
		};

		target.transform.matrix = new Matrix();
		target.transform.colorTransform = new ColorTransform(0.5, 0.75, 1, 0.6);
		target.alpha = 0.8;
		target.cacheAsBitmap = true;
		target.transform = source.transform;
		final assigned2DToCached = {
			matrix2D: target.transform.matrix != null,
			matrix3D: target.transform.matrix3D != null,
			position: [target.x, target.y],
			alpha: target.alpha,
			colorAlpha: target.transform.colorTransform.alphaMultiplier
		};
		return {
			assigned3D: assigned3D,
			assigned2DTo3D: assigned2DTo3D,
			assigned2DToCached: assigned2DToCached,
			keepsTargetTransform: target.transform == targetTransform
		};
	}
}
