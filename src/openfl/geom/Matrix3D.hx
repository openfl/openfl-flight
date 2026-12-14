package openfl.geom;

#if !flash
import openfl.Vector;
#if (flight >= "0.6.0")
import flight.Matrix4 as FlightMatrix4;
import flight.Quaternion as FlightQuaternion;
import flight.Vector3 as FlightVector3;
import flight.Vector4 as FlightVector4;
#else
import flight.types.Matrix4 as FlightMatrix4;
import flight.types.Quaternion as FlightQuaternion;
private typedef FlightVector3 = Vector3D;
private typedef FlightVector4 = Vector3D;
#end

/**
	The Matrix3D class represents a transformation matrix that determines the position and
	orientation of a three-dimensional (3D) display object. The matrix can perform
	transformation functions including translation (repositioning along the x, y, and z
	axes), rotation, and scaling (resizing). The Matrix3D class can also perform
	perspective projection, which maps points from the 3D coordinate space to a
	two-dimensional (2D) view.

	A single matrix can combine multiple transformations and apply them at once to a 3D
	display object. For example, a matrix can be applied to 3D coordinates to perform a
	rotation followed by a translation.

	When you explicitly set the `z` property or any of the rotation or scaling properties
	of a display object, a corresponding Matrix3D object is automatically created.

	You can access a 3D display object's Matrix3D object through the `transform.matrix3d`
	property. 2D objects do not have a Matrix3D object.

	The value of the `z` property of a 2D object is zero and the value of its `matrix3D`
	property is `null`.

	**Note:** If the same Matrix3D object is assigned to two different display objects, a
	runtime error is thrown.

	The Matrix3D class uses a 4x4 square matrix: a table of four rows and columns of
	numbers that hold the data for the transformation. The first three rows of the matrix
	hold data for each 3D axis (x,y,z). The translation information is in the last column.
	The orientation and scaling data are in the first three columns. The scaling factors
	are the diagonal numbers in the first three columns. Here is a representation of
	Matrix3D elements:

	![Matrix3D elements](/images/Matrix3Delements.jpg)

	You don't need to understand matrix mathematics to use the Matrix3D class. It offers
	specific methods that simplify the task of transformation and projection, such as the
	`appendTranslation()`, `appendRotation()`, or `interpolateTo()` methods. You also can
	use the `decompose()` and `recompose()` methods or the `rawData` property to access
	the underlying matrix elements.

	Display objects cache their axis rotation properties to have separate rotation for
	each axis and to manage the different combinations of rotations. When a method of a
	Matrix3D object is called to transform a display object, the rotation cache of the
	object is invalidated.
**/
#if !openfl_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
class Matrix3D
{
	/**
		A Number that determines whether a matrix is invertible.

		A Matrix3D object must be invertible. You can use the `determinant` property to make
		sure that a Matrix3D object is invertible. If determinant is zero, an inverse of
		the matrix does not exist. For example, if an entire row or column of a matrix is
		zero or if two rows or columns are equal, the determinant is zero. Determinant is
		also used to solve a series of equations.

		Only a square matrix, like the Matrix3D class, has a determinant.
	**/
	public var determinant(get, never):Float;

	/**
		A Vector3D object that holds the position, the 3D coordinate (x,y,z) of a display
		object within the transformation's frame of reference. The `position` property
		provides immediate access to the translation vector of the display object's
		matrix without needing to decompose and recompose the matrix.

		With the `position` property, you can get and set the translation elements of the
		transformation matrix.
	**/
	public var position(get, set):Vector3D;

	/**
		A Vector of 16 Numbers, where every four elements is a column of a 4x4 matrix.

		An exception is thrown if the `rawData` property is set to a matrix that is not
		invertible. The Matrix3D object must be invertible. If a non-invertible matrix is
		needed, create a subclass of the Matrix3D object.
	**/
	public var rawData:Vector<Float>;

	#if openfljs
	@:noCompletion private static function __init__()
	{
		untyped Object.defineProperties(Matrix3D.prototype, {
			"determinant": {
				get: untyped #if haxe4 js.Syntax.code #else __js__ #end ("function () { return this.get_determinant (); }"),
				set: untyped #if haxe4 js.Syntax.code #else __js__ #end ("function (v) { return this.set_determinant (v); }")
			},
			"position": {
				get: untyped #if haxe4 js.Syntax.code #else __js__ #end ("function () { return this.get_position (); }"),
				set: untyped #if haxe4 js.Syntax.code #else __js__ #end ("function (v) { return this.set_position (v); }")
			},
		});
	}
	#end

	public function new(v:Vector<Float> = null)
	{
		if (v != null && v.length == 16)
		{
			rawData = v.concat();
		}
		else
		{
			rawData = new Vector<Float>([1.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 1.0]);
		}
	}

	/**
		A Vector of 16 Numbers, where every four elements is a column of a 4x4 matrix.

		An exception is thrown if the `rawData` property is set to a matrix that is not
		invertible. The Matrix3D object must be invertible. If a non-invertible matrix is
		needed, create a subclass of the Matrix3D object.
	**/
	public function append(lhs:Matrix3D):Void
	{
		Matrix3DScope.runVoid(scope -> {
			var matrix = __toFlightMatrix4(scope);
			flight.Geometry.appendMatrix4(matrix, scope.matrixSource(matrix), lhs.__toFlightMatrix4(scope));
			__copyFromFlightMatrix4(matrix);
		});
	}

	/**
		Appends an incremental rotation to a Matrix3D object. When the Matrix3D object is
		applied to a display object, the matrix performs the rotation after other
		transformations in the Matrix3D object.

		The display object's rotation is defined by an axis, an incremental degree of
		rotation around the axis, and an optional pivot point for the center of the
		object's rotation. The axis can be any general direction. The common axes are the
		`X_AXIS (Vector3D(1,0,0))`, `Y_AXIS (Vector3D(0,1,0))`, and
		`Z_AXIS (Vector3D(0,0,1))`. In aviation terminology, the rotation about the y axis
		is called yaw. The rotation about the x axis is called pitch. The rotation about
		the z axis is called roll.

		The order of transformation matters. A rotation followed by a translation
		transformation produces a different effect than a translation followed by a
		rotation transformation.

		The rotation effect is not absolute. It is relative to the current position and
		orientation. To make an absolute change to the transformation matrix, use the
		`recompose()` method. The `appendRotation()` method is also different from the
		axis rotation property of the display object, such as `rotationX` property. The
		`rotation` property is always performed before any translation, whereas the
		`appendRotation()` method is performed relative to what is already in the matrix.
		To make sure that you get a similar effect as the display object's axis rotation
		property, use the `prependRotation()` method, which performs the rotation before
		other transformations in the matrix.

		When the `appendRotation()` method's transformation is applied to a Matrix3D object
		of a display object, the cached rotation property values of the display object
		are invalidated.

		One way to have a display object rotate around a specific point relative to its
		location is to set the translation of the object to the specified point, rotate
		the object using the `appendRotation()` method, and translate the object back to
		the original position. In the following example, the myObject 3D display object
		makes a y-axis rotation around the coordinate (10,10,0).

		```haxe
		myObject.z = 1;
		myObject.transform.matrix3D.appendTranslation(10,10,0);
		myObject.transform.matrix3D.appendRotation(1, Vector3D.Y_AXIS);
		myObject.transform.matrix3D.appendTranslation(-10,-10,0);
		```

		@param	degrees	The degree of the rotation.
		@param	axis	The axis or direction of rotation. The usual axes are the
		`X_AXIS (Vector3D(1,0,0))`, `Y_AXIS (Vector3D(0,1,0))`, and
		`Z_AXIS (Vector3D(0,0,1))`. This vector should have a length of one.
		@param	pivotPoint	A point that determines the center of an object's rotation.
		The default pivot point for an object is its registration point.
	**/
	public function appendRotation(degrees:Float, axis:Vector3D, pivotPoint:Vector3D = null):Void
	{
		Matrix3DScope.runVoid(scope -> {
			var matrix = __toFlightMatrix4(scope);
			var normalizedAxis = axis.clone();
			var axisLength = normalizedAxis.normalize();

			if (axisLength == 0)
			{
				var rotation = scope.matrixFromValues(0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1);
				flight.Geometry.appendMatrix4(matrix, scope.matrixSource(matrix), rotation);
			}
			else
			{
				#if (flight >= "0.6.0")
				var nativeAxis = scope.vector4(normalizedAxis);
				// Native FFI uses null; the TypeScript optional parameter expects undefined.
				var nativePivot = pivotPoint == null ? #if js js.Syntax.code("void 0") #else null #end : scope.vector4(pivotPoint);
				flight.Geometry.appendRotationMatrix4(matrix, scope.matrixSource(matrix), degrees * Math.PI / 180, nativeAxis, nativePivot);
				#else
				if (pivotPoint == null)
				{
					flight.Geometry.appendRotationMatrix4(matrix, matrix, degrees * Math.PI / 180, normalizedAxis);
				}
				else
				{
					flight.Geometry.appendRotationMatrix4(matrix, matrix, degrees * Math.PI / 180, normalizedAxis, pivotPoint);
				}
				#end
			}

			__copyFromFlightMatrix4(matrix);
		});
	}

	/**
		Appends an incremental scale change along the x, y, and z axes to a Matrix3D
		object. When the Matrix3D object is applied to a display object, the matrix
		performs the scale changes after other transformations in the Matrix3D object.
		The default scale factor is (1.0, 1.0, 1.0).

		The scale is defined as a set of three incremental changes along the three axes
		(x,y,z). You can multiply each axis with a different number. When the scale
		changes are applied to a display object, the object's size increases or decreases.
		For example, setting the x, y, and z axes to two doubles the size of the object,
		while setting the axes to 0.5 halves the size. To make sure that the scale
		transformation only affects a specific axis, set the other parameters to one. A
		parameter of one means no scale change along the specific axis.

		The `appendScale()` method can be used for resizing as well as for managing
		distortions, such as stretch or contract of a display object, or for zooming in
		and out on a location. Scale transformations are automatically performed during a
		display object's rotation and translation.

		The order of transformation matters. A resizing followed by a translation
		transformation produces a different effect than a translation followed by a
		resizing transformation.

		@param	xScale	A multiplier used to scale the object along the x axis.
		@param	yScale	A multiplier used to scale the object along the y axis.
		@param	zScale	A multiplier used to scale the object along the z axis.
	**/
	public function appendScale(xScale:Float, yScale:Float, zScale:Float):Void
	{
		Matrix3DScope.runVoid(scope -> {
			var matrix = __toFlightMatrix4(scope);
			flight.Geometry.appendScaleMatrix4(matrix, scope.matrixSource(matrix), xScale, yScale, zScale);
			__copyFromFlightMatrix4(matrix);
		});
	}

	/**
		Appends an incremental translation, a repositioning along the x, y, and z axes,
		to a Matrix3D object. When the Matrix3D object is applied to a display object,
		the matrix performs the translation changes after other transformations in the
		Matrix3D object.

		The translation is defined as a set of three incremental changes along the
		three axes (x,y,z). When the transformation is applied to a display object, the
		display object moves from it current location along the x, y, and z axes as
		specified by the parameters. To make sure that the translation only affects a
		specific axis, set the other parameters to zero. A zero parameter means no change
		along the specific axis.

		The translation changes are not absolute. They are relative to the current
		position and orientation of the matrix. To make an absolute change to the
		transformation matrix, use the recompose() method. The order of transformation
		also matters. A translation followed by a rotation transformation produces a
		different effect than a rotation followed by a translation.

		@param	x	An incremental translation along the x axis.
		@param	y	An incremental translation along the y axis.
		@param	z	An incremental translation along the z axis.
	**/
	public function appendTranslation(x:Float, y:Float, z:Float):Void
	{
		Matrix3DScope.runVoid(scope -> {
			var matrix = __toFlightMatrix4(scope);
			flight.Geometry.appendTranslationMatrix4(matrix, scope.matrixSource(matrix), x, y, z);
			__copyFromFlightMatrix4(matrix);
		});
	}

	/**
		Returns a new Matrix3D object that is an exact copy of the current Matrix3D object.

		@returns	A new Matrix3D object that is an exact copy of the current Matrix3D
		object.
	**/
	public function clone():Matrix3D
	{
		return new Matrix3D(rawData.copy());
	}

	/**
		Copies a Vector3D object into specific column of the calling Matrix3D object.

		@param	column	The destination column of the copy.
		@param	vector3D	The Vector3D object from which to copy the data.
	**/
	public function copyColumnFrom(column:Int, vector3D:Vector3D):Void
	{
		Matrix3DScope.runVoid(scope -> {
			if (column >= 0 && column <= 3)
			{
				var matrix = __toFlightMatrix4(scope);
				flight.Geometry.copyMatrix4ColumnFromVector4(matrix, column, scope.vector4(vector3D));
				__copyFromFlightMatrix4(matrix);
			}
		});
	}

	/**
		Copies specific column of the calling Matrix3D object into the Vector3D object.

		@param	column	The column from which to copy the data.
		@param	vector3D	The destination Vector3D object of the copy.
	**/
	public function copyColumnTo(column:Int, vector3D:Vector3D):Void
	{
		Matrix3DScope.runVoid(scope -> {
			if (column >= 0 && column <= 3)
			{
				var result = scope.vector4(vector3D);
				flight.Geometry.copyMatrix4ColumnToVector4(result, column, __toFlightMatrix4(scope));
				scope.copyVector4(vector3D, result);
			}
		});
	}

	/**
		Copies all of the matrix data from the source Matrix3D object into the calling
		Matrix3D object.

		@param	sourceMatrix3D	The Matrix3D object from which to copy the data.
	**/
	public function copyFrom(other:Matrix3D):Void
	{
		rawData = other.rawData.copy();
	}

	/**
		Copies all of the vector data from the source vector object into the calling
		Matrix3D object. The optional `index` parameter allows you to select any starting
		slot in the vector.

		@param	vector	The vector object from which to copy the data.
		@param	index
		@param	transpose
	**/
	public function copyRawDataFrom(vector:Vector<Float>, index:UInt = 0, transpose:Bool = false):Void
	{
		if (transpose)
		{
			this.transpose();
		}

		var length = vector.length - index;

		for (i in 0...length)
		{
			rawData[i] = vector[i + index];
		}

		if (transpose)
		{
			this.transpose();
		}
	}

	/**
		Copies all of the matrix data from the calling Matrix3D object into the
		provided vector. The optional index parameter allows you to select any target
		starting slot in the vector.

		@param	vector	The vector object to which to copy the data.
		@param	index
		@param	transpose
	**/
	public function copyRawDataTo(vector:Vector<Float>, index:UInt = 0, transpose:Bool = false):Void
	{
		if (transpose)
		{
			this.transpose();
		}

		for (i in 0...rawData.length)
		{
			vector[i + index] = rawData[i];
		}

		if (transpose)
		{
			this.transpose();
		}
	}

	/**
		Copies a Vector3D object into specific row of the calling Matrix3D object.

		@param	row	The row from which to copy the data to.
		@param	vector3D	The Vector3D object from which to copy the data.
	**/
	public function copyRowFrom(row:UInt, vector3D:Vector3D):Void
	{
		Matrix3DScope.runVoid(scope -> {
			if (row <= 3)
			{
				var matrix = __toFlightMatrix4(scope);
				flight.Geometry.copyMatrix4RowFromVector4(matrix, row, scope.vector4(vector3D));
				__copyFromFlightMatrix4(matrix);
			}
		});
	}

	/**
		Copies specific row of the calling Matrix3D object into the Vector3D object.

		@param	row	The row from which to copy the data from.
		@param	vector3D	The Vector3D object to copy the data into.
	**/
	public function copyRowTo(row:Int, vector3D:Vector3D):Void
	{
		Matrix3DScope.runVoid(scope -> {
			if (row >= 0 && row <= 3)
			{
				var result = scope.vector4(vector3D);
				flight.Geometry.copyMatrix4RowToVector4(result, row, __toFlightMatrix4(scope));
				scope.copyVector4(vector3D, result);
			}
		});
	}

	/**
		@param	other
	**/
	public function copyToMatrix3D(other:Matrix3D):Void
	{
		other.rawData = rawData.copy();
	}

	@SuppressWarnings("checkstyle:FieldDocComment")
	@:dox(hide) @:noCompletion public static function create2D(x:Float, y:Float, scale:Float = 1, rotation:Float = 0):Matrix3D
	{
		return Matrix3DScope.run(scope -> {
			var theta = rotation * Math.PI / 180.0;
			var c = Math.cos(theta);
			var s = Math.sin(theta);
			var result = new Matrix3D();
			result.__copyFromFlightMatrix4(scope.matrixFrom2D(c * scale, -s * scale, s * scale, c * scale, x, y));
			return result;
		});
	}

	@SuppressWarnings("checkstyle:FieldDocComment")
	@:dox(hide) @:noCompletion public static function createABCD(a:Float, b:Float, c:Float, d:Float, tx:Float, ty:Float):Matrix3D
	{
		return Matrix3DScope.run(scope -> {
			var result = new Matrix3D();
			result.__copyFromFlightMatrix4(scope.matrixFrom2D(a, b, c, d, tx, ty));
			return result;
		});
	}

	@SuppressWarnings("checkstyle:FieldDocComment")
	@:dox(hide) @:noCompletion public static function createOrtho(x0:Float, x1:Float, y0:Float, y1:Float, zNear:Float, zFar:Float):Matrix3D
	{
		return Matrix3DScope.run(scope -> {
			var result = new Matrix3D();
			var matrix = scope.holdMatrix(flight.Geometry.createMatrix4());
			flight.Geometry.setOrthographicMatrix4(matrix, x0, x1, y0, y1, zNear, zFar);
			result.__copyFromFlightMatrix4(matrix);
			return result;
		});
	}

	/**
		Returns the transformation matrix's translation, rotation, and scale settings as
		a Vector of three Vector3D objects. The first Vector3D object holds the
		translation elements. The second Vector3D object holds the rotation elements.
		The third Vector3D object holds the scale elements.

		Some Matrix3D methods, such as the `interpolateTo()` method, automatically
		decompose and recompose the matrix to perform their transformation.

		To modify the matrix's transformation with an absolute parent frame of reference,
		retrieve the settings with the `decompose()` method and make the appropriate
		changes. You can then set the Matrix3D object to the modified transformation
		using the `recompose()` method.

		The `decompose()` method's parameter specifies the orientation style that is
		meant to be used for the transformation. The default orientation is `eulerAngles`,
		which defines the orientation with three separate angles of rotation for each
		axis. The rotations occur consecutively and do not change the axis of each other.
		The display object's axis rotation properties perform Euler Angles orientation
		style transformation. The other orientation style options are `axisAngle` and
		`quaternion`. The Axis Angle orientation uses a combination of an axis and an
		angle to determine the orientation. The axis around which the object is rotated
		is a unit vector that represents a direction. The angle represents the magnitude
		of the rotation about the vector. The direction also determines where a display
		object is facing and the angle determines which way is up. The `appendRotation()`
		and `prependRotation()` methods use the Axis Angle orientation. The `quaternion`
		orientation uses complex numbers and the fourth element of a vector. The three
		axes of rotation (x,y,z) and an angle of rotation (w) represent the orientation.
		The `interpolate()` method uses quaternion.

		@param	orientationStyle	An optional parameter that determines the orientation
		style used for the matrix transformation. The three types of orientation style
		are `eulerAngles` (constant `EULER_ANGLES`), `axisAngle` (constant `AXIS_ANGLE`),
		and `quaternion` (constant `QUATERNION`). For additional information on the
		different orientation style, see the geom.Orientation3D class.
		@returns	A Vector of three Vector3D objects, each holding the translation,
		rotation, and scale settings, respectively.
	**/
	public function decompose(orientationStyle:Orientation3D = EULER_ANGLES):Vector<Vector3D>
	{
		return decomposeToOutput(orientationStyle);
	}

	/**
		Returns the transformation matrix's translation, rotation, and scale settings as
		a Vector of three Vector3D objects. The first Vector3D object holds the
		translation elements. The second Vector3D object holds the rotation elements.
		The third Vector3D object holds the scale elements.

		Some Matrix3D methods, such as the `interpolateTo()` method, automatically
		decompose and recompose the matrix to perform their transformation.

		To modify the matrix's transformation with an absolute parent frame of reference,
		retrieve the settings with the `decompose()` method and make the appropriate
		changes. You can then set the Matrix3D object to the modified transformation
		using the `recompose()` method.

		The `decompose()` method's parameter specifies the orientation style that is
		meant to be used for the transformation. The default orientation is `eulerAngles`,
		which defines the orientation with three separate angles of rotation for each
		axis. The rotations occur consecutively and do not change the axis of each other.
		The display object's axis rotation properties perform Euler Angles orientation
		style transformation. The other orientation style options are `axisAngle` and
		`quaternion`. The Axis Angle orientation uses a combination of an axis and an
		angle to determine the orientation. The axis around which the object is rotated
		is a unit vector that represents a direction. The angle represents the magnitude
		of the rotation about the vector. The direction also determines where a display
		object is facing and the angle determines which way is up. The `appendRotation()`
		and `prependRotation()` methods use the Axis Angle orientation. The `quaternion`
		orientation uses complex numbers and the fourth element of a vector. The three
		axes of rotation (x,y,z) and an angle of rotation (w) represent the orientation.
		The `interpolate()` method uses quaternion.

		@param	orientationStyle	An optional parameter that determines the orientation
		style used for the matrix transformation. The three types of orientation style
		are `eulerAngles` (constant `EULER_ANGLES`), `axisAngle` (constant `AXIS_ANGLE`),
		and `quaternion` (constant `QUATERNION`). For additional information on the
		different orientation style, see the geom.Orientation3D class.
		@param output An optional vector of three Vector3D objects to be used and returned to avoid the runtime creating new objects.
		@returns	A Vector of three Vector3D objects, each holding the translation,
		rotation, and scale settings, respectively.
	**/
	public function decomposeToOutput(orientationStyle:Orientation3D = EULER_ANGLES, ?output:Vector<Vector3D>):Vector<Vector3D>
	{
		return Matrix3DScope.run(scope -> {
			if (output == null)
			{
				output = new Vector<Vector3D>();
			}

			var position = output[0];
			if (position == null)
			{
				position = new Vector3D();
			}

			// Preserve OpenFL's output object ordering, including reuse of caller-supplied
			// vectors, before placing rotation and scale in their documented positions.
			var scale = output[1];
			if (scale == null)
			{
				scale = new Vector3D();
			}

			var rotation = output[2];
			if (rotation == null)
			{
				rotation = new Vector3D();
			}

			var matrix = __toFlightMatrix4(scope);
			var reflected = rawData[0] * (rawData[5] * rawData[10] - rawData[6] * rawData[9])
				- rawData[1] * (rawData[4] * rawData[10] - rawData[6] * rawData[8])
				+ rawData[2] * (rawData[4] * rawData[9] - rawData[5] * rawData[8]) < 0;

			if (reflected)
			{
				// Flight assigns a negative determinant to X, while OpenFL 9.5.2 assigns
				// it to Z. Rotate the normalized basis by PI around Y before decomposing
				// so that Flight yields the OpenFL orientation.
				for (row in 0...3)
				{
					flight.Geometry.setMatrix4Element(matrix, row, 0, -flight.Geometry.getMatrix4Element(matrix, row, 0));
					flight.Geometry.setMatrix4Element(matrix, row, 2, -flight.Geometry.getMatrix4Element(matrix, row, 2));
				}
			}

			var quaternion = scope.quaternion();
			var nativePosition = scope.vector3(position);
			var nativeScale = scope.vector3(scale);
			flight.Geometry.decomposeMatrix4(nativePosition, quaternion, nativeScale, matrix);
			scope.copyVector3(position, nativePosition);
			scope.copyVector3(scale, nativeScale);
			var scaleX = scale.x;
			var scaleY = scale.y;
			var scaleZ = scale.z;
			var m0 = flight.Geometry.getMatrix4Element(matrix, 0, 0) / scaleX;
			var m1 = flight.Geometry.getMatrix4Element(matrix, 1, 0) / scaleX;
			var m2 = flight.Geometry.getMatrix4Element(matrix, 2, 0) / scaleX;
			var m4 = flight.Geometry.getMatrix4Element(matrix, 0, 1) / scaleY;
			var m5 = flight.Geometry.getMatrix4Element(matrix, 1, 1) / scaleY;
			var m6 = flight.Geometry.getMatrix4Element(matrix, 2, 1) / scaleY;
			var m8 = flight.Geometry.getMatrix4Element(matrix, 0, 2) / scaleZ;
			var m9 = flight.Geometry.getMatrix4Element(matrix, 1, 2) / scaleZ;
			var m10 = flight.Geometry.getMatrix4Element(matrix, 2, 2) / scaleZ;

			if (reflected)
			{
				scale.x = -scale.x;
				scale.z = -scale.z;
			}

			switch (orientationStyle)
			{
				case Orientation3D.AXIS_ANGLE:
					rotation.w = Math.acos((m0 + m5 + m10 - 1) / 2);
					var length = Math.sqrt((m6 - m9) * (m6 - m9) + (m8 - m2) * (m8 - m2) + (m1 - m4) * (m1 - m4));
					if (length != 0)
					{
						rotation.x = (m6 - m9) / length;
						rotation.y = (m8 - m2) / length;
						rotation.z = (m1 - m4) / length;
					}
					else
					{
						rotation.x = rotation.y = rotation.z = 0;
					}

				case Orientation3D.QUATERNION:
					rotation.setTo(quaternion.x, quaternion.y, quaternion.z);
					rotation.w = quaternion.w;

				case Orientation3D.EULER_ANGLES:
					rotation.y = Math.asin(-m2);
					if (m2 != 1 && m2 != -1)
					{
						rotation.x = Math.atan2(m6, m10);
						rotation.z = Math.atan2(m1, m0);
					}
					else
					{
						rotation.z = 0;
						rotation.x = Math.atan2(m4, m5);
					}
			}

			output[0] = position;
			output[1] = rotation;
			output[2] = scale;
			return output;
		});
	}

	/**
		Uses the transformation matrix without its translation elements to transform a
		Vector3D object from one space coordinate to another. The returned Vector3D
		object holds the new coordinates after the rotation and scaling transformations
		have been applied. If the `deltaTransformVector()` method applies a matrix that
		only contains a translation transformation, the returned Vector3D is the same as
		the original Vector3D object.

		You can use the `deltaTransformVector()` method to have a display object in one
		coordinate space respond to the rotation transformation of a second display
		object. The object does not copy the rotation; it only changes its position to
		reflect the changes in the rotation. For example, to use the display.Graphics
		API for drawing a rotating 3D display object, you must map the object's rotating
		coordinates to a 2D point. First, retrieve the object's 3D coordinates after each
		rotation, using the `deltaTransformVector()` method. Next, apply the display
		object's `local3DToGlobal()` method to translate the 3D coordinates to 2D points.
		You can then use the 2D points to draw the rotating 3D object.

		**Note:** This method automatically sets the `w` component of the passed Vector3D
		to 0.0.

		@param	v	A Vector3D object holding the coordinates that are going to be
		transformed.
		@returns	Vector3D	A Vector3D object with the transformed coordinates.
	**/
	public function deltaTransformVector(v:Vector3D):Vector3D
	{
		return deltaTransformVectorToOutput(v, null);
	}

	/**
		Uses the transformation matrix without its translation elements to transform a
		Vector3D object from one space coordinate to another. The returned Vector3D
		object holds the new coordinates after the rotation and scaling transformations
		have been applied. If the `deltaTransformVector()` method applies a matrix that
		only contains a translation transformation, the returned Vector3D is the same as
		the original Vector3D object.

		You can use the `deltaTransformVector()` method to have a display object in one
		coordinate space respond to the rotation transformation of a second display
		object. The object does not copy the rotation; it only changes its position to
		reflect the changes in the rotation. For example, to use the display.Graphics
		API for drawing a rotating 3D display object, you must map the object's rotating
		coordinates to a 2D point. First, retrieve the object's 3D coordinates after each
		rotation, using the `deltaTransformVector()` method. Next, apply the display
		object's `local3DToGlobal()` method to translate the 3D coordinates to 2D points.
		You can then use the 2D points to draw the rotating 3D object.

		**Note:** This method automatically sets the `w` component of the passed Vector3D
		to 0.0.

		@param	v	A Vector3D object holding the coordinates that are going to be
		transformed.
		@param output An optional Vector3D object to be used and returned to avoid the runtime creating a new object.
		@returns	Vector3D	A Vector3D object with the transformed coordinates.
	**/
	public function deltaTransformVectorToOutput(v:Vector3D, output:Vector3D):Vector3D
	{
		return Matrix3DScope.run(scope -> {
			if (output == null)
			{
				output = new Vector3D();
			}

			var result = scope.vector4(output);
			flight.Geometry.matrix4TransformVector(result, __toFlightMatrix4(scope), scope.vector4(new Vector3D(v.x, v.y, v.z, 0)));
			scope.copyVector4(output, result);
			return output;
		});
	}

	/**
		Converts the current matrix to an identity or unit matrix. An identity matrix has
		a value of one for the elements on the main diagonal and a value of zero for all
		other elements. The result is a matrix where the rawData value is
		1,0,0,0,0,1,0,0,0,0,1,0,0,0,0,1 and the rotation setting is set to
		`Vector3D(0,0,0)`, the position or translation setting is set to `Vector3D(0,0,0)`,
		and the scale is set to `Vector3D(1,1,1)`. Here is a representation of an
		identity matrix.

		![Identity Matrix](/images/identityMatrix.jpg)

		An object transformed by applying an identity matrix performs no transformation.
		In other words, if a matrix is multiplied by an identity matrix, the result is a
		matrix that is the same as (identical to) the original matrix.
	**/
	public function identity():Void
	{
		rawData = new Vector<Float>([1.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 1.0]);
	}

	/**
		Interpolates the translation, rotation, and scale transformation of one matrix
		toward those of the target matrix.

		The `interpolate()` method avoids some of the unwanted results that can occur
		when using methods such as the display object's axis rotation properties. The
		`interpolate()` method invalidates the cached value of the rotation property of
		the display object and converts the orientation elements of the display object's
		matrix to a quaternion before interpolation. This method guarantees the shortest,
		most efficient path for the rotation. It also produces a smooth, gimbal-lock-free
		rotation. A gimbal lock can occur when using Euler Angles, where each axis is
		handled independently. During the rotation around two or more axes, the axes can
		become aligned, leading to unexpected results. Quaternion rotation avoids the
		gimbal lock.

		Consecutive calls to the `interpolate()` method can produce the effect of a
		display object starting quickly and then slowly approaching another display
		object. For example, if you set the `thisMat` parameter to the returned Matrix3D
		object, the `toMat` parameter to the target display object's associated Matrix3D
		object, and the `percent` parameter to 0.1, the display object moves ten percent
		toward the target object. On subsequent calls or in subsequent frames, the object
		moves ten percent of the remaining 90 percent, then ten percent of the remaining
		distance, and continues until it reaches the target.

		@param	thisMat	The Matrix3D object that is to be interpolated.
		@param	toMat	The target Matrix3D object.
		@param	percent	A value between 0 and 1 that determines the percent the
		`thisMat` Matrix3D object is interpolated toward the target Matrix3D object.
		@returns	A Matrix3D object with elements that place the values of the matrix
		between the original matrix and the target matrix. When the returned matrix is
		applied to the this display object, the object moves the specified percent closer
		to the target object.
	**/
	public static function interpolate(thisMat:Matrix3D, toMat:Matrix3D, percent:Float):Matrix3D
	{
		return interpolateToOutput(thisMat, toMat, percent, null);
	}

	/**
		Interpolates the translation, rotation, and scale transformation of one matrix
		toward those of the target matrix.

		The `interpolate()` method avoids some of the unwanted results that can occur
		when using methods such as the display object's axis rotation properties. The
		`interpolate()` method invalidates the cached value of the rotation property of
		the display object and converts the orientation elements of the display object's
		matrix to a quaternion before interpolation. This method guarantees the shortest,
		most efficient path for the rotation. It also produces a smooth, gimbal-lock-free
		rotation. A gimbal lock can occur when using Euler Angles, where each axis is
		handled independently. During the rotation around two or more axes, the axes can
		become aligned, leading to unexpected results. Quaternion rotation avoids the
		gimbal lock.

		Consecutive calls to the `interpolate()` method can produce the effect of a
		display object starting quickly and then slowly approaching another display
		object. For example, if you set the `thisMat` parameter to the returned Matrix3D
		object, the `toMat` parameter to the target display object's associated Matrix3D
		object, and the `percent` parameter to 0.1, the display object moves ten percent
		toward the target object. On subsequent calls or in subsequent frames, the object
		moves ten percent of the remaining 90 percent, then ten percent of the remaining
		distance, and continues until it reaches the target.

		@param	thisMat	The Matrix3D object that is to be interpolated.
		@param	toMat	The target Matrix3D object.
		@param	percent	A value between 0 and 1 that determines the percent the
		`thisMat` Matrix3D object is interpolated toward the target Matrix3D object.
		@param output An optional Matrix3D object to be used and returned to avoid the runtime creating a new object.
		@returns	A Matrix3D object with elements that place the values of the matrix
		between the original matrix and the target matrix. When the returned matrix is
		applied to the this display object, the object moves the specified percent closer
		to the target object.
	**/
	public static function interpolateToOutput(thisMat:Matrix3D, toMat:Matrix3D, percent:Float, output:Matrix3D):Matrix3D
	{
		return Matrix3DScope.run(scope -> {
			if (output == null)
			{
				output = new Matrix3D();
			}

			var matrix = output.__toFlightMatrix4(scope);
			flight.Geometry.interpolateMatrix4(matrix, thisMat.__toFlightMatrix4(scope), toMat.__toFlightMatrix4(scope), percent);
			output.__copyFromFlightMatrix4(matrix);
			return output;
		});
	}

	/**
		Interpolates this matrix towards the translation, rotation, and scale
		transformations of the target matrix.

		The `interpolateTo()` method avoids the unwanted results that can occur when
		using methods such as the display object's axis rotation properties. The
		`interpolateTo()` method invalidates the cached value of the rotation property of
		the display object and converts the orientation elements of the display object's
		matrix to a quaternion before interpolation. This method guarantees the shortest,
		most efficient path for the rotation. It also produces a smooth, gimbal-lock-free
		rotation. A gimbal lock can occur when using Euler Angles, where each axis is
		handled independently. During the rotation around two or more axes, the axes can
		become aligned, leading to unexpected results. Quaternion rotation avoids the
		gimbal lock.

		**Note:** In case of interpolation, the scaling value of the matrix will reset and
		the matrix will be normalized.

		Consecutive calls to the `interpolateTo()` method can produce the effect of a
		display object starting quickly and then slowly approaching another display
		object. For example, if the percent parameter is set to 0.1, the display object
		moves ten percent toward the target object specified by the `toMat` parameter.
		On subsequent calls or in subsequent frames, the object moves ten percent of the
		remaining 90 percent, then ten percent of the remaining distance, and continues
		until it reaches the target.

		@param	toMat	The target Matrix3D object.
		@param	percent	A value between 0 and 1 that determines the location of the
		display object relative to the target. The closer the value is to 1.0, the closer
		the display object is to its current position. The closer the value is to 0, the
		closer the display object is to the target.
	**/
	public function interpolateTo(toMat:Matrix3D, percent:Float):Void
	{
		Matrix3DScope.runVoid(scope -> {
			var matrix = __toFlightMatrix4(scope);
			flight.Geometry.interpolateMatrix4(matrix, scope.matrixSource(matrix), toMat.__toFlightMatrix4(scope), percent);
			__copyFromFlightMatrix4(matrix);
		});
	}

	/**
		Inverts the current matrix. An inverted matrix is the same size as the original
		but performs the opposite transformation of the original matrix. For example, if
		the original matrix has an object rotate around the x axis in one direction, the
		inverse of the matrix will have the object rotate around the axis in the opposite
		direction. Applying an inverted matrix to an object undoes the transformation
		performed by the original matrix. If a matrix is multiplied by its inverse
		matrix, the result is an identity matrix.

		An inverse of a matrix can be used to divide one matrix by another. The way to
		divide matrix A by matrix B is to multiply matrix A by the inverse of matrix B.
		The inverse matrix can also be used with a camera space. When the camera moves in
		the world space, the object in the world needs to move in the opposite direction
		to transform from the world view to the camera or view space. For example, if the
		camera moves closer, the objects becomes bigger. In other words, if the camera
		moves down the world z axis, the object moves up world z axis.

		The `invert()` method replaces the current matrix with an inverted matrix. If you
		want to invert a matrix without altering the current matrix, first copy the
		current matrix by using the clone() method and then apply the `invert()` method
		to the copy.

		The Matrix3D object must be invertible.

		@returns	Returns `true` if the matrix was successfully inverted.
	**/
	public function invert():Bool
	{
		final determinant = get_determinant();
		final magnitude = Math.abs(determinant);
		if (!(magnitude > 1e-11)) return false;

		// Flight uses a larger singularity cutoff than OpenFL. Keep the usual
		// native operation and use the reference cofactors for the remaining range.
		if (magnitude > 1e-6 && Math.isFinite(magnitude) && Matrix3DScope.run(scope -> {
			final matrix = __toFlightMatrix4(scope);
			if (!flight.Geometry.inverseMatrix4(matrix, scope.matrixSource(matrix))) return false;
			__copyFromFlightMatrix4(matrix);
			return true;
		}))
		{
			return true;
		}

		final d = 1 / determinant;
		var m11:Float = rawData[0];
		var m21:Float = rawData[4];
		var m31:Float = rawData[8];
		var m41:Float = rawData[12];
		var m12:Float = rawData[1];
		var m22:Float = rawData[5];
		var m32:Float = rawData[9];
		var m42:Float = rawData[13];
		var m13:Float = rawData[2];
		var m23:Float = rawData[6];
		var m33:Float = rawData[10];
		var m43:Float = rawData[14];
		var m14:Float = rawData[3];
		var m24:Float = rawData[7];
		var m34:Float = rawData[11];
		var m44:Float = rawData[15];

		rawData[0] = d * (m22 * (m33 * m44 - m43 * m34) - m32 * (m23 * m44 - m43 * m24) + m42 * (m23 * m34 - m33 * m24));
		rawData[1] = -d * (m12 * (m33 * m44 - m43 * m34) - m32 * (m13 * m44 - m43 * m14) + m42 * (m13 * m34 - m33 * m14));
		rawData[2] = d * (m12 * (m23 * m44 - m43 * m24) - m22 * (m13 * m44 - m43 * m14) + m42 * (m13 * m24 - m23 * m14));
		rawData[3] = -d * (m12 * (m23 * m34 - m33 * m24) - m22 * (m13 * m34 - m33 * m14) + m32 * (m13 * m24 - m23 * m14));
		rawData[4] = -d * (m21 * (m33 * m44 - m43 * m34) - m31 * (m23 * m44 - m43 * m24) + m41 * (m23 * m34 - m33 * m24));
		rawData[5] = d * (m11 * (m33 * m44 - m43 * m34) - m31 * (m13 * m44 - m43 * m14) + m41 * (m13 * m34 - m33 * m14));
		rawData[6] = -d * (m11 * (m23 * m44 - m43 * m24) - m21 * (m13 * m44 - m43 * m14) + m41 * (m13 * m24 - m23 * m14));
		rawData[7] = d * (m11 * (m23 * m34 - m33 * m24) - m21 * (m13 * m34 - m33 * m14) + m31 * (m13 * m24 - m23 * m14));
		rawData[8] = d * (m21 * (m32 * m44 - m42 * m34) - m31 * (m22 * m44 - m42 * m24) + m41 * (m22 * m34 - m32 * m24));
		rawData[9] = -d * (m11 * (m32 * m44 - m42 * m34) - m31 * (m12 * m44 - m42 * m14) + m41 * (m12 * m34 - m32 * m14));
		rawData[10] = d * (m11 * (m22 * m44 - m42 * m24) - m21 * (m12 * m44 - m42 * m14) + m41 * (m12 * m24 - m22 * m14));
		rawData[11] = -d * (m11 * (m22 * m34 - m32 * m24) - m21 * (m12 * m34 - m32 * m14) + m31 * (m12 * m24 - m22 * m14));
		rawData[12] = -d * (m21 * (m32 * m43 - m42 * m33) - m31 * (m22 * m43 - m42 * m23) + m41 * (m22 * m33 - m32 * m23));
		rawData[13] = d * (m11 * (m32 * m43 - m42 * m33) - m31 * (m12 * m43 - m42 * m13) + m41 * (m12 * m33 - m32 * m13));
		rawData[14] = -d * (m11 * (m22 * m43 - m42 * m23) - m21 * (m12 * m43 - m42 * m13) + m41 * (m12 * m23 - m22 * m13));
		rawData[15] = d * (m11 * (m22 * m33 - m32 * m23) - m21 * (m12 * m33 - m32 * m13) + m31 * (m12 * m23 - m22 * m13));
		return true;
	}

	/**
		Rotates the display object so that it faces a specified position. This method
		allows for an in-place modification to the orientation. The forward direction
		vector of the display object (the at Vector3D object) points at the specified
		world-relative position. The display object's up direction is specified with the
		up Vector3D object.

		The `pointAt()` method invalidates the cached rotation property value of the
		display object. The method decomposes the display object's matrix and modifies the
		rotation elements to have the object turn to the specified position. It then
		recomposes (updates) the display object's matrix, which performs the
		transformation. If the object is pointing at a moving target, such as a moving
		object's position, then with each subsequent call, the method has the object
		rotate toward the moving target.

		**Note:** If you use the `Matrix3D.pointAt()` method without setting the
		optional parameters, a target object does not face the specified world-relative
		position by default. You need to set the values for at to the -y-axis (0,-1,0)
		and up to the -z axis (0,0,-1).

		@param	pos	The world-relative position of the target object. World-relative
		defines the object's transformation relative to the world space and coordinates,
		where all objects are positioned.
		@param	at	The object-relative vector that defines where the display object is
		pointing. Object-relative defines the object's transformation relative to the
		object space, the object's own frame of reference and coordinate system. Default
		value is the +y axis (0,1,0).
		@param	up	The object-relative vector that defines "up" for the display object.
		If the object is drawn looking down from above, the +z axis is its "up" vector.
		Object-relative defines the object's transformation relative to the object space,
		the object's own frame of reference and coordinate system. Default value is the
		+z-axis (0,0,1).
	**/
	public function pointAt(pos:Vector3D, at:Vector3D = null, up:Vector3D = null):Void
	{
		/**

			TODO: Need to fix this method

			```
			trace ("[0.7071067690849304,0,-0.7071067690849304,0,0.5773502588272095,0.5773502588272095,0.5773502588272095,0,0.40824827551841736,-0.8164965510368347,0.40824827551841736,0,0,0,0,1]");

			var matrix3D = new Matrix3D ();
			matrix3D.pointAt (new Vector3D (2, 2, 2, 2), new Vector3D (0, 1, 0, 0), new Vector3D (0, 0, 1, 0));
			```

			Below is progress toward the solution (I think), the current implementation is broken

			I believe the Flash implementation returns an identity matrix if at and/or up are not normalized

		**/

		// zaxis = normal(Eye - At)
		// xaxis = normal(cross(Up, zaxis))
		// yaxis = cross(zaxis, xaxis)

		// xaxis.x           yaxis.x           zaxis.x          0
		// xaxis.y           yaxis.y           zaxis.y          0
		// xaxis.z           yaxis.z           zaxis.z          0
		// dot(xaxis, eye)   dot(yaxis, eye)   dot(zaxis, eye)  1

		// if (at == null) at = new Vector3D (0, 1, 0);
		// if (up == null) up = new Vector3D (0, 0, 1);

		// var eye = position;
		// var target = pos;

		// // how to include `at`?

		// var zaxis = eye.subtract (target);
		// zaxis.normalize ();
		// // zaxis = zaxis.crossProduct (at);
		// // zaxis.normalize ();

		// var xaxis = up.crossProduct (zaxis);
		// xaxis.normalize ();

		// var yaxis = zaxis.crossProduct (xaxis);

		// var dec = decompose (QUATERNION);

		// rawData[0] = xaxis.x;
		// rawData[1] = xaxis.y;
		// rawData[2] = xaxis.z;
		// rawData[3] = xaxis.dotProduct (eye);

		// rawData[4] = yaxis.x;
		// rawData[5] = yaxis.y;
		// rawData[6] = yaxis.z;
		// rawData[7] = yaxis.dotProduct (eye);

		// rawData[8] = zaxis.x;
		// rawData[9] = zaxis.y;
		// rawData[10] = zaxis.z;
		// rawData[11] = zaxis.dotProduct (eye);

		// rawData[12] = 0;
		// rawData[13] = 0;
		// rawData[14] = 0;
		// rawData[15] = 1.0;

		// var dec2 = decompose (QUATERNION);
		// dec[1] = dec2[1];
		// recompose (dec, QUATERNION);

		// rawData[0] = xaxis.x;
		// rawData[4] = xaxis.y;
		// rawData[8] = xaxis.z;
		// rawData[12] = xaxis.dotProduct (eye);

		// rawData[1] = yaxis.x;
		// rawData[5] = yaxis.y;
		// rawData[9] = yaxis.z;
		// rawData[13] = yaxis.dotProduct (eye);

		// rawData[2] = zaxis.x;
		// rawData[6] = zaxis.y;
		// rawData[10] = zaxis.z;
		// rawData[14] = zaxis.dotProduct (eye);

		// rawData[3] = 0;
		// rawData[7] = 0;
		// rawData[11] = 0;
		// rawData[15] = 1.0;

		/** **/

		if (at == null)
		{
			at = new Vector3D(0, 0, -1);
		}

		if (up == null)
		{
			up = new Vector3D(0, -1, 0);
		}

		var dir = at.subtract(pos);
		var vup = up.clone();
		var right:Vector3D;

		dir.normalize();
		vup.normalize();

		var dir2 = dir.clone();
		dir2.scaleBy(vup.dotProduct(dir));

		vup = vup.subtract(dir2);

		if (vup.length > 0)
		{
			vup.normalize();
		}
		else
		{
			if (dir.x != 0)
			{
				vup = new Vector3D(-dir.y, dir.x, 0);
			}
			else
			{
				vup = new Vector3D(1, 0, 0);
			}
		}

		right = vup.crossProduct(dir);
		right.normalize();

		rawData[0] = right.x;
		rawData[4] = right.y;
		rawData[8] = right.z;
		rawData[12] = 0.0;
		rawData[1] = vup.x;
		rawData[5] = vup.y;
		rawData[9] = vup.z;
		rawData[13] = 0.0;
		rawData[2] = dir.x;
		rawData[6] = dir.y;
		rawData[10] = dir.z;
		rawData[14] = 0.0;
		rawData[3] = pos.x;
		rawData[7] = pos.y;
		rawData[11] = pos.z;
		rawData[15] = 1.0;
	}

	/**
		Prepends a matrix by multiplying the current Matrix3D object by another Matrix3D
		object. The result combines both matrix transformations.

		Matrix multiplication is different from matrix addition. Matrix multiplication is
		not commutative. In other words, A times B is not equal to B times A. With the
		`prepend()` method, the multiplication happens from the right side, meaning the `rhs`
		Matrix3D object is on the right side of the multiplication operator.

		```haxe
		thisMatrix = thisMatrix * rhs
		```

		The modifications made by `prepend()` method are object-space-relative. In other
		words, they are always relative to the object's initial frame of reference.

		The `prepend()` method replaces the current matrix with the prepended matrix. If
		you want to prepend two matrixes without altering the current matrix, first copy
		the current matrix by using the `clone()` method and then apply the `prepend()`
		method to the copy.

		@param	rhs	A right-hand-side of the matrix by which the current Matrix3D is
		multiplied.
	**/
	public function prepend(rhs:Matrix3D):Void
	{
		Matrix3DScope.runVoid(scope -> {
			var matrix = __toFlightMatrix4(scope);
			flight.Geometry.prependMatrix4(matrix, scope.matrixSource(matrix), rhs.__toFlightMatrix4(scope));
			__copyFromFlightMatrix4(matrix);
		});
	}

	/**
		Prepends an incremental rotation to a Matrix3D object. When the Matrix3D object is
		applied to a display object, the matrix performs the rotation before other
		transformations in the Matrix3D object.

		The display object's rotation is defined by an axis, an incremental degree of
		rotation around the axis, and an optional pivot point for the center of the
		object's rotation. The axis can be any general direction. The common axes are the
		`X_AXIS (Vector3D(1,0,0))`, `Y_AXIS (Vector3D(0,1,0))`, and
		`Z_AXIS (Vector3D(0,0,1))`. In aviation terminology, the rotation about the y
		axis is called yaw. The rotation about the x axis is called pitch. The rotation
		about the z axis is called roll.

		The order of transformation matters. A rotation followed by a translation
		transformation produces a different effect than a translation followed by a
		rotation.

		The rotation effect is not absolute. The effect is object-relative, relative to
		the frame of reference of the original position and orientation. To make an
		absolute change to the transformation, use the `recompose()` method.

		When the `prependRotation()` method's transformation is applied to a Matrix3D
		object of a display object, the cached rotation property values of the display
		object are invalidated.

		One way to have a display object rotate around a specific point relative to its
		location is to set the translation of the object to the specified point, rotate
		the object using the `prependRotation()` method, and translate the object back to
		the original position. In the following example, the `myObject` 3D display object
		makes a y-axis rotation around the coordinate (10,10,0).

		```haxe
		myObject.z = 1;
		myObject.transform.matrix3D.prependTranslation(10,10,0);
		myObject.transform.matrix3D.prependRotation(1, Vector3D.Y_AXIS);
		myObject.transform.matrix3D.prependTranslation(-10,-10,0);
		```

		@param	degrees	The degree of rotation.
		@param	axis	The axis or direction of rotation. The usual axes are the
		`X_AXIS (Vector3D(1,0,0))`, `Y_AXIS (Vector3D(0,1,0))`, and
		`Z_AXIS (Vector3D(0,0,1))`. This vector should have a length of one.
		@param	pivotPoint	A point that determines the center of rotation. The default
		pivot point for an object is its registration point.
	**/
	public function prependRotation(degrees:Float, axis:Vector3D, pivotPoint:Vector3D = null):Void
	{
		Matrix3DScope.runVoid(scope -> {
			var matrix = __toFlightMatrix4(scope);
			var normalizedAxis = axis.clone();
			var axisLength = normalizedAxis.normalize();

			if (axisLength == 0)
			{
				var rotation = scope.matrixFromValues(0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1);
				flight.Geometry.prependMatrix4(matrix, scope.matrixSource(matrix), rotation);
			}
			else
			{
				#if (flight >= "0.6.0")
				var nativeAxis = scope.vector4(normalizedAxis);
				// Native FFI uses null; the TypeScript optional parameter expects undefined.
				var nativePivot = pivotPoint == null ? #if js js.Syntax.code("void 0") #else null #end : scope.vector4(pivotPoint);
				flight.Geometry.prependRotationMatrix4(matrix, scope.matrixSource(matrix), degrees * Math.PI / 180, nativeAxis, nativePivot);
				#else
				if (pivotPoint == null)
				{
					flight.Geometry.prependRotationMatrix4(matrix, matrix, degrees * Math.PI / 180, normalizedAxis);
				}
				else
				{
					flight.Geometry.prependRotationMatrix4(matrix, matrix, degrees * Math.PI / 180, normalizedAxis, pivotPoint);
				}
				#end
			}

			__copyFromFlightMatrix4(matrix);
		});
	}

	/**
		Prepends an incremental scale change along the x, y, and z axes to a Matrix3D
		object. When the Matrix3D object is applied to a display object, the matrix
		performs the scale changes before other transformations in the Matrix3D
		object. The changes are object-relative, relative to the frame of reference of
		the original position and orientation. The default scale factor is (1.0, 1.0, 1.0).

		The scale is defined as a set of three incremental changes along the three
		axes (x,y,z). You can multiply each axis with a different number. When the
		scale changes are applied to a display object, the object's size increases or
		decreases. For example, setting the x, y, and z axes to two doubles the size of
		the object, while setting the axes to 0.5 halves the size. To make sure that the
		scale transformation only affects a specific axis, set the other parameters to
		one. A parameter of one means no scale change along the specific axis.

		The `prependScale()` method can be used for resizing as well as for managing
		distortions, such as stretch or contract of a display object. It can also be used
		for zooming in and out on a location. Scale transformations are automatically
		performed during a display object's rotation and translation.

		The order of transformation matters. A resizing followed by a translation
		transformation produces a different effect than a translation followed by a
		resizing transformation.

		@param	xScale	A multiplier used to scale the object along the x axis.
		@param	yScale	A multiplier used to scale the object along the y axis.
		@param	zScale	A multiplier used to scale the object along the z axis.
	**/
	public function prependScale(xScale:Float, yScale:Float, zScale:Float):Void
	{
		Matrix3DScope.runVoid(scope -> {
			var matrix = __toFlightMatrix4(scope);
			flight.Geometry.prependScaleMatrix4(matrix, scope.matrixSource(matrix), xScale, yScale, zScale);
			__copyFromFlightMatrix4(matrix);
		});
	}

	/**
		Prepends an incremental translation, a repositioning along the x, y, and z axes,
		to a Matrix3D object. When the Matrix3D object is applied to a display object,
		the matrix performs the translation changes before other transformations in the
		Matrix3D object.

		Translation specifies the distance the display object moves from its current
		location along the x, y, and z axes. The `prependTranslation()` method sets the
		translation as a set of three incremental changes along the three axes (x,y,z).
		To have a translation change only a specific axis, set the other parameters to
		zero. A zero parameter means no change along the specific axis.

		The translation changes are not absolute. The effect is object-relative,
		relative to the frame of reference of the original position and orientation.
		To make an absolute change to the transformation matrix, use the `recompose()`
		method. The order of transformation also matters. A translation followed by a
		rotation transformation produces a different effect than a rotation followed by
		a translation transformation. When prependTranslation() is used, the display
		object continues to move in the direction it is facing, regardless of the other
		transformations. For example, if a display object was facing toward a positive x
		axis, it continues to move in the direction specified by the
		`prependTranslation()` method, regardless of how the object has been rotated. To
		make translation changes occur after other transformations, use the
		`appendTranslation()` method.

		@param	x	An incremental translation along the x axis.
		@param	y	An incremental translation along the y axis.
		@param	z	An incremental translation along the z axis.
	**/
	public function prependTranslation(x:Float, y:Float, z:Float):Void
	{
		Matrix3DScope.runVoid(scope -> {
			var matrix = __toFlightMatrix4(scope);
			flight.Geometry.prependTranslationMatrix4(matrix, scope.matrixSource(matrix), x, y, z);
			__copyFromFlightMatrix4(matrix);
		});
	}

	/**
		Sets the transformation matrix's translation, rotation, and scale settings. Unlike
		the incremental changes made by the display object's rotation properties or
		Matrix3D object's rotation methods, the changes made by `recompose()` method are
		absolute changes. The `recompose()` method overwrites the matrix's transformation.

		To modify the matrix's transformation with an absolute parent frame of reference,
		retrieve the settings with the decompose() method and make the appropriate
		changes. You can then set the Matrix3D object to the modified transformation
		using the `recompose()` method.

		The `recompose()` method's parameter specifies the orientation style that was
		used for the transformation. The default orientation is eulerAngles, which defines
		the orientation with three separate angles of rotation for each axis. The
		rotations occur consecutively and do not change the axis of each other. The
		display object's axis rotation properties perform Euler Angles orientation style
		transformation. The other orientation style options are axisAngle and quaternion.
		The Axis Angle orientation uses the combination of an axis and an angle to
		determine the orientation. The axis around which the object is rotated is a unit
		vector that represents a direction. The angle represents the magnitude of the
		rotation about the vector. The direction also determines where a display object
		is facing and the angle determines which way is up. The `appendRotation()` and
		`prependRotation()` methods use the Axis Angle orientation. The quaternion
		orientation uses complex numbers and the fourth element of a vector. An
		orientation is represented by the three axes of rotation (x,y,z) and an angle of
		rotation (w). The interpolate() method uses quaternion.

		@param	components	A Vector of three Vector3D objects that replace the Matrix3D
		object's translation, rotation, and scale elements.
		@param	orientationStyle	An optional parameter that determines the orientation
		style used for the matrix transformation. The three types of orientation styles
		are eulerAngles (constant `EULER_ANGLES`), axisAngle (constant `AXIS_ANGLE`), and
		quaternion (constant `QUATERNION`). For additional information on the different
		orientation style, see the geom.Orientation3D class.
		@returns	Returns `false` if any of the Vector3D elements of the components
		Vector do not exist or are `null`.
	**/
	public function recompose(components:Vector<Vector3D>, orientationStyle:Orientation3D = EULER_ANGLES):Bool
	{
		return Matrix3DScope.run(scope -> {
			if (components.length < 3 || components[2].x == 0 || components[2].y == 0 || components[2].z == 0)
			{
				return false;
			}

			identity();

			var rotation = components[1];
			var quaternion = scope.quaternion();

			switch (orientationStyle)
			{
				case Orientation3D.EULER_ANGLES:
					// OpenFL's column-major Euler formula corresponds to Flight's ZYX order.
					// Pass it explicitly because the generated facade also forwards an omitted
					// optional order as null instead of applying Flight's default.
					flight.Geometry.setQuaternionFromEuler(quaternion, rotation.x, rotation.y, rotation.z,
						#if (flight >= "0.6.0" && !js) flight.EulerOrder.ZYX #else "ZYX" #end);

				case Orientation3D.AXIS_ANGLE:
					flight.Geometry.setQuaternionFromAxisAngle(quaternion, scope.vector3(rotation), rotation.w);

				default:
					flight.Geometry.setQuaternion(quaternion, rotation.x, rotation.y, rotation.z, rotation.w);
			}

			var matrix = __toFlightMatrix4(scope);
			flight.Geometry.composeMatrix4(matrix, scope.vector3(components[0]), quaternion, scope.vector3(components[2]));
			__copyFromFlightMatrix4(matrix);
			return true;
		});
	}

	/**
		Uses the transformation matrix to transform a Vector3D object from one space
		coordinate to another. The returned Vector3D object holds the new coordinates
		after the transformation. All the matrix transformations including translation
		are applied to the Vector3D object.

		If the result of the `transformVector()` method was applied to the position of a
		display object, only the display object's position changes. The display object's
		rotation and scale elements remain the same.

		**Note:** This method automatically sets the w component of the passed Vector3D
		to 1.0.

		@param	v	A Vector3D object holding the coordinates that are going to be
		transformed.
		@returns	A Vector3D object with the transformed coordinates.
	**/
	public function transformVector(v:Vector3D):Vector3D
	{
		return transformVectorToOutput(v, null);
	}

	/**
		Uses the transformation matrix to transform a Vector3D object from one space
		coordinate to another. The returned Vector3D object holds the new coordinates
		after the transformation. All the matrix transformations including translation
		are applied to the Vector3D object.

		If the result of the `transformVector()` method was applied to the position of a
		display object, only the display object's position changes. The display object's
		rotation and scale elements remain the same.

		**Note:** This method automatically sets the w component of the passed Vector3D
		to 1.0.

		@param	v	A Vector3D object holding the coordinates that are going to be
		transformed.
		@param output An optional Vector3D object to be used and returned to
					  avoid the runtime creating a new object.
		@returns	A Vector3D object with the transformed coordinates.
	**/
	public function transformVectorToOutput(v:Vector3D, output:Vector3D):Vector3D
	{
		return Matrix3DScope.run(scope -> {
			if (output == null)
			{
				output = new Vector3D();
			}

			var result = scope.vector4(output);
			flight.Geometry.matrix4TransformVector(result, __toFlightMatrix4(scope), scope.vector4(new Vector3D(v.x, v.y, v.z, 1)));
			scope.copyVector4(output, result);
			return output;
		});
	}

	/**
		Uses the transformation matrix to transform a Vector of Numbers from one
		coordinate space to another. The `tranformVectors()` method reads every three
		Numbers in the `vin` Vector object as a 3D coordinate (x,y,z) and places a
		transformed 3D coordinate in the `vout` Vector object. All the matrix
		transformations including translation are applied to the `vin` Vector object.
		You can use the `transformVectors()` method to render and transform a 3D object
		as a mesh. A mesh is a collection of vertices that defines the shape of the object.

		@param	vin	A Vector of Floats, where every three Numbers are a 3D coordinate
		(x,y,z) that is going to be transformed.
		@param	vout	A Vector of Floats, where every three Numbers are a 3D
		transformed coordinate (x,y,z).
	**/
	public function transformVectors(vin:Vector<Float>, vout:Vector<Float>):Void
	{
		Matrix3DScope.runVoid(scope -> {
			var matrix = __toFlightMatrix4(scope);
			var input = scope.vector3(new Vector3D());
			var output = scope.vector3(new Vector3D());

			var i = 0;
			while (i + 3 <= vin.length)
			{
				#if (flight >= "0.6.0")
				flight.Geometry.setVector3(input, vin[i], vin[i + 1], vin[i + 2]);
				#else
				input.setTo(vin[i], vin[i + 1], vin[i + 2]);
				#end
				flight.Geometry.matrix4TransformPoint(output, matrix, input);
				vout[i] = output.x;
				vout[i + 1] = output.y;
				vout[i + 2] = output.z;
				i += 3;
			}
		});
	}

	/**
		Converts the current Matrix3D object to a matrix where the rows and columns are
		swapped. For example, if the current Matrix3D object's rawData contains the
		following 16 numbers, `1,2,3,4,11,12,13,14,21,22,23,24,31,32,33,34`, the
		`transpose()` method reads every four elements as a row and turns the rows into
		columns. The result is a matrix with the rawData of:
		`1,11,21,31,2,12,22,32,3,13,23,33,4,14,24,34`.

		The `transpose()` method replaces the current matrix with a transposed matrix.
		If you want to transpose a matrix without altering the current matrix, first copy
		the current matrix by using the `clone()` method and then apply the `transpose()`
		method to the copy.

		An orthogonal matrix is a square matrix whose transpose is equal to its inverse.
	**/
	public function transpose():Void
	{
		// The Flight web Matrix4 stores Float32 values. Swapping rawData in place preserves every public Float.
		for (column in 1...4)
		{
			for (row in 0...column)
			{
				var first = column * 4 + row;
				var second = row * 4 + column;
				var value = rawData[first];
				rawData[first] = rawData[second];
				rawData[second] = value;
			}
		}
	}

	@:noCompletion private function __copyFromFlightMatrix4(matrix:FlightMatrix4):Void
	{
		for (column in 0...4)
		{
			for (row in 0...4)
			{
				rawData[column * 4 + row] = flight.Geometry.getMatrix4Element(matrix, row, column);
			}
		}
	}

	@:noCompletion private function __toFlightMatrix4(scope:Matrix3DScope):FlightMatrix4
	{
		return scope.matrixFromValues(rawData[0], rawData[1], rawData[2], rawData[3], rawData[4], rawData[5], rawData[6], rawData[7], rawData[8],
			rawData[9], rawData[10], rawData[11], rawData[12], rawData[13], rawData[14], rawData[15]);
	}

	@:noCompletion private static function __getAxisRotation(x:Float, y:Float, z:Float, degrees:Float):Matrix3D
	{
		return Matrix3DScope.run(scope -> {
			var result = new Matrix3D();
			var matrix = result.__toFlightMatrix4(scope);
			flight.Geometry.rotateMatrix4(matrix, scope.matrixSource(matrix), scope.vector3(new Vector3D(x, y, z)), degrees * Math.PI / 180);
			result.__copyFromFlightMatrix4(matrix);
			return result;
		});
	}

	// Getters & Setters
	private function get_determinant():Float
	{
		return (rawData[0] * rawData[5] - rawData[4] * rawData[1]) * (rawData[10] * rawData[15] - rawData[14] * rawData[11])
			- (rawData[0] * rawData[9] - rawData[8] * rawData[1]) * (rawData[6] * rawData[15] - rawData[14] * rawData[7])
			+ (rawData[0] * rawData[13] - rawData[12] * rawData[1]) * (rawData[6] * rawData[11] - rawData[10] * rawData[7])
			+ (rawData[4] * rawData[9] - rawData[8] * rawData[5]) * (rawData[2] * rawData[15] - rawData[14] * rawData[3])
			- (rawData[4] * rawData[13] - rawData[12] * rawData[5]) * (rawData[2] * rawData[11] - rawData[10] * rawData[3])
			+ (rawData[8] * rawData[13] - rawData[12] * rawData[9]) * (rawData[2] * rawData[7] - rawData[6] * rawData[3]);
	}

	private function get_position():Vector3D
	{
		return new Vector3D(rawData[12], rawData[13], rawData[14]);
	}

	private function set_position(val:Vector3D):Vector3D
	{
		rawData[12] = val.x;
		rawData[13] = val.y;
		rawData[14] = val.z;
		return val;
	}
}

@:unreflective
private class Matrix3DScope
{
	#if (flight >= "0.6.0")
	private var releases:Array<Void->Void> = [];
	#else
	private static var legacy = new Matrix3DScope();
	#end

	private function new() {}

	public static inline function runVoid(operation:Matrix3DScope->Void):Void
	{
		run(scope -> {
			operation(scope);
			return true;
		});
	}

	public static function run<T>(operation:Matrix3DScope->T):T
	{
		#if (flight >= "0.6.0")
		var scope = new Matrix3DScope();
		var result:T;
		try
		{
			result = operation(scope);
		}
		catch (error:Dynamic)
		{
			scope.close();
			throw error;
		}
		scope.close();
		return result;
		#else
		return operation(legacy);
		#end
	}

	#if (flight >= "0.6.0")
	private function close():Void
	{
		while (releases.length > 0) releases.pop()();
	}
	#end

	public function holdMatrix(value:FlightMatrix4):FlightMatrix4
	{
		#if (flight >= "0.6.0")
		releases.push(() -> flight.Geometry.freeMatrix4(value));
		#end
		return value;
	}

	public function matrixSource(value:FlightMatrix4):FlightMatrix4
	{
		#if (flight >= "0.6.0")
		// The FFI receives distinct writable and read-only Rust borrows.
		return holdMatrix(flight.Geometry.cloneMatrix4(value));
		#else
		return value;
		#end
	}

	public inline function matrixFromValues(m00:Float, m01:Float, m02:Float, m03:Float, m10:Float, m11:Float, m12:Float, m13:Float,
		m20:Float, m21:Float, m22:Float, m23:Float, m30:Float, m31:Float, m32:Float, m33:Float):FlightMatrix4
	{
		#if (flight >= "0.6.0")
		return holdMatrix(flight.Geometry.createMatrix4FromValues(m00, m01, m02, m03, m10, m11, m12, m13, m20, m21, m22, m23, m30, m31, m32, m33));
		#else
		return flight.Geometry.createMatrix4(m00, m01, m02, m03, m10, m11, m12, m13, m20, m21, m22, m23, m30, m31, m32, m33);
		#end
	}

	public inline function matrixFrom2D(a:Float, b:Float, c:Float, d:Float, tx:Float, ty:Float):FlightMatrix4
	{
		#if (flight >= "0.6.0")
		return holdMatrix(flight.Geometry.createMatrix4From2d(a, b, c, d, tx, ty));
		#else
		return flight.Geometry.createMatrix4From2D(a, b, c, d, tx, ty);
		#end
	}

	public function quaternion():FlightQuaternion
	{
		#if (flight >= "0.6.0")
		var value = flight.Geometry.createQuaternion(0, 0, 0, 1);
		releases.push(() -> value.free());
		return value;
		#else
		return flight.Geometry.createQuaternion();
		#end
	}

	public function vector3(source:Vector3D):FlightVector3
	{
		#if (flight >= "0.6.0")
		var value = flight.Geometry.createVector3(source.x, source.y, source.z);
		releases.push(() -> value.free());
		return value;
		#else
		return source;
		#end
	}

	public function vector4(source:Vector3D):FlightVector4
	{
		#if (flight >= "0.6.0")
		var value = flight.Geometry.createVector4(source.x, source.y, source.z, source.w);
		releases.push(() -> value.free());
		return value;
		#else
		return source;
		#end
	}

	public function copyVector3(out:Vector3D, source:FlightVector3):Void
	{
		#if (flight >= "0.6.0")
		out.x = source.x;
		out.y = source.y;
		out.z = source.z;
		#end
	}

	public function copyVector4(out:Vector3D, source:FlightVector4):Void
	{
		#if (flight >= "0.6.0")
		out.x = source.x;
		out.y = source.y;
		out.z = source.z;
		out.w = source.w;
		#end
	}
}
#else
typedef Matrix3D = flash.geom.Matrix3D;
#end
