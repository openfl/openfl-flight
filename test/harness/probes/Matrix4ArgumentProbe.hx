import flight.Geometry;

/** Public Flight-only check for loss of large-arity Single arguments on HL. */
class Matrix4ArgumentProbe
{
	static function main():Void
	{
		var expected = [for (index in 1...17) index];
		var matrix = createMatrix4FromValues(1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16);
		var actual:Array<Float> = [];
		for (column in 0...4)
		{
			for (row in 0...4) actual.push(getMatrix4Element(matrix, row, column));
		}
		freeMatrix4(matrix);
		Sys.println('expected: ' + haxe.Json.stringify(expected));
		Sys.println('actual: ' + haxe.Json.stringify(actual));
		for (index in 0...16)
		{
			if (actual[index] != expected[index])
			{
				Sys.println('FAIL Matrix4 constructor argument ' + index);
				Sys.exit(1);
			}
		}
		Sys.println('PASS Matrix4 constructor arguments');
	}
}
