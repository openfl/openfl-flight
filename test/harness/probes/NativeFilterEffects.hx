class NativeFilterEffects
{
	static function main():Void
	{
		final shadow:flight.InnerShadowEffect = cast flight.Effects.createInnerShadowEffect();
		if (shadow == null) throw new haxe.Exception("Flight could not create an inner-shadow effect.");
		flight.Effects.freeInnerShadowEffectRef(shadow);

		final convolution:flight.ConvolutionEffect = cast flight.Effects.createConvolutionEffect();
		if (convolution == null) throw new haxe.Exception("Flight could not create a convolution effect.");
		var updated:Bool;
		try
		{
			final originalWidth = convolution.matrixX;
			final originalHeight = convolution.matrixY;
			convolution.matrixX = originalWidth + 2;
			convolution.matrixY = originalHeight + 4;
			updated = convolution.matrixX == originalWidth + 2 && convolution.matrixY == originalHeight + 4;
		}
		catch (error:haxe.Exception)
		{
			flight.Effects.freeConvolutionEffectRef(convolution);
			throw error;
		}
		flight.Effects.freeConvolutionEffectRef(convolution);

		if (!updated) throw new haxe.Exception("Flight did not retain the convolution dimensions.");
		Sys.println("FLIGHT_FILTER_EFFECTS_OK");
	}
}
