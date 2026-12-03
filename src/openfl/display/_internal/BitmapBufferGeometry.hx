package openfl.display._internal;

import openfl.geom.Rectangle;

/** The OpenFL Stage3D quad and scale-nine vertex layout. **/
@:noCompletion
class BitmapBufferGeometry
{
	public static inline var STRIDE = 14;

	public static function indices(grid:Rectangle):Array<UInt>
	{
		final horizontal = grid != null && grid.width != 0;
		final vertical = grid != null && grid.height != 0;
		final layout = vertexLayout(horizontal, vertical);
		final result:Array<UInt> = [];
		for (row in 0...layout.length - 1)
		{
			for (column in 0...layout[0].length - 1)
			{
				final topLeft = layout[row][column];
				final topRight = layout[row][column + 1];
				final bottomLeft = layout[row + 1][column];
				final bottomRight = layout[row + 1][column + 1];
				result.push(bottomRight);
				result.push(bottomLeft);
				result.push(topRight);
				result.push(topRight);
				result.push(bottomLeft);
				result.push(topLeft);
			}
		}
		return result;
	}

	public static function vertices(width:Int, height:Int, grid:Rectangle, displayWidth:Float, displayHeight:Float, scaleX:Float,
			scaleY:Float):Array<Float>
	{
		final horizontal = grid != null && grid.width != 0;
		final vertical = grid != null && grid.height != 0;
		final layout = vertexLayout(horizontal, vertical);
		final columns = horizontal
			? [0.0, grid.x / scaleX, (displayWidth - (width - grid.right)) / scaleX, width]
			: [0.0, vertical ? displayWidth / scaleX : width];
		final rows = vertical
			? [0.0, grid.y / scaleY, (displayHeight - (height - grid.bottom)) / scaleY, height]
			: [0.0, horizontal ? displayHeight / scaleY : height];
		#if openfl_power_of_two
		final textureWidth = powerOfTwo(width);
		final textureHeight = powerOfTwo(height);
		#else
		final textureWidth = width;
		final textureHeight = height;
		#end
		final u = horizontal ? [0.0, grid.x / textureWidth, grid.right / textureWidth, width / textureWidth] : [0.0, width / textureWidth];
		final v = vertical ? [0.0, grid.y / textureHeight, grid.bottom / textureHeight, height / textureHeight] : [0.0, height / textureHeight];
		final result:Array<Float> = [for (_ in 0...(layout.length * layout[0].length * STRIDE)) 0.0];

		for (row in 0...layout.length)
		{
			for (column in 0...layout[row].length)
			{
				final offset = layout[row][column] * STRIDE;
				result[offset] = columns[column];
				result[offset + 1] = rows[row];
				result[offset + 3] = u[column];
				result[offset + 4] = v[row];
			}
		}
		return result;
	}

	private static function vertexLayout(horizontal:Bool, vertical:Bool):Array<Array<Int>>
	{
		if (horizontal && vertical) return [[3, 2, 5, 7], [1, 0, 4, 6], [9, 8, 10, 11], [13, 12, 14, 15]];
		if (horizontal) return [[3, 2, 5, 7], [1, 0, 4, 6]];
		if (vertical) return [[3, 2], [1, 0], [5, 4], [7, 6]];
		return [[3, 2], [1, 0]];
	}

	#if openfl_power_of_two
	private static function powerOfTwo(size:Int):Int
	{
		var result = 1;
		while (result < size) result <<= 1;
		return result;
	}
	#end
}
