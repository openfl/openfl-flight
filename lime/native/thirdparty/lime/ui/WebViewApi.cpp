// C entry points over Lime 8.4.0-rc.1's WebView, in place of its CFFI bindings (WebViewBindings.cpp), for lime-flight's
// host (native/webview). Text is handed over in two steps: a call keeps it and gives its length, and
// lime_webview_take_text copies it out. As Lime's bindings give null for empty text, which ends a poll, empty text is
// a length of -1. Everything here runs on the main thread.
#include <ui/WebView.h>
#include <stdint.h>
#include <string.h>
#include <string>

using namespace lime;


#if !defined (__linux__) || defined (__ANDROID__)
// Lime's SDLWebViewStub.cpp, where no engine is carried
namespace lime {

	WebView* WebView::Create (void* window, int x, int y, int width, int height, int flags, const char* userAgent) { return 0; }
	bool WebView::IsSupported () { return false; }
	std::string WebView::PollEvent () { return std::string (); }
	void WebView::ProcessEvents () {}
	void WebView::CancelNavigation () {}
	std::string WebView::GetNavigation () { return std::string (); }
	void WebView::SetNavigationHandler (void (*handler) ()) {}

}
#endif


static std::string text;

static int KeepText (const std::string& value) {

	text = value;
	return text.empty () ? -1 : (int)text.size ();

}


extern "C" {

	int lime_webview_take_text (unsigned char* data, int length) {

		int count = (int)text.size () < length ? (int)text.size () : length;
		if (data && count > 0) memcpy (data, text.data (), count);
		text.clear ();
		return count;

	}


	int lime_webview_is_supported (void) {

		return WebView::IsSupported () ? 1 : 0;

	}


	// parent is the window's X11 window, or 0 for a view that is never shown
	void* lime_webview_create (double parent, int x, int y, int width, int height, int flags, const char* userAgent) {

		return WebView::Create ((void*)(uintptr_t)parent, x, y, width, height, flags, userAgent);

	}


	// The handle was collected
	void lime_webview_release (void* handle) {

		((WebView*)handle)->Release ();

	}


	void lime_webview_add_init_script (void* handle, const char* script) {

		((WebView*)handle)->AddInitScript (script ? script : "");

	}


	void lime_webview_cancel_navigation (void) {

		WebView::CancelNavigation ();

	}


	int lime_webview_capture (void* handle) {

		return KeepText (((WebView*)handle)->Capture ());

	}


	void lime_webview_close (void* handle) {

		((WebView*)handle)->Close ();

	}


	void lime_webview_evaluate_java_script (void* handle, const char* script, int token) {

		((WebView*)handle)->EvaluateJavaScript (script ? script : "", token);

	}


	void lime_webview_focus (void* handle, int direction) {

		((WebView*)handle)->Focus (direction);

	}


	int lime_webview_get_can_go_back (void* handle) {

		return ((WebView*)handle)->GetCanGoBack () ? 1 : 0;

	}


	int lime_webview_get_can_go_forward (void* handle) {

		return ((WebView*)handle)->GetCanGoForward () ? 1 : 0;

	}


	int lime_webview_get_id (void* handle) {

		return ((WebView*)handle)->GetID ();

	}


	int lime_webview_get_navigation (void) {

		return KeepText (WebView::GetNavigation ());

	}


	int lime_webview_get_title (void* handle) {

		return KeepText (((WebView*)handle)->GetTitle ());

	}


	int lime_webview_get_url (void* handle) {

		return KeepText (((WebView*)handle)->GetURL ());

	}


	void lime_webview_go_back (void* handle) {

		((WebView*)handle)->GoBack ();

	}


	void lime_webview_go_forward (void* handle) {

		((WebView*)handle)->GoForward ();

	}


	void lime_webview_load (void* handle, const char* url) {

		((WebView*)handle)->Load (url ? url : "");

	}


	void lime_webview_load_html (void* handle, const char* html) {

		((WebView*)handle)->LoadHTML (html ? html : "");

	}


	int lime_webview_poll_event (void) {

		return KeepText (WebView::PollEvent ());

	}


	void lime_webview_post_message (void* handle, const char* message) {

		((WebView*)handle)->PostToPage (message ? message : "");

	}


	// options: pageWidth, pageHeight, marginTop, marginRight, marginBottom, marginLeft, scale, landscape,
	// printBackground and repeatTableHeaders, as doubles
	void lime_webview_print_to_pdf (void* handle, const char* path, const double* options, int token) {

		WebViewPDFOptions pdf;
		pdf.pageWidth = options[0];
		pdf.pageHeight = options[1];
		pdf.marginTop = options[2];
		pdf.marginRight = options[3];
		pdf.marginBottom = options[4];
		pdf.marginLeft = options[5];
		pdf.scale = options[6];
		pdf.landscape = options[7] != 0;
		pdf.printBackground = options[8] != 0;
		pdf.repeatTableHeaders = options[9] != 0;
		((WebView*)handle)->PrintToPDF (path ? path : "", &pdf, token);

	}


	void lime_webview_process_events (void) {

		WebView::ProcessEvents ();

	}


	void lime_webview_release_focus (void* handle) {

		((WebView*)handle)->ReleaseFocus ();

	}


	void lime_webview_reload (void* handle) {

		((WebView*)handle)->Reload ();

	}


	void lime_webview_set_bounds (void* handle, int x, int y, int width, int height) {

		((WebView*)handle)->SetBounds (x, y, width, height);

	}


	void lime_webview_set_navigation_handler (void (*handler) ()) {

		WebView::SetNavigationHandler (handler);

	}


	void lime_webview_set_visible (void* handle, int visible) {

		((WebView*)handle)->SetVisible (visible != 0);

	}


	void lime_webview_stop (void* handle) {

		((WebView*)handle)->Stop ();

	}

}
