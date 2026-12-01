import flight.FlightNode;
import flight.Clip.createClipRegionFromRectangle;
import flight.Clip.freeClipRegionRef;
import flight.Geometry.createMatrix;
import flight.Geometry.createRectangle;
import flight.Geometry.freeMatrix;
import flight.Geometry.freeRectangle;
import flight.Interaction.getNodeTabIndex;
import flight.Interaction.isNodeFocusable;
import flight.Interaction.setNodeFocusable;
import flight.Interaction.setNodeTabIndex;
import flight.Node.addNodeChildAt;
import flight.Node.getNodeChildAt;
import flight.Node.getNodeWorldMatrix;
import flight.Node.invalidateNodeAppearance;
import flight.Node.removeNodeChild;
import flight.Node.setNodeChildIndex;
import flight.Node.setNodeLocalMatrix;
import flight.Scene2D.createSprite;
import flight.Scene2D.setNode2dClip;
import flight.Shape.createShape;

/** Verifies the FlightNode operations used at the display-list boundary with explicit handle ownership. */
class NativeDisplayNodes {
	static function main():Void {
		var parent = createSprite();
		var otherParent = createSprite();
		var sprite = createSprite();
		var shape = createShape();

		FlightNode.freeNullable(addNodeChildAt(parent, sprite, 0));
		FlightNode.freeNullable(addNodeChildAt(parent, shape, 1));
		setNodeChildIndex(parent, shape, 0);
		var child = getNodeChildAt(parent, 0);
		var reordered = FlightNode.same(child, shape);
		FlightNode.freeNullable(child);

		FlightNode.freeNullable(removeNodeChild(parent, shape));
		FlightNode.freeNullable(addNodeChildAt(otherParent, shape, 0));
		child = getNodeChildAt(otherParent, 0);
		var reparented = FlightNode.same(child, shape);
		FlightNode.freeNullable(child);

		var parentMatrix = createMatrix(1, 0, 0, 1, 10, 20);
		var childMatrix = createMatrix(1, 0, 0, 1, 3, 4);
		setNodeLocalMatrix(otherParent, parentMatrix);
		setNodeLocalMatrix(shape, childMatrix);
		freeMatrix(parentMatrix);
		freeMatrix(childMatrix);
		var world = getNodeWorldMatrix(shape);
		var transformed = world.tx == 13 && world.ty == 24;
		freeMatrix(world);

		shape.name = "Shape";
		shape.node2dAlpha = 0.5;
		shape.node2dVisible = false;
		invalidateNodeAppearance(shape);
		var appearance = shape.name == "Shape" && shape.node2dAlpha == 0.5 && !shape.node2dVisible;

		var rectangle = createRectangle(1, 2, 3, 4);
		var clip:flight.ClipRegion = createClipRegionFromRectangle(rectangle);
		freeRectangle(rectangle);
		var assignedClip = setNode2dClip(shape, clip);
		freeClipRegionRef(clip);
		var clearedClip = setNode2dClip(shape, null);

		setNodeFocusable(sprite, true);
		setNodeTabIndex(sprite, 7);
		var tabMetadata = isNodeFocusable(sprite) && getNodeTabIndex(sprite) == 7;

		FlightNode.freeNullable(removeNodeChild(otherParent, shape));
		var detached = getNodeChildAt(otherParent, 0);
		var detachedAndAlive = detached == null && shape.name == "Shape";
		FlightNode.freeNullable(detached);
		shape.free();
		sprite.free();
		otherParent.free();
		parent.free();

		if (!(reordered && reparented && transformed && appearance && assignedClip && clearedClip && tabMetadata && detachedAndAlive))
			throw 'Native display node mismatch: reorder=$reordered reparent=$reparented transform=$transformed appearance=$appearance clip=$assignedClip/$clearedClip tab=$tabMetadata detached=$detachedAndAlive';
		Sys.println("PASS NativeDisplayNodes");
	}
}
