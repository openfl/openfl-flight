import openfl.display.Bitmap;
import openfl.display.BitmapData;
import openfl.display.DisplayObjectContainer;
import openfl.display.DisplayObjectShader;
import openfl.display.Shape;
import openfl.display.Sprite;

class StageBitmapShaderFixture
{
	public final parent = new Sprite();
	public final explicit:Bitmap;
	private final inheritedShader = new BitmapFixtureShader();

	public function new(root:DisplayObjectContainer, x:Float, y:Float)
	{
		parent.x = x;
		parent.y = y;
		setParentTint([1, 0, 0]);
		root.addChild(parent);

		final image = new BitmapData(8, 8, false, 0xFF00CC44);
		parent.addChild(new Bitmap(image));
		explicit = new Bitmap(image);
		explicit.x = 12;
		final ownShader = new BitmapFixtureShader();
		ownShader.tint.value = [0, 0, 1];
		explicit.shader = ownShader;
		parent.addChild(explicit);

		final intermediate = new Sprite();
		intermediate.x = 24;
		intermediate.addChild(new Bitmap(image));
		parent.addChild(intermediate);
		final shape = new Shape();
		shape.graphics.beginFill(0x00CC44);
		shape.graphics.drawRect(36, 0, 8, 8);
		shape.graphics.endFill();
		parent.addChild(shape);
	}

	public function setParentTint(tint:Array<Float>):Void
	{
		inheritedShader.tint.value = tint;
		if (parent.shader != inheritedShader) parent.shader = inheritedShader;
	}
}

private class BitmapFixtureShader extends DisplayObjectShader
{
	@:glFragmentSource("#pragma header
		uniform vec3 tint;
		void main() {
			float alpha = texture2D(openfl_Texture, openfl_TextureCoordv).a * openfl_Alphav;
			gl_FragColor = vec4(tint * alpha, alpha);
		}")
	public function new() super();
}
