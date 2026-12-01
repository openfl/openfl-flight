package harness.scenarios;

import openfl.filters.*;

class FilterValuesScenario
{
	public static function run():Dynamic
	{
		final filter = new BitmapFilter();
		return {
			baseCloneIsDistinct: filter.clone() != filter,
			bevel: checkBevelFilter(),
			blur: checkBlurFilter(),
			colorMatrix: checkColorMatrixFilter(),
			convolution: checkConvolutionFilter(),
			dropShadow: checkDropShadowFilter(),
			glow: checkGlowFilter()
		};
	}

	static function checkBevelFilter():Dynamic
	{
		final value = new BevelFilter();
		final defaults = captureBevel(value);
		value.blurX = -3;
		value.highlightAlpha = 2;
		value.shadowAlpha = -1;
		final clone = cast(value.clone(), BevelFilter);
		return {defaults: defaults, mutated: captureBevel(value), clone: captureBevel(clone), cloneIsDistinct: clone != value};
	}

	static function captureBevel(value:BevelFilter):Dynamic
	{
		return {
			blurX: value.blurX, blurY: value.blurY, distance: value.distance, angle: value.angle,
			highlightColor: value.highlightColor, highlightAlpha: value.highlightAlpha, shadowColor: value.shadowColor, shadowAlpha: value.shadowAlpha,
			quality: value.quality, strength: value.strength, type: value.type, knockout: value.knockout
		};
	}

	static function checkBlurFilter():Dynamic
	{
		final value = new BlurFilter();
		final defaults = captureBlur(value);
		value.blurX = -3;
		value.blurY = 300;
		value.quality = 5;
		final clone = cast(value.clone(), BlurFilter);
		return {defaults: defaults, mutated: captureBlur(value), clone: captureBlur(clone), cloneIsDistinct: clone != value};
	}

	static function captureBlur(value:BlurFilter):Dynamic
	{
		return {
			blurX: value.blurX, blurY: value.blurY, quality: value.quality
		};
	}

	static function checkColorMatrixFilter():Dynamic
	{
		final value = new ColorMatrixFilter();
		final defaults = captureColorMatrix(value);
		value.matrix = [1.0, 2, 3, 4];
		final clone = cast(value.clone(), ColorMatrixFilter);
		return {defaults: defaults, mutated: captureColorMatrix(value), clone: captureColorMatrix(clone), cloneIsDistinct: clone != value};
	}

	static function captureColorMatrix(value:ColorMatrixFilter):Dynamic
	{
		return {
			matrix: value.matrix
		};
	}

	static function checkConvolutionFilter():Dynamic
	{
		final value = new ConvolutionFilter();
		final defaults = captureConvolution(value);
		value.matrix = [1.0, 2, 3, 4, 5, 6, 7, 8, 9];
		value.matrixX = 3;
		value.matrixY = 3;
		value.divisor = 2;
		final clone = cast(value.clone(), ConvolutionFilter);
		return {defaults: defaults, mutated: captureConvolution(value), clone: captureConvolution(clone), cloneIsDistinct: clone != value};
	}

	static function captureConvolution(value:ConvolutionFilter):Dynamic
	{
		return {
			alpha: value.alpha, bias: value.bias, clamp: value.clamp, color: value.color,
			divisor: value.divisor, matrix: value.matrix, matrixX: value.matrixX, matrixY: value.matrixY,
			preserveAlpha: value.preserveAlpha
		};
	}

	static function checkDropShadowFilter():Dynamic
	{
		final value = new DropShadowFilter();
		final defaults = captureDropShadow(value);
		value.blurX = -3;
		value.angle = -45;
		value.alpha = 2;
		value.quality = 5;
		final clone = cast(value.clone(), DropShadowFilter);
		return {defaults: defaults, mutated: captureDropShadow(value), clone: captureDropShadow(clone), cloneIsDistinct: clone != value};
	}

	static function captureDropShadow(value:DropShadowFilter):Dynamic
	{
		return {
			alpha: value.alpha, angle: value.angle, blurX: value.blurX, blurY: value.blurY,
			color: value.color, distance: value.distance, hideObject: value.hideObject, inner: value.inner,
			knockout: value.knockout, quality: value.quality, strength: value.strength
		};
	}

	static function checkGlowFilter():Dynamic
	{
		final value = new GlowFilter();
		final defaults = captureGlow(value);
		value.blurX = -3;
		value.alpha = 2;
		value.quality = 5;
		final clone = cast(value.clone(), GlowFilter);
		return {defaults: defaults, mutated: captureGlow(value), clone: captureGlow(clone), cloneIsDistinct: clone != value};
	}

	static function captureGlow(value:GlowFilter):Dynamic
	{
		return {
			alpha: value.alpha, blurX: value.blurX, blurY: value.blurY, color: value.color,
			inner: value.inner, knockout: value.knockout, quality: value.quality, strength: value.strength
		};
	}
}
