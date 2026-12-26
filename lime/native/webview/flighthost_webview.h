#ifndef FLIGHTHOST_WEBVIEW_H
#define FLIGHTHOST_WEBVIEW_H

#ifdef __cplusplus
extern "C" {
#endif

/*
	Lime 8.4's web views, over Lime's WebView glue (native/thirdparty/lime/ui) and, on Linux, StageWebView's client,
	which loads its engine, stagewebview-gtk.so, from beside the application as the first view is asked for
	(native/thirdparty/stagewebview). A view is a handle of flighthost_webview_create's. On HashLink the collector
	releases it, as Lime's CFFI pointer is released; elsewhere flighthost_webview_release does. Everything runs on the
	main thread.

	Text is handed over in two steps: a call that gives text keeps it and returns its length, or -1 for none, and
	flighthost_webview_take_text copies it out.
*/

int flighthost_webview_is_supported(void);
/* A view in a child of parent, the window's X11 window, or with a parent of 0, one never shown; null when it cannot be made */
void *flighthost_webview_create(double parent, int x, int y, int width, int height, int flags, const unsigned char *userAgent);
/* Releases a view, closing it first; on HashLink the collector does */
void flighthost_webview_release(void *handle);
/* Copies the text the last call kept, up to length bytes, and returns how many */
int flighthost_webview_take_text(unsigned char *data, int length);
/* The function the engine calls as a page navigates, which may cancel it with flighthost_webview_cancel_navigation */
void flighthost_webview_set_navigation_handler(void (*handler)(void));
void flighthost_webview_cancel_navigation(void);
int flighthost_webview_get_navigation(void);
int flighthost_webview_poll_event(void);
void flighthost_webview_process_events(void);
void flighthost_webview_add_init_script(void *handle, const unsigned char *script);
int flighthost_webview_capture(void *handle);
void flighthost_webview_close(void *handle);
void flighthost_webview_evaluate_java_script(void *handle, const unsigned char *script, int token);
void flighthost_webview_focus(void *handle, int direction);
int flighthost_webview_get_can_go_back(void *handle);
int flighthost_webview_get_can_go_forward(void *handle);
int flighthost_webview_get_id(void *handle);
int flighthost_webview_get_title(void *handle);
int flighthost_webview_get_url(void *handle);
void flighthost_webview_go_back(void *handle);
void flighthost_webview_go_forward(void *handle);
void flighthost_webview_load(void *handle, const unsigned char *url);
void flighthost_webview_load_html(void *handle, const unsigned char *html);
void flighthost_webview_post_message(void *handle, const unsigned char *message);
void flighthost_webview_print_to_pdf(void *handle, const unsigned char *path, const unsigned char *options, int token);
void flighthost_webview_release_focus(void *handle);
void flighthost_webview_reload(void *handle);
void flighthost_webview_set_bounds(void *handle, int x, int y, int width, int height);
void flighthost_webview_set_visible(void *handle, int visible);
void flighthost_webview_stop(void *handle);

#ifdef __cplusplus
}
#endif

#endif
