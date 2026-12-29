import lime.media.AudioManager;
import lime.media.openal.AL;
import lime.media.openal.ALC;

/**
	An application build defines lime-openalsoft and not lime-openal (stock defines both; lime-flight leaves lime-openal
	out, as playback stays on Flight's mixer). The OpenAL Soft parts of Lime's API compile and answer in that build:
	the AL_SOFT_direct_channels names, OpenAL Soft's strings, and Lime's own context.
**/
class OpenALSoftDefineProbe
{
	static function main():Void
	{
		var failures = 0;
		function check(name:String, ok:Bool, detail:String):Void
		{
			Sys.println((ok ? "PASS " : "FAIL ") + name + " " + detail);
			if (!ok) failures++;
		}
		#if lime_openalsoft
		check("lime_openalsoft is defined", true, "");
		#else
		check("lime_openalsoft is defined", false, "");
		#end
		#if lime_openal
		check("lime_openal stays undefined", false, "");
		#else
		check("lime_openal stays undefined", true, "");
		#end
		#if lime_openalsoft
		check("AL_SOFT_direct_channels names", AL.DIRECT_CHANNELS_SOFT == 0x1033 && AL.DROP_UNMATCHED_SOFT == 1
			&& AL.REMIX_UNMATCHED_SOFT == 2, "");
		#end
		AudioManager.init();
		if (ALC.getCurrentContext() == null)
		{
			Sys.println("SKIP no audio output here, so OpenAL's strings were not read");
		}
		else
		{
			check("vendor", AL.getString(AL.VENDOR) == "OpenAL Community", AL.getString(AL.VENDOR));
			check("renderer", AL.getString(AL.RENDERER) == "OpenAL Soft", AL.getString(AL.RENDERER));
			check("version", StringTools.startsWith(AL.getString(AL.VERSION), "1.1 ALSOFT "), AL.getString(AL.VERSION));
		}
		AudioManager.shutdown();
		Sys.println(failures == 0 ? "OPENALSOFT_DEFINE PASS" : 'OPENALSOFT_DEFINE FAIL $failures');
		Sys.exit(failures == 0 ? 0 : 1);
	}
}
