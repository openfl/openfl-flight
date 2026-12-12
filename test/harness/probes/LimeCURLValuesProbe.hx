import lime.net.curl.CURLCode;
import lime.net.curl.CURLInfo;
import lime.net.curl.CURLMultiCode;
import lime.net.curl.CURLMultiOption;
import lime.net.curl.CURLOption;
import lime.net.curl.CURLVersion;

class LimeCURLValuesProbe
{
	static function main():Void
	{
		#if harness_capture
		trace(harness.CaptureProvenance.requireReference());
		#end
		final unsupported:UInt = CURLCode.UNSUPPORTED_PROTOCOL;
		final status:CURLCode = unsupported;
		final option:CURLOption = 10002;
		final multiStatus:Int = CURLMultiCode.CALL_MULTI_PERFORM;
		if (status != CURLCode.UNSUPPORTED_PROTOCOL || unsupported != 1 || multiStatus != -1 || option != CURLOption.URL)
			throw "Incorrect cURL code or option.";
		if ((CURLInfo.RESPONSE_CODE : Int) != 0x200002 || (CURLInfo.TOTAL_TIME : Int) != 0x300003
			|| (CURLInfo.SIZE_DOWNLOAD_T : Int) != 0x600008)
			throw "Incorrect cURL information type.";
		if ((CURLOption.WRITEFUNCTION : Int) != 20011 || (CURLMultiOption.MAX_TOTAL_CONNECTIONS : Int) != 13
			|| (CURLVersion.FOURTH : Int) != 3)
			throw "Incorrect cURL callback, multi option, or version.";
		#if js
		js.Browser.document.body.dataset.flightApp = "pass";
		#else
		Sys.println("PASS Lime cURL value types and integer conversions");
		#end
	}
}
