#include "flighthost_webview.h"

#include <stdlib.h>

#ifdef OPENFL_HASHLINK
#define HL_NAME(name) flighthost_webview_##name
#include <hl.h>
#endif

/* Lime's WebView (native/thirdparty/lime/ui/WebViewApi.cpp) */
extern int lime_webview_take_text(unsigned char *data, int length);
extern int lime_webview_is_supported(void);
extern void *lime_webview_create(double parent, int x, int y, int width, int height, int flags, const char *userAgent);
extern void lime_webview_release(void *view);
extern void lime_webview_set_navigation_handler(void (*handler)(void));
extern void lime_webview_cancel_navigation(void);
extern int lime_webview_get_navigation(void);
extern int lime_webview_poll_event(void);
extern void lime_webview_process_events(void);
extern void lime_webview_add_init_script(void *view, const char *script);
extern int lime_webview_capture(void *view);
extern void lime_webview_close(void *view);
extern void lime_webview_evaluate_java_script(void *view, const char *script, int token);
extern void lime_webview_focus(void *view, int direction);
extern int lime_webview_get_can_go_back(void *view);
extern int lime_webview_get_can_go_forward(void *view);
extern int lime_webview_get_id(void *view);
extern int lime_webview_get_title(void *view);
extern int lime_webview_get_url(void *view);
extern void lime_webview_go_back(void *view);
extern void lime_webview_go_forward(void *view);
extern void lime_webview_load(void *view, const char *url);
extern void lime_webview_load_html(void *view, const char *html);
extern void lime_webview_post_message(void *view, const char *message);
extern void lime_webview_print_to_pdf(void *view, const char *path, const double *options, int token);
extern void lime_webview_release_focus(void *view);
extern void lime_webview_reload(void *view);
extern void lime_webview_set_bounds(void *view, int x, int y, int width, int height);
extern void lime_webview_set_visible(void *view, int visible);
extern void lime_webview_stop(void *view);

typedef struct
{
#ifdef OPENFL_HASHLINK
	/* The collector calls it as it frees the handle */
	void (*finalize)(void *);
#endif
	void *view;
} WebView;

/* As Lime's finalizer of its CFFI pointer: the view is released, which closes it unless a handler of its own is
   running, when it goes once that handler returns */
static void Finalize(void *handle)
{
	WebView *webView = (WebView *)handle;
	if (webView->view) lime_webview_release(webView->view);
	webView->view = 0;
}

static void *Wrap(void *view)
{
	if (!view) return 0;
#ifdef OPENFL_HASHLINK
	WebView *webView = (WebView *)hl_gc_alloc_finalizer(sizeof(WebView));
	if (webView) webView->finalize = Finalize;
#else
	WebView *webView = (WebView *)calloc(1, sizeof(WebView));
#endif
	if (!webView)
	{
		lime_webview_release(view);
		return 0;
	}
	webView->view = view;
	return webView;
}

#define VIEW(handle) (((WebView *)(handle))->view)

int flighthost_webview_is_supported(void)
{
	return lime_webview_is_supported();
}

void *flighthost_webview_create(double parent, int x, int y, int width, int height, int flags, const unsigned char *userAgent)
{
	return Wrap(lime_webview_create(parent, x, y, width, height, flags, (const char *)userAgent));
}

void flighthost_webview_release(void *handle)
{
	if (!handle) return;
	Finalize(handle);
#ifndef OPENFL_HASHLINK
	free(handle);
#endif
}

int flighthost_webview_take_text(unsigned char *data, int length)
{
	return lime_webview_take_text(data, length);
}

void flighthost_webview_set_navigation_handler(void (*handler)(void))
{
	lime_webview_set_navigation_handler(handler);
}

void flighthost_webview_cancel_navigation(void)
{
	lime_webview_cancel_navigation();
}

int flighthost_webview_get_navigation(void)
{
	return lime_webview_get_navigation();
}

int flighthost_webview_poll_event(void)
{
	return lime_webview_poll_event();
}

void flighthost_webview_process_events(void)
{
	lime_webview_process_events();
}

void flighthost_webview_add_init_script(void *handle, const unsigned char *script)
{
	if (handle && VIEW(handle)) lime_webview_add_init_script(VIEW(handle), (const char *)script);
}

int flighthost_webview_capture(void *handle)
{
	return handle && VIEW(handle) ? lime_webview_capture(VIEW(handle)) : -1;
}

void flighthost_webview_close(void *handle)
{
	if (handle && VIEW(handle)) lime_webview_close(VIEW(handle));
}

void flighthost_webview_evaluate_java_script(void *handle, const unsigned char *script, int token)
{
	if (handle && VIEW(handle)) lime_webview_evaluate_java_script(VIEW(handle), (const char *)script, token);
}

void flighthost_webview_focus(void *handle, int direction)
{
	if (handle && VIEW(handle)) lime_webview_focus(VIEW(handle), direction);
}

int flighthost_webview_get_can_go_back(void *handle)
{
	return handle && VIEW(handle) ? lime_webview_get_can_go_back(VIEW(handle)) : 0;
}

int flighthost_webview_get_can_go_forward(void *handle)
{
	return handle && VIEW(handle) ? lime_webview_get_can_go_forward(VIEW(handle)) : 0;
}

int flighthost_webview_get_id(void *handle)
{
	return handle && VIEW(handle) ? lime_webview_get_id(VIEW(handle)) : -1;
}

int flighthost_webview_get_title(void *handle)
{
	return handle && VIEW(handle) ? lime_webview_get_title(VIEW(handle)) : -1;
}

int flighthost_webview_get_url(void *handle)
{
	return handle && VIEW(handle) ? lime_webview_get_url(VIEW(handle)) : -1;
}

void flighthost_webview_go_back(void *handle)
{
	if (handle && VIEW(handle)) lime_webview_go_back(VIEW(handle));
}

void flighthost_webview_go_forward(void *handle)
{
	if (handle && VIEW(handle)) lime_webview_go_forward(VIEW(handle));
}

void flighthost_webview_load(void *handle, const unsigned char *url)
{
	if (handle && VIEW(handle)) lime_webview_load(VIEW(handle), (const char *)url);
}

void flighthost_webview_load_html(void *handle, const unsigned char *html)
{
	if (handle && VIEW(handle)) lime_webview_load_html(VIEW(handle), (const char *)html);
}

void flighthost_webview_post_message(void *handle, const unsigned char *message)
{
	if (handle && VIEW(handle)) lime_webview_post_message(VIEW(handle), (const char *)message);
}

void flighthost_webview_print_to_pdf(void *handle, const unsigned char *path, const unsigned char *options, int token)
{
	if (handle && VIEW(handle)) lime_webview_print_to_pdf(VIEW(handle), (const char *)path, (const double *)options, token);
}

void flighthost_webview_release_focus(void *handle)
{
	if (handle && VIEW(handle)) lime_webview_release_focus(VIEW(handle));
}

void flighthost_webview_reload(void *handle)
{
	if (handle && VIEW(handle)) lime_webview_reload(VIEW(handle));
}

void flighthost_webview_set_bounds(void *handle, int x, int y, int width, int height)
{
	if (handle && VIEW(handle)) lime_webview_set_bounds(VIEW(handle), x, y, width, height);
}

void flighthost_webview_set_visible(void *handle, int visible)
{
	if (handle && VIEW(handle)) lime_webview_set_visible(VIEW(handle), visible);
}

void flighthost_webview_stop(void *handle)
{
	if (handle && VIEW(handle)) lime_webview_stop(VIEW(handle));
}

#ifdef OPENFL_HASHLINK
/* The handler a page's navigation is answered by, a Haxe function kept from the collector */
static vclosure *navigation = 0;

static void CallNavigation(void)
{
	if (!navigation) return;
	if (navigation->hasValue) ((void (*)(void *))navigation->fun)(navigation->value);
	else ((void (*)(void))navigation->fun)();
}

HL_PRIM void HL_NAME(set_navigation_handler_hl)(vclosure *handler)
{
	if (!navigation) hl_add_root(&navigation);
	navigation = handler;
	lime_webview_set_navigation_handler(handler ? CallNavigation : 0);
}
DEFINE_PRIM_WITH_NAME(_VOID, set_navigation_handler_hl, _FUN(_VOID, _NO_ARG), set_navigation_handler);
HL_PRIM bool HL_NAME(is_supported_hl)(void)
{
	return flighthost_webview_is_supported() != 0;
}
DEFINE_PRIM_WITH_NAME(_BOOL, is_supported_hl, _NO_ARG, is_supported);
HL_PRIM vbyte *HL_NAME(create_hl)(double parent, int x, int y, int width, int height, int flags, vbyte *userAgent)
{
	return (vbyte *)flighthost_webview_create(parent, x, y, width, height, flags, userAgent);
}
DEFINE_PRIM_WITH_NAME(_BYTES, create_hl, _F64 _I32 _I32 _I32 _I32 _I32 _BYTES, create);
HL_PRIM int HL_NAME(take_text_hl)(vbyte *data, int length)
{
	return flighthost_webview_take_text(data, length);
}
DEFINE_PRIM_WITH_NAME(_I32, take_text_hl, _BYTES _I32, take_text);
HL_PRIM void HL_NAME(cancel_navigation_hl)(void)
{
	flighthost_webview_cancel_navigation();
}
DEFINE_PRIM_WITH_NAME(_VOID, cancel_navigation_hl, _NO_ARG, cancel_navigation);
HL_PRIM int HL_NAME(get_navigation_hl)(void)
{
	return flighthost_webview_get_navigation();
}
DEFINE_PRIM_WITH_NAME(_I32, get_navigation_hl, _NO_ARG, get_navigation);
HL_PRIM int HL_NAME(poll_event_hl)(void)
{
	return flighthost_webview_poll_event();
}
DEFINE_PRIM_WITH_NAME(_I32, poll_event_hl, _NO_ARG, poll_event);
HL_PRIM void HL_NAME(process_events_hl)(void)
{
	flighthost_webview_process_events();
}
DEFINE_PRIM_WITH_NAME(_VOID, process_events_hl, _NO_ARG, process_events);
HL_PRIM void HL_NAME(add_init_script_hl)(vbyte *handle, vbyte *script)
{
	flighthost_webview_add_init_script(handle, script);
}
DEFINE_PRIM_WITH_NAME(_VOID, add_init_script_hl, _BYTES _BYTES, add_init_script);
HL_PRIM int HL_NAME(capture_hl)(vbyte *handle)
{
	return flighthost_webview_capture(handle);
}
DEFINE_PRIM_WITH_NAME(_I32, capture_hl, _BYTES, capture);
HL_PRIM void HL_NAME(close_hl)(vbyte *handle)
{
	flighthost_webview_close(handle);
}
DEFINE_PRIM_WITH_NAME(_VOID, close_hl, _BYTES, close);
HL_PRIM void HL_NAME(evaluate_java_script_hl)(vbyte *handle, vbyte *script, int token)
{
	flighthost_webview_evaluate_java_script(handle, script, token);
}
DEFINE_PRIM_WITH_NAME(_VOID, evaluate_java_script_hl, _BYTES _BYTES _I32, evaluate_java_script);
HL_PRIM void HL_NAME(focus_hl)(vbyte *handle, int direction)
{
	flighthost_webview_focus(handle, direction);
}
DEFINE_PRIM_WITH_NAME(_VOID, focus_hl, _BYTES _I32, focus);
HL_PRIM bool HL_NAME(get_can_go_back_hl)(vbyte *handle)
{
	return flighthost_webview_get_can_go_back(handle) != 0;
}
DEFINE_PRIM_WITH_NAME(_BOOL, get_can_go_back_hl, _BYTES, get_can_go_back);
HL_PRIM bool HL_NAME(get_can_go_forward_hl)(vbyte *handle)
{
	return flighthost_webview_get_can_go_forward(handle) != 0;
}
DEFINE_PRIM_WITH_NAME(_BOOL, get_can_go_forward_hl, _BYTES, get_can_go_forward);
HL_PRIM int HL_NAME(get_id_hl)(vbyte *handle)
{
	return flighthost_webview_get_id(handle);
}
DEFINE_PRIM_WITH_NAME(_I32, get_id_hl, _BYTES, get_id);
HL_PRIM int HL_NAME(get_title_hl)(vbyte *handle)
{
	return flighthost_webview_get_title(handle);
}
DEFINE_PRIM_WITH_NAME(_I32, get_title_hl, _BYTES, get_title);
HL_PRIM int HL_NAME(get_url_hl)(vbyte *handle)
{
	return flighthost_webview_get_url(handle);
}
DEFINE_PRIM_WITH_NAME(_I32, get_url_hl, _BYTES, get_url);
HL_PRIM void HL_NAME(go_back_hl)(vbyte *handle)
{
	flighthost_webview_go_back(handle);
}
DEFINE_PRIM_WITH_NAME(_VOID, go_back_hl, _BYTES, go_back);
HL_PRIM void HL_NAME(go_forward_hl)(vbyte *handle)
{
	flighthost_webview_go_forward(handle);
}
DEFINE_PRIM_WITH_NAME(_VOID, go_forward_hl, _BYTES, go_forward);
HL_PRIM void HL_NAME(load_hl)(vbyte *handle, vbyte *url)
{
	flighthost_webview_load(handle, url);
}
DEFINE_PRIM_WITH_NAME(_VOID, load_hl, _BYTES _BYTES, load);
HL_PRIM void HL_NAME(load_html_hl)(vbyte *handle, vbyte *html)
{
	flighthost_webview_load_html(handle, html);
}
DEFINE_PRIM_WITH_NAME(_VOID, load_html_hl, _BYTES _BYTES, load_html);
HL_PRIM void HL_NAME(post_message_hl)(vbyte *handle, vbyte *message)
{
	flighthost_webview_post_message(handle, message);
}
DEFINE_PRIM_WITH_NAME(_VOID, post_message_hl, _BYTES _BYTES, post_message);
HL_PRIM void HL_NAME(print_to_pdf_hl)(vbyte *handle, vbyte *path, vbyte *options, int token)
{
	flighthost_webview_print_to_pdf(handle, path, options, token);
}
DEFINE_PRIM_WITH_NAME(_VOID, print_to_pdf_hl, _BYTES _BYTES _BYTES _I32, print_to_pdf);
HL_PRIM void HL_NAME(release_focus_hl)(vbyte *handle)
{
	flighthost_webview_release_focus(handle);
}
DEFINE_PRIM_WITH_NAME(_VOID, release_focus_hl, _BYTES, release_focus);
HL_PRIM void HL_NAME(reload_hl)(vbyte *handle)
{
	flighthost_webview_reload(handle);
}
DEFINE_PRIM_WITH_NAME(_VOID, reload_hl, _BYTES, reload);
HL_PRIM void HL_NAME(set_bounds_hl)(vbyte *handle, int x, int y, int width, int height)
{
	flighthost_webview_set_bounds(handle, x, y, width, height);
}
DEFINE_PRIM_WITH_NAME(_VOID, set_bounds_hl, _BYTES _I32 _I32 _I32 _I32, set_bounds);
HL_PRIM void HL_NAME(set_visible_hl)(vbyte *handle, bool visible)
{
	flighthost_webview_set_visible(handle, visible ? 1 : 0);
}
DEFINE_PRIM_WITH_NAME(_VOID, set_visible_hl, _BYTES _BOOL, set_visible);
HL_PRIM void HL_NAME(stop_hl)(vbyte *handle)
{
	flighthost_webview_stop(handle);
}
DEFINE_PRIM_WITH_NAME(_VOID, stop_hl, _BYTES, stop);
#endif
