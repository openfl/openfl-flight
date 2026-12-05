#ifndef OPENFL_CAIRO_H
#define OPENFL_CAIRO_H

#include <stdbool.h>

#ifdef __cplusplus
extern "C" {
#endif

void *openfl_cairo_create(int width, int height);
void openfl_cairo_close(void *context);
bool openfl_cairo_copy_pixels(void *context, unsigned char *out, int length);
bool openfl_cairo_replace_pixels(void *context, const unsigned char *pixels, int length);
void openfl_cairo_paint_image(void *context, void *image, double alpha, bool smoothing);

void openfl_cairo_set_matrix(void *context, double a, double b, double c, double d, double tx, double ty);
void openfl_cairo_identity_matrix(void *context);
void openfl_cairo_translate(void *context, double x, double y);
void openfl_cairo_scale(void *context, double x, double y);
void openfl_cairo_save(void *context);
void openfl_cairo_restore(void *context);

void openfl_cairo_new_path(void *context);
void openfl_cairo_close_path(void *context);
void openfl_cairo_move_to(void *context, double x, double y);
void openfl_cairo_line_to(void *context, double x, double y);
void openfl_cairo_quadratic_to(void *context, double cx, double cy, double x, double y);
void openfl_cairo_curve_to(void *context, double x1, double y1, double x2, double y2, double x3, double y3);
void openfl_cairo_arc(void *context, double x, double y, double radius, double start, double end);
void openfl_cairo_rectangle(void *context, double x, double y, double width, double height);
void openfl_cairo_clip(void *context);
void openfl_cairo_reset_clip(void *context);

void openfl_cairo_set_source(void *context, double red, double green, double blue, double alpha);
void openfl_cairo_set_operator(void *context, int op);
void openfl_cairo_set_antialias(void *context, int antialias);
double openfl_cairo_get_line_width(void *context);
void openfl_cairo_set_line_width(void *context, double width);
void openfl_cairo_fill(void *context);
void openfl_cairo_fill_preserve(void *context);
void openfl_cairo_stroke(void *context);
void openfl_cairo_stroke_preserve(void *context);
void openfl_cairo_paint(void *context);
void openfl_cairo_paint_with_alpha(void *context, double alpha);

#ifdef __cplusplus
}
#endif

#endif
