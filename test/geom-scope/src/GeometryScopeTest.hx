import openfl.geom.Matrix;
import openfl.geom.Point;
import openfl.geom.Rectangle;
import openfl.geom._internal.FlightGeometryScope;

/**
	A geom call that throws gives back the Flight values it took: catching a null operand's error a thousand times
	leaves this thread's scope as it was, with no call left open and no value added.
**/
class GeometryScopeTest
{
	static function main()
	{
		var failures = 0;
		function check(name:String, ok:Bool, detail:String)
		{
			Sys.println((ok ? "PASS " : "FAIL ") + name + " " + detail);
			if (!ok) failures++;
		}

		// Warm every path once, so the scope holds what one call of each needs
		final m = new Matrix(1, 0, 0, 1, 2, 3);
		m.concat(new Matrix(2, 0, 0, 2, 0, 0));
		m.translate(1, 1);
		m.rotate(0.5);
		m.scale(2, 2);
		m.invert();
		m.transformPoint(new Point(1, 1));
		new Rectangle(0, 0, 4, 4).intersection(new Rectangle(2, 2, 4, 4));
		final before = FlightGeometryScope.stats();

		final operations:Array<{name:String, run:Void->Void}> = [
			{name: "Matrix.concat(null)", run: () -> new Matrix().concat(null)},
			{name: "Matrix.transformPoint(null)", run: () -> new Matrix().transformPoint(null)},
			{name: "Matrix.deltaTransformPoint(null)", run: () -> new Matrix().deltaTransformPoint(null)},
			{name: "Matrix.copyFrom(null)", run: () -> new Matrix().copyFrom(null)},
			{name: "Rectangle.intersection(null)", run: () -> new Rectangle(0, 0, 1, 1).intersection(null)},
			{name: "Rectangle.union(null)", run: () -> new Rectangle(0, 0, 1, 1).union(null)},
			{name: "Rectangle.containsRect(null)", run: () -> new Rectangle(0, 0, 1, 1).containsRect(null)},
			{name: "Point.add(null)", run: () -> new Point().add(null)}
		];
		for (operation in operations)
		{
			var thrown = 0;
			for (i in 0...1000)
			{
				try
				{
					operation.run();
				}
				catch (e:Dynamic)
				{
					thrown++;
				}
			}
			final after = FlightGeometryScope.stats();
			check(operation.name, after.open == 0 && after.values <= before.values,
				'threw $thrown of 1000; open calls ${after.open}, values ${before.values} -> ${after.values}');
		}

		// The scope still works after the errors
		final r = new Matrix(1, 0, 0, 1, 2, 3);
		r.translate(1, 1);
		check("Matrix.translate after errors", r.tx == 3 && r.ty == 4, 'tx ${r.tx} ty ${r.ty}');

		Sys.println(failures == 0 ? "GEOMETRY_SCOPE PASS" : 'GEOMETRY_SCOPE FAIL $failures');
		Sys.exit(failures == 0 ? 0 : 1);
	}
}
