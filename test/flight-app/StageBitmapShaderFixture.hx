import openfl.display.Bitmap;
import openfl.display.BitmapData;
import openfl.display.DisplayObjectContainer;
import openfl.display.DisplayObjectShader;
import openfl.display.Shape;
import openfl.display.Sprite;
import openfl.display3D.Context3DTextureFilter;
import openfl.geom.Rectangle;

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
		final ownShader = new BitmapOverlayFixtureShader();
		final overlay = new BitmapData(8, 8, false, 0xFF0000FF);
		overlay.fillRect(new Rectangle(4, 0, 4, 8), 0xFFF08000);
		ownShader.overlay.input = overlay;
		ownShader.overlay.filter = Context3DTextureFilter.NEAREST;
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
	public function new()
	{
		super();
	}
}

private class BitmapOverlayFixtureShader extends DisplayObjectShader
{
	@:glVertexSource("#pragma header
		void main() {
			#pragma body
			openfl_TextureCoordv.x = 1.0 - openfl_TextureCoordv.x;
		}")
	@:glFragmentSource("#pragma header
		uniform sampler2D overlay;
		void main() {
			float alpha = texture2D(openfl_Texture, openfl_TextureCoordv).a * openfl_Alphav;
			gl_FragColor = vec4(texture2D(overlay, openfl_TextureCoordv).rgb * alpha, alpha);
		}")
	public function new()
	{
		super();
	}
}
