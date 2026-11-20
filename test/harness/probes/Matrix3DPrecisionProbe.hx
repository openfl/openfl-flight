import openfl.geom.Matrix3D;
import openfl.geom.Utils3D;
import openfl.geom.Vector3D;

/** Standalone exact Float parity check for Flight ask 3. */
class Matrix3DPrecisionProbe
{
	static function main():Void
	{
		var matrix = new Matrix3D();
		matrix.appendTranslation(0.1, 0, 0);
		var translationX = matrix.rawData[12];
		var projectedX = Utils3D.projectVector(matrix, new Vector3D()).x;
		var translationReport = 'appendTranslation.rawData[12]: expected 0.1, got $translationX, exact=${translationX == 0.1}';
		var projectionReport = 'Utils3D.projectVector.x: expected 0.1, got $projectedX, exact=${projectedX == 0.1}';
		#if js
		trace(translationReport);
		trace(projectionReport);
		if (translationX != 0.1 || projectedX != 0.1) throw "Matrix3D precision mismatch";
		#else
		Sys.println(translationReport);
		Sys.println(projectionReport);
		if (translationX != 0.1 || projectedX != 0.1) Sys.exit(1);
		#end
	}
}
