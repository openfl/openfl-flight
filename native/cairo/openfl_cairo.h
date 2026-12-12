#ifndef OPENFL_CAIRO_H
#define OPENFL_CAIRO_H

#include <stdbool.h>

#ifdef __cplusplus
extern "C" {
#endif

void *openfl_cairo_create(int width, int height);
void *openfl_cairo_create_for_data(unsigned char *pixels, int offset, int length, int format, int width, int height, int stride);
void *openfl_cairo_context_for_surface(void *context);
void *openfl_cairo_context_for_group_target(void *context);
int openfl_cairo_surface_format(void *context);
int openfl_cairo_surface_width(void *context);
int openfl_cairo_surface_height(void *context);
int openfl_cairo_surface_stride(void *context);
int openfl_cairo_stride_for_width(int format, int width);
void openfl_cairo_close(void *context);
void openfl_cairo_flush(void *context);
void *openfl_cairo_create_ft_font_face(const unsigned char *bytes, int length, int load_flags);
/* destination must have space for seven 32-bit integers. */
bool openfl_cairo_read_ft_glyph_metrics(const unsigned char *bytes, int length, int glyph, unsigned char *destination);
bool openfl_cairo_read_sized_ft_glyph_metrics(const unsigned char *bytes, int length, int glyph, int font_size, unsigned char *destination);
/* bounds must have space for width, height, left and top as 32-bit integers. */
void *openfl_cairo_render_ft_glyph(const unsigned char *bytes, int length, int glyph, int font_size, unsigned char *bounds);
bool openfl_cairo_copy_ft_glyph(void *handle, unsigned char *destination, int length);
void openfl_cairo_free_ft_glyph(void *handle);
/* result_length must have space for one 32-bit integer. */
void *openfl_cairo_decompose_ft_font(const unsigned char *bytes, int length, unsigned char *result_length);
bool openfl_cairo_copy_ft_font(void *handle, unsigned char *destination, int length);
void openfl_cairo_free_ft_font(void *handle);
void *openfl_cairo_get_font_face(void *context);
void openfl_cairo_set_font_face(void *context, void *font);
int openfl_cairo_font_face_status(void *font);
void openfl_cairo_set_font_size(void *context, double size);
bool openfl_cairo_show_glyphs(void *context, const unsigned char *glyphs, int count);
void openfl_cairo_show_text(void *context, const unsigned char *text);
void openfl_cairo_text_path(void *context, const unsigned char *text);

int openfl_cairo_version(void);
int openfl_cairo_version_string(unsigned char *destination, int capacity);
void *openfl_cairo_create_font_options(void *context);
void openfl_cairo_set_font_options(void *context, void *options);
int openfl_cairo_font_options_get(void *options, int property);
void openfl_cairo_font_options_set(void *options, int property, int value);
void openfl_cairo_arc_negative(void *context, double x, double y, double radius, double start, double end);
void openfl_cairo_rel_curve_to(void *context, double x1, double y1, double x2, double y2, double x3, double y3);
void openfl_cairo_rel_move_to(void *context, double x, double y);
void openfl_cairo_rel_line_to(void *context, double x, double y);
bool openfl_cairo_in_clip(void *context, double x, double y);
bool openfl_cairo_in_fill(void *context, double x, double y);
bool openfl_cairo_in_stroke(void *context, double x, double y);
void openfl_cairo_clip_preserve(void *context);
void openfl_cairo_copy_page(void *context);
void openfl_cairo_show_page(void *context);
void openfl_cairo_clip_extents(void *context, double x1, double y1, double x2, double y2);
void openfl_cairo_fill_extents(void *context, double x1, double y1, double x2, double y2);
void openfl_cairo_stroke_extents(void *context, double x1, double y1, double x2, double y2);
double openfl_cairo_get_miter_limit(void *context);
void openfl_cairo_set_miter_limit(void *context, double value);
double openfl_cairo_get_tolerance(void *context);
void openfl_cairo_set_tolerance(void *context, double value);
int openfl_cairo_get_dash_count(void *context);
bool openfl_cairo_get_dash(void *context, unsigned char *destination, int count);
bool openfl_cairo_set_dash(void *context, const unsigned char *source, int count);
bool openfl_cairo_copy_pixels(void *context, unsigned char *out, int length);
bool openfl_cairo_replace_pixels(void *context, const unsigned char *pixels, int length);
void openfl_cairo_paint_image(void *context, void *image, double alpha, bool smoothing);

void openfl_cairo_set_matrix(void *context, double a, double b, double c, double d, double tx, double ty);
void openfl_cairo_get_matrix(void *context, unsigned char *destination);
void openfl_cairo_transform(void *context, double a, double b, double c, double d, double tx, double ty);
void openfl_cairo_identity_matrix(void *context);
void openfl_cairo_translate(void *context, double x, double y);
void openfl_cairo_scale(void *context, double x, double y);
void openfl_cairo_rotate(void *context, double radians);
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
void openfl_cairo_set_source_surface(void *context, void *source, double x, double y);
void *openfl_cairo_create_pattern(int kind, void *source, double a, double b, double c, double d, double e, double f);
void openfl_cairo_set_source_pattern(void *context, void *pattern);
void openfl_cairo_push_group(void *context);
void openfl_cairo_push_group_with_content(void *context, int content);
void *openfl_cairo_pop_group(void *context);
void openfl_cairo_pop_group_to_source(void *context);
void openfl_cairo_mask(void *context, void *pattern);
void openfl_cairo_mask_surface(void *context, void *surface, double x, double y);
void openfl_cairo_pattern_add_stop(void *pattern, double offset, double r, double g, double b, double a);
int openfl_cairo_pattern_stop_count(void *pattern);
int openfl_cairo_pattern_get_extend(void *pattern);
void openfl_cairo_pattern_set_extend(void *pattern, int value);
int openfl_cairo_pattern_get_filter(void *pattern);
void openfl_cairo_pattern_set_filter(void *pattern, int value);
void openfl_cairo_pattern_get_matrix(void *pattern, unsigned char *destination);
void openfl_cairo_pattern_set_matrix(void *pattern, double a, double b, double c, double d, double tx, double ty);
void openfl_cairo_set_operator(void *context, int op);
int openfl_cairo_get_operator(void *context);
void openfl_cairo_set_antialias(void *context, int antialias);
int openfl_cairo_get_antialias(void *context);
void openfl_cairo_set_fill_rule(void *context, int fill_rule);
int openfl_cairo_get_fill_rule(void *context);
void openfl_cairo_set_line_cap(void *context, int line_cap);
int openfl_cairo_get_line_cap(void *context);
void openfl_cairo_set_line_join(void *context, int line_join);
int openfl_cairo_get_line_join(void *context);
int openfl_cairo_status(void *context);
bool openfl_cairo_has_current_point(void *context);
void openfl_cairo_get_current_point(void *context, unsigned char *destination);
double openfl_cairo_get_line_width(void *context);
void openfl_cairo_set_line_width(void *context, double width);
void openfl_cairo_fill(void *context);
void openfl_cairo_fill_preserve(void *context);
void openfl_cairo_stroke(void *context);
void openfl_cairo_stroke_preserve(void *context);
void openfl_cairo_paint(void *context);
void openfl_cairo_paint_with_alpha(void *context, double alpha);

void *openfl_cairo_hb_font(const unsigned char *bytes, int length, int index, int upem, int glyph_count, bool freetype, int ft_size);
void *openfl_cairo_hb_sub_font(void *font);
void openfl_cairo_hb_font_close(void *font);
bool openfl_cairo_hb_font_immutable(void *font);
void openfl_cairo_hb_font_freeze(void *font);
void openfl_cairo_hb_font_get_scale(void *font, unsigned char *result);
void openfl_cairo_hb_font_set_scale(void *font, int x, int y, bool ppem);
int openfl_cairo_hb_font_get_load_flags(void *font);
void openfl_cairo_hb_font_set_load_flags(void *font, int flags);
int openfl_cairo_hb_font_glyph_from_string(void *font, const unsigned char *text, int length);
int openfl_cairo_hb_font_glyph_to_string(void *font, int glyph, unsigned char *result, int capacity);
void openfl_cairo_hb_font_glyph_vector(void *font, int operation, int glyph, int second, int direction, unsigned char *result);
void *openfl_cairo_hb_shape(void *font, const unsigned char *items, int length, int direction, int script, const unsigned char *language,
    int cluster_level, int flags, int replacement, unsigned char *size);
void openfl_cairo_hb_shape_copy(void *result, unsigned char *destination, int length);
void openfl_cairo_hb_shape_free(void *result);

#ifdef __cplusplus
}
#endif

#endif
