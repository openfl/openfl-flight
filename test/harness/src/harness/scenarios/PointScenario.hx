package harness.scenarios;

import openfl.geom.Point;

class PointScenario {
	public static function run():Dynamic {
		var point = new Point(3, 4);
		var added = point.add(new Point(-1, 2));
		var subtracted = point.subtract(new Point(1, 1));
		var normalized = point.clone();
		normalized.normalize(10);
		var offset = new Point(-2, 7);
		offset.offset(5, -3);
		var set = new Point();
		set.setTo(8, -6);
		var copied = new Point();
		copied.copyFrom(set);
		var first = new Point(2, 6);
		var second = new Point(10, -2);
		var zero = new Point();
		zero.normalize(-5);

		var alias = new Point(3, 4);
		var aliasResult = alias.addToOutput(alias, alias);
		var aliasedSum = coordinates(alias);
		var sameOutput = aliasResult == alias;
		alias.subtractToOutput(alias, alias);

		var interpolated = second.clone();
		Point.interpolateToOutput(first, interpolated, 1.5, interpolated);

		var precise = new Point(16777217, 0.1);
		var rounded = new Point(16777216, 0.1);
		var preciseSum = precise.addToOutput(new Point(2, 0), null);

		return {
			point: coordinates(point),
			length: point.length,
			add: coordinates(added),
			subtract: coordinates(subtracted),
			distanceFromOrigin: Point.distance(point, new Point()),
			distanceKnownPoints: Point.distance(new Point(1, 2), new Point(4, 6)),
			interpolate: {
				midpoint: coordinates(Point.interpolate(first, second, 0.5)),
				firstEndpoint: coordinates(Point.interpolate(first, second, 1)),
				secondEndpoint: coordinates(Point.interpolate(first, second, 0))
			},
			polar: coordinates(Point.polar(5, 0)),
			normalizeToTen: coordinates(normalized),
			offset: coordinates(offset),
			setTo: coordinates(set),
			copyFrom: coordinates(copied),
			edgeCases: {
				zeroNormalized: coordinates(zero),
				aliasedSum: aliasedSum,
				aliasedDifference: coordinates(alias),
				sameOutput: sameOutput,
				aliasedExtrapolation: coordinates(interpolated),
				nullableOutput: preciseSum != precise,
				exactSum: preciseSum.x == 16777219 && preciseSum.y == 0.1,
				exactDistance: Point.distance(precise, rounded) == 1,
				distinguishesFloat32Neighbors: !precise.equals(rounded)
			},
			stringFormat: point.toString(),
			equals: {
				same: point.equals(new Point(3, 4)),
				different: point.equals(new Point(4, 3)),
				nullPoint: point.equals(null)
			}
		};
	}

	private static function coordinates(point:Point):Dynamic {
		return {
			x: point.x,
			y: point.y
		};
	}
}
