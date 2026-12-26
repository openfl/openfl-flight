package lime.media.openal._internal;

import lime._internal.flight.AudioVoice;
import lime._internal.flight.HostSignal;
import lime.math.Vector4;
import lime.media.openal.AL;

/** Listener and environment settings for one OpenAL context. **/
@:noCompletion
class Listener
{
	public final position = new Vector4();
	public final velocity = new Vector4();
	public final forward = new Vector4(0, 0, -1);
	public final up = new Vector4(0, 1, 0);
	public final right = new Vector4(1, 0, 0);
	public final changed = new HostSignal<Listener>();
	public final closing = new HostSignal<Listener>();
	public var gain:Float = 1;
	#if openfl_flight_desktop_audio_direct_filter
	public var metersPerUnit:Float = 1;
	#end
	public var distanceModel:Int = AL.INVERSE_DISTANCE_CLAMPED;
	public var sourceDistanceModelEnabled = false;
	public var dopplerFactor:Float = 1;
	public var dopplerVelocity:Float = 1;
	public var speedOfSound:Float = 343.3;
	public var suspended = false;

	public function new() {}

	public function updateSpatial():Void
	{
		if (!suspended) changed.dispatch(this);
	}

	public function close():Void
	{
		changed.clear();
		try
		{
			closing.dispatch(this);
		}
		catch (error:haxe.Exception)
		{
			closing.clear();
			throw error;
		}
		closing.clear();
	}

	public function setOrientation(values:Array<Float>):Void
	{
		forward.setTo(values[0], values[1], values[2]);
		up.setTo(values[3], values[4], values[5]);
		forward.crossProduct(up, right);
		if (right.normalize() == 0) right.setTo(1, 0, 0);
	}

	public function attenuation(distance:Float, reference:Float, maximum:Float, rolloff:Float, ?model:Int):Float
	{
		final selected = model ?? distanceModel;
		if (selected == AL.NONE || rolloff == 0) return 1;
		distance = modelDistance(distance, reference, maximum, selected);
		return switch (selected)
		{
			case AL.INVERSE_DISTANCE, AL.INVERSE_DISTANCE_CLAMPED:
				final divisor = reference + rolloff * (distance - reference);
				divisor > 0 ? reference / divisor : 1;
			case AL.LINEAR_DISTANCE, AL.LINEAR_DISTANCE_CLAMPED:
				maximum == reference ? 1 : Math.max(0, 1 - rolloff * (distance - reference) / (maximum - reference));
			case AL.EXPONENT_DISTANCE, AL.EXPONENT_DISTANCE_CLAMPED:
				distance > 0 && reference > 0 ? Math.pow(distance / reference, -rolloff) : 1;
			default: 1;
		}
	}

	private function modelDistance(distance:Float, reference:Float, maximum:Float, model:Int):Float
	{
		return switch (model)
		{
			case AL.NONE: reference;
			case AL.INVERSE_DISTANCE_CLAMPED, AL.LINEAR_DISTANCE_CLAMPED, AL.EXPONENT_DISTANCE_CLAMPED:
				maximum < reference ? reference : Math.min(maximum, Math.max(reference, distance));
			default: distance;
		}
	}

	#if openfl_flight_desktop_audio_direct_filter
	public function airGain(distance:Float, reference:Float, maximum:Float, rolloff:Float, factor:Float, model:Int):Float
	{
		if (factor == 0 || rolloff == 0) return 1;
		final effectiveDistance = modelDistance(distance, reference, maximum, model);
		if (effectiveDistance <= reference) return 1;
		final meters = (effectiveDistance - reference) * rolloff * metersPerUnit;
		// The EFX high-frequency absorption rate is 0.05 dB per effective metre.
		return Math.pow(10, -0.05 / 20 * meters * factor);
	}
	#end

	public function pitchScale(direction:Vector4, sourceVelocity:Vector4, relative:Bool):Float
	{
		final speed = speedOfSound * dopplerVelocity;
		if (speed <= 0 || dopplerFactor == 0) return 1;
		final listenerSpeed = relative ? 0 : velocity.dotProduct(direction) * dopplerFactor;
		final sourceSpeed = sourceVelocity == null ? 0 : sourceVelocity.dotProduct(direction) * dopplerFactor;
		if (sourceSpeed == listenerSpeed) return 1;
		// Keep the denominator and numerator positive at the speed of sound.
		final minimum = speed * 1e-6;
		return Math.max(minimum, speed + listenerSpeed) / Math.max(minimum, speed + sourceSpeed);
	}

	#if openfl_flight_desktop_audio
	public function directionTo(source:Vector4, relative:Bool, result:Vector4):Float
	{
		result.copyFrom(source);
		if (!relative) result.decrementBy(position);
		return result.normalize();
	}

	public function mixMono(voice:AudioVoice, sourceGain:Float, direction:Vector4, relative:Bool):Void
	{
		final azimuth = relative ? direction.x : direction.dotProduct(right);
		final balance = Math.max(-1, Math.min(1, azimuth));
		final left = Math.sqrt((1 - balance) * 0.5);
		final right = Math.sqrt((1 + balance) * 0.5);
		// Encode equal-power stereo gains in Flight's gain and linear balance controls.
		final pan = balance >= 0 ? 1 - left / right : right / left - 1;
		voice.setGainAndPan(sourceGain * Math.max(left, right), pan);
	}
	#end
}
