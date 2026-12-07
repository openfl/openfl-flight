#include "openfl_cairo.h"

#include <stdint.h>
#include <stdlib.h>
#include <string.h>

#ifdef OPENFL_HASHLINK
#define HL_NAME(name) openfl_cairo_##name
#include <hl.h>
#endif

#ifdef _WIN32
#include <windows.h>
#else
#include <dlfcn.h>
#endif

typedef struct _cairo cairo_t;
typedef struct _cairo_surface cairo_surface_t;
typedef struct _cairo_pattern cairo_pattern_t;
typedef struct _cairo_font_face cairo_font_face_t;
typedef struct _cairo_font_options cairo_font_options_t;
typedef struct _cairo_user_data_key {
    int unused;
} cairo_user_data_key_t;
typedef struct {
    unsigned long index;
    double x, y;
} cairo_glyph_t;
typedef struct cairo_matrix {
    double xx, yx, xy, yy, x0, y0;
} cairo_matrix_t;

#define CAIRO_FUNCTIONS(X) \
    X(cairo_surface_t *, image_surface_create, (int format, int width, int height)) \
    X(cairo_surface_t *, image_surface_create_for_data, (unsigned char *pixels, int format, int width, int height, int stride)) \
    X(unsigned char *, image_surface_get_data, (cairo_surface_t *surface)) \
    X(int, image_surface_get_format, (cairo_surface_t *surface)) \
    X(int, image_surface_get_width, (cairo_surface_t *surface)) \
    X(int, image_surface_get_height, (cairo_surface_t *surface)) \
    X(int, image_surface_get_stride, (cairo_surface_t *surface)) \
    X(int, format_stride_for_width, (int format, int width)) \
    X(cairo_surface_t *, surface_reference, (cairo_surface_t *surface)) \
    X(void, surface_destroy, (cairo_surface_t *surface)) \
    X(void, surface_flush, (cairo_surface_t *surface)) \
    X(void, surface_mark_dirty, (cairo_surface_t *surface)) \
    X(int, surface_status, (cairo_surface_t *surface)) \
    X(cairo_t *, create, (cairo_surface_t *surface)) \
    X(void, destroy, (cairo_t *context)) \
    X(int, status, (cairo_t *context)) \
    X(int, get_antialias, (cairo_t *context)) \
    X(int, get_fill_rule, (cairo_t *context)) \
    X(int, get_line_cap, (cairo_t *context)) \
    X(int, get_line_join, (cairo_t *context)) \
    X(int, get_operator, (cairo_t *context)) \
    X(void, get_matrix, (cairo_t *context, cairo_matrix_t *matrix)) \
    X(void, set_matrix, (cairo_t *context, const cairo_matrix_t *matrix)) \
    X(void, transform, (cairo_t *context, const cairo_matrix_t *matrix)) \
    X(void, identity_matrix, (cairo_t *context)) \
    X(void, translate, (cairo_t *context, double x, double y)) \
    X(void, scale, (cairo_t *context, double x, double y)) \
    X(void, rotate, (cairo_t *context, double radians)) \
    X(void, save, (cairo_t *context)) \
    X(void, restore, (cairo_t *context)) \
    X(void, new_path, (cairo_t *context)) \
    X(void, close_path, (cairo_t *context)) \
    X(void, move_to, (cairo_t *context, double x, double y)) \
    X(void, line_to, (cairo_t *context, double x, double y)) \
    X(int, has_current_point, (cairo_t *context)) \
    X(void, get_current_point, (cairo_t *context, double *x, double *y)) \
    X(void, curve_to, (cairo_t *context, double x1, double y1, double x2, double y2, double x3, double y3)) \
    X(void, arc, (cairo_t *context, double x, double y, double radius, double start, double end)) \
    X(void, rectangle, (cairo_t *context, double x, double y, double width, double height)) \
    X(void, clip, (cairo_t *context)) \
    X(void, reset_clip, (cairo_t *context)) \
    X(void, set_source_rgba, (cairo_t *context, double red, double green, double blue, double alpha)) \
    X(void, set_source_surface, (cairo_t *context, cairo_surface_t *surface, double x, double y)) \
    X(void, set_source, (cairo_t *context, cairo_pattern_t *pattern)) \
    X(cairo_pattern_t *, get_source, (cairo_t *context)) \
    X(cairo_surface_t *, get_group_target, (cairo_t *context)) \
    X(void, push_group, (cairo_t *context)) \
    X(void, push_group_with_content, (cairo_t *context, int content)) \
    X(cairo_pattern_t *, pop_group, (cairo_t *context)) \
    X(void, pop_group_to_source, (cairo_t *context)) \
    X(void, mask, (cairo_t *context, cairo_pattern_t *pattern)) \
    X(void, mask_surface, (cairo_t *context, cairo_surface_t *surface, double x, double y)) \
    X(cairo_pattern_t *, pattern_create_for_surface, (cairo_surface_t *surface)) \
    X(cairo_pattern_t *, pattern_create_rgba, (double r, double g, double b, double a)) \
    X(cairo_pattern_t *, pattern_create_linear, (double x0, double y0, double x1, double y1)) \
    X(cairo_pattern_t *, pattern_create_radial, (double x0, double y0, double radius0, double x1, double y1, double radius1)) \
    X(cairo_pattern_t *, pattern_reference, (cairo_pattern_t *pattern)) \
    X(void, pattern_destroy, (cairo_pattern_t *pattern)) \
    X(int, pattern_status, (cairo_pattern_t *pattern)) \
    X(void, pattern_add_color_stop_rgba, (cairo_pattern_t *pattern, double offset, double r, double g, double b, double a)) \
    X(int, pattern_get_color_stop_count, (cairo_pattern_t *pattern, int *count)) \
    X(void, pattern_set_extend, (cairo_pattern_t *pattern, int extend)) \
    X(int, pattern_get_extend, (cairo_pattern_t *pattern)) \
    X(void, pattern_set_filter, (cairo_pattern_t *pattern, int filter)) \
    X(int, pattern_get_filter, (cairo_pattern_t *pattern)) \
    X(void, pattern_set_matrix, (cairo_pattern_t *pattern, const cairo_matrix_t *matrix)) \
    X(void, pattern_get_matrix, (cairo_pattern_t *pattern, cairo_matrix_t *matrix)) \
    X(void, set_operator, (cairo_t *context, int op)) \
    X(void, set_antialias, (cairo_t *context, int antialias)) \
    X(void, set_fill_rule, (cairo_t *context, int fill_rule)) \
    X(void, set_line_cap, (cairo_t *context, int line_cap)) \
    X(void, set_line_join, (cairo_t *context, int line_join)) \
    X(double, get_line_width, (cairo_t *context)) \
    X(void, set_line_width, (cairo_t *context, double width)) \
    X(void, fill, (cairo_t *context)) \
    X(void, fill_preserve, (cairo_t *context)) \
    X(void, stroke, (cairo_t *context)) \
    X(void, stroke_preserve, (cairo_t *context)) \
    X(void, paint, (cairo_t *context)) \
    X(void, paint_with_alpha, (cairo_t *context, double alpha)) \
    X(cairo_font_face_t *, get_font_face, (cairo_t *context)) \
    X(void, set_font_face, (cairo_t *context, cairo_font_face_t *face)) \
    X(cairo_font_face_t *, font_face_reference, (cairo_font_face_t *face)) \
    X(void, font_face_destroy, (cairo_font_face_t *face)) \
    X(int, font_face_status, (cairo_font_face_t *face)) \
    X(int, font_face_set_user_data, (cairo_font_face_t *face, const cairo_user_data_key_t *key, void *data, void (*destroy)(void *))) \
    X(void, set_font_size, (cairo_t *context, double size)) \
    X(void, show_glyphs, (cairo_t *context, const cairo_glyph_t *glyphs, int count)) \
    X(void, show_text, (cairo_t *context, const char *text)) \
    X(void, text_path, (cairo_t *context, const char *text)) \
    X(void, arc_negative, (cairo_t *context, double x, double y, double radius, double start, double end)) \
    X(void, rel_curve_to, (cairo_t *context, double x1, double y1, double x2, double y2, double x3, double y3)) \
    X(void, rel_move_to, (cairo_t *context, double x, double y)) \
    X(void, rel_line_to, (cairo_t *context, double x, double y)) \
    X(void, clip_preserve, (cairo_t *context)) \
    X(void, copy_page, (cairo_t *context)) \
    X(void, show_page, (cairo_t *context)) \
    X(void, clip_extents, (cairo_t *context, double *x1, double *y1, double *x2, double *y2)) \
    X(void, fill_extents, (cairo_t *context, double *x1, double *y1, double *x2, double *y2)) \
    X(void, stroke_extents, (cairo_t *context, double *x1, double *y1, double *x2, double *y2)) \
    X(int, in_clip, (cairo_t *context, double x, double y)) \
    X(int, in_fill, (cairo_t *context, double x, double y)) \
    X(int, in_stroke, (cairo_t *context, double x, double y)) \
    X(double, get_miter_limit, (cairo_t *context)) \
    X(void, set_miter_limit, (cairo_t *context, double limit)) \
    X(double, get_tolerance, (cairo_t *context)) \
    X(void, set_tolerance, (cairo_t *context, double tolerance)) \
    X(int, get_dash_count, (cairo_t *context)) \
    X(void, get_dash, (cairo_t *context, double *dashes, double *offset)) \
    X(void, set_dash, (cairo_t *context, const double *dashes, int count, double offset)) \
    X(int, version, (void)) \
    X(const char *, version_string, (void)) \
    X(cairo_font_options_t *, font_options_create, (void)) \
    X(void, font_options_destroy, (cairo_font_options_t *options)) \
    X(void, get_font_options, (cairo_t *context, cairo_font_options_t *options)) \
    X(void, set_font_options, (cairo_t *context, const cairo_font_options_t *options)) \
    X(int, font_options_get_antialias, (const cairo_font_options_t *options)) \
    X(int, font_options_get_hint_metrics, (const cairo_font_options_t *options)) \
    X(int, font_options_get_hint_style, (const cairo_font_options_t *options)) \
    X(int, font_options_get_subpixel_order, (const cairo_font_options_t *options)) \
    X(void, font_options_set_antialias, (cairo_font_options_t *options, int value)) \
    X(void, font_options_set_hint_metrics, (cairo_font_options_t *options, int value)) \
    X(void, font_options_set_hint_style, (cairo_font_options_t *options, int value)) \
    X(void, font_options_set_subpixel_order, (cairo_font_options_t *options, int value))

typedef struct OpenflCairo {
#ifdef OPENFL_HASHLINK
    void (*finalize)(void *);
#endif
    void *library;
    cairo_t *context;
    cairo_surface_t *surface;
    cairo_pattern_t *pattern;
    cairo_font_face_t *font_face;
    cairo_font_options_t *font_options;
    int width, height;
#define DECLARE_FUNCTION(result, name, arguments) result (*name) arguments;
    CAIRO_FUNCTIONS(DECLARE_FUNCTION)
#undef DECLARE_FUNCTION
} OpenflCairo;

static void *open_library(const char *name)
{
#ifdef _WIN32
    return LoadLibraryA(name);
#else
    return dlopen(name, RTLD_LOCAL | RTLD_NOW);
#endif
}

static void close_library(void *library)
{
    if (!library) return;
#ifdef _WIN32
    FreeLibrary((HMODULE)library);
#else
    dlclose(library);
#endif
}

static void *load_symbol(void *library, const char *name)
{
#ifdef _WIN32
    return (void *)GetProcAddress((HMODULE)library, name);
#else
    return dlsym(library, name);
#endif
}

void openfl_cairo_close(void *handle)
{
    OpenflCairo *image = handle;
    if (!image)
        return;
    if (image->context)
        image->destroy(image->context);
    if (image->surface)
        image->surface_destroy(image->surface);
    if (image->pattern)
        image->pattern_destroy(image->pattern);
    if (image->font_face)
        image->font_face_destroy(image->font_face);
    if (image->font_options)
        image->font_options_destroy(image->font_options);
    close_library(image->library);
#ifdef OPENFL_HASHLINK
    image->context = NULL;
    image->surface = NULL;
    image->pattern = NULL;
    image->font_face = NULL;
    image->font_options = NULL;
    image->library = NULL;
#else
    free(image);
#endif
}

static OpenflCairo *allocate_image(void)
{
#ifdef OPENFL_HASHLINK
    OpenflCairo *image = (OpenflCairo *)hl_gc_alloc_finalizer(sizeof(OpenflCairo));
    if (!image) return NULL;
    memset(image, 0, sizeof(*image));
    image->finalize = openfl_cairo_close;
#else
    OpenflCairo *image = calloc(1, sizeof(*image));
    if (!image) return NULL;
#endif
#ifdef _WIN32
    image->library = open_library("libcairo-2.dll");
#elif defined(__APPLE__)
    image->library = open_library("libcairo.2.dylib");
#else
    image->library = open_library("libcairo.so.2");
#endif
    if (!image->library)
        goto failed;

#define LOAD_FUNCTION(result, name, arguments) \
    image->name = (result (*) arguments)load_symbol(image->library, "cairo_" #name); \
    if (!image->name) goto failed;
    CAIRO_FUNCTIONS(LOAD_FUNCTION)
#undef LOAD_FUNCTION

    return image;

failed:
    openfl_cairo_close(image);
    return NULL;
}

typedef struct {
    void *module;
    void *library;
    void *face;
    unsigned char *bytes;
    int (*done_library)(void *library);
    int (*done_face)(void *face);
} FreeTypeFace;

static const cairo_user_data_key_t free_type_key = {0};

static void close_free_type_face(void *data)
{
    FreeTypeFace *font = data;
    if (font->face) font->done_face(font->face);
    if (font->library) font->done_library(font->library);
    free(font->bytes);
    close_library(font->module);
    free(font);
}

void *openfl_cairo_create_ft_font_face(const unsigned char *bytes, int length, int load_flags)
{
    if (!bytes || length <= 0) return NULL;
    OpenflCairo *image = allocate_image();
    if (!image) return NULL;
    FreeTypeFace *font = calloc(1, sizeof(*font));
    if (!font) {
        openfl_cairo_close(image);
        return NULL;
    }
    cairo_font_face_t *(*create_face)(void *, int) =
        (cairo_font_face_t *(*)(void *, int))load_symbol(image->library, "cairo_ft_font_face_create_for_ft_face");
    if (!create_face) goto failed;
#ifdef _WIN32
    font->module = open_library("libfreetype-6.dll");
    if (!font->module) font->module = open_library("freetype.dll");
#elif defined(__APPLE__)
    font->module = open_library("libfreetype.6.dylib");
#else
    font->module = open_library("libfreetype.so.6");
#endif
    if (!font->module) goto failed;

    int (*init)(void **) = (int (*)(void **))load_symbol(font->module, "FT_Init_FreeType");
    int (*new_face)(void *, const unsigned char *, long, long, void **) =
        (int (*)(void *, const unsigned char *, long, long, void **))load_symbol(font->module, "FT_New_Memory_Face");
    font->done_library = (int (*)(void *))load_symbol(font->module, "FT_Done_FreeType");
    font->done_face = (int (*)(void *))load_symbol(font->module, "FT_Done_Face");
    if (!init || !new_face || !font->done_library || !font->done_face || init(&font->library) != 0) goto failed;

    font->bytes = malloc((size_t)length);
    if (!font->bytes) goto failed;
    memcpy(font->bytes, bytes, (size_t)length);
    if (new_face(font->library, font->bytes, length, 0, &font->face) != 0) goto failed;
    image->font_face = create_face(font->face, load_flags);
    if (image->font_face && image->font_face_status(image->font_face) == 0
        && image->font_face_set_user_data(image->font_face, &free_type_key, font, close_free_type_face) == 0)
        return image;

failed:
    openfl_cairo_close(image);
    close_free_type_face(font);
    return NULL;
}

void *openfl_cairo_get_font_face(void *handle)
{
    OpenflCairo *context = handle;
    OpenflCairo *font = allocate_image();
    if (font)
        font->font_face = font->font_face_reference(context->get_font_face(context->context));
    return font;
}

void openfl_cairo_set_font_face(void *handle, void *font_handle)
{
    OpenflCairo *context = handle;
    OpenflCairo *font = font_handle;
    context->set_font_face(context->context, font ? font->font_face : NULL);
}

int openfl_cairo_font_face_status(void *handle)
{
    OpenflCairo *font = handle;
    return font->font_face_status(font->font_face);
}

void openfl_cairo_set_font_size(void *handle, double size)
{
    OpenflCairo *context = handle;
    context->set_font_size(context->context, size);
}

bool openfl_cairo_show_glyphs(void *handle, const unsigned char *bytes, int count)
{
    OpenflCairo *context = handle;
    if (count == 0) return true;
    if (!bytes || count < 0 || count > INT32_MAX / 24) return false;
    cairo_glyph_t *glyphs = malloc((size_t)count * sizeof(*glyphs));
    if (!glyphs) return false;
    for (int i = 0; i < count; ++i) {
        const unsigned char *entry = bytes + i * 24;
        uint32_t index;
        memcpy(&index, entry, sizeof(index));
        glyphs[i].index = index;
        memcpy(&glyphs[i].x, entry + 8, sizeof(double));
        memcpy(&glyphs[i].y, entry + 16, sizeof(double));
    }
    context->show_glyphs(context->context, glyphs, count);
    free(glyphs);
    return true;
}

void openfl_cairo_show_text(void *handle, const unsigned char *text)
{
    OpenflCairo *context = handle;
    context->show_text(context->context, (const char *)text);
}

void openfl_cairo_text_path(void *handle, const unsigned char *text)
{
    OpenflCairo *context = handle;
    context->text_path(context->context, (const char *)text);
}

int openfl_cairo_version(void)
{
    OpenflCairo *library = allocate_image();
    if (!library) return 0;
    int version = library->version();
    openfl_cairo_close(library);
    return version;
}

int openfl_cairo_version_string(unsigned char *destination, int capacity)
{
    if (!destination || capacity <= 0) return 0;
    OpenflCairo *library = allocate_image();
    if (!library) return 0;
    const char *version = library->version_string();
    size_t length = strlen(version);
    if (length <= (size_t)capacity)
        memcpy(destination, version, length);
    else
        length = 0;
    openfl_cairo_close(library);
    return (int)length;
}

void *openfl_cairo_create_font_options(void *context_handle)
{
    OpenflCairo *options = allocate_image();
    if (!options) return NULL;
    options->font_options = options->font_options_create();
    if (context_handle) {
        OpenflCairo *context = context_handle;
        context->get_font_options(context->context, options->font_options);
    }
    return options;
}

void openfl_cairo_set_font_options(void *context_handle, void *options_handle)
{
    OpenflCairo *context = context_handle;
    OpenflCairo *options = options_handle;
    context->set_font_options(context->context, options->font_options);
}

enum CairoFontOption {FONT_ANTIALIAS, FONT_HINT_METRICS, FONT_HINT_STYLE, FONT_SUBPIXEL_ORDER};

int openfl_cairo_font_options_get(void *handle, int property)
{
    OpenflCairo *options = handle;
    cairo_font_options_t *font = options->font_options;
    switch (property) {
        case FONT_ANTIALIAS: return options->font_options_get_antialias(font);
        case FONT_HINT_METRICS: return options->font_options_get_hint_metrics(font);
        case FONT_HINT_STYLE: return options->font_options_get_hint_style(font);
        case FONT_SUBPIXEL_ORDER: return options->font_options_get_subpixel_order(font);
        default: return 0;
    }
}

void openfl_cairo_font_options_set(void *handle, int property, int value)
{
    OpenflCairo *options = handle;
    cairo_font_options_t *font = options->font_options;
    switch (property) {
        case FONT_ANTIALIAS: options->font_options_set_antialias(font, value); break;
        case FONT_HINT_METRICS: options->font_options_set_hint_metrics(font, value); break;
        case FONT_HINT_STYLE: options->font_options_set_hint_style(font, value); break;
        case FONT_SUBPIXEL_ORDER: options->font_options_set_subpixel_order(font, value); break;
    }
}

static OpenflCairo *initialize_context(OpenflCairo *image, int width, int height)
{
    if (!image->surface || image->surface_status(image->surface) != 0)
        goto failed;
    image->context = image->create(image->surface);
    if (!image->context || image->status(image->context) != 0)
        goto failed;
    image->width = width;
    image->height = height;
    return image;

failed:
    openfl_cairo_close(image);
    return NULL;
}

void *openfl_cairo_create(int width, int height)
{
    if (width <= 0 || height <= 0 || width > INT32_MAX / 4 / height)
        return NULL;
    OpenflCairo *image = allocate_image();
    if (!image) return NULL;
    image->surface = image->image_surface_create(0, width, height);
    return initialize_context(image, width, height);
}

int openfl_cairo_stride_for_width(int format, int width)
{
    OpenflCairo *image = allocate_image();
    if (!image) return -1;
    int stride = image->format_stride_for_width(format, width);
    openfl_cairo_close(image);
    return stride;
}

void *openfl_cairo_create_for_data(unsigned char *pixels, int offset, int length, int format, int width, int height, int stride)
{
    if (!pixels || offset < 0 || offset > length || width <= 0 || height <= 0 || stride <= 0 || stride > (length - offset) / height)
        return NULL;
    OpenflCairo *image = allocate_image();
    if (!image) return NULL;
    image->surface = image->image_surface_create_for_data(pixels + offset, format, width, height, stride);
    return initialize_context(image, width, height);
}

static OpenflCairo *context_for_surface(cairo_surface_t *surface)
{
    if (!surface) return NULL;
    OpenflCairo *image = allocate_image();
    if (!image) return NULL;
    image->surface = image->surface_reference(surface);
    return initialize_context(image, image->image_surface_get_width(surface), image->image_surface_get_height(surface));
}

void *openfl_cairo_context_for_surface(void *handle)
{
    OpenflCairo *source = handle;
    return context_for_surface(source->surface);
}

void *openfl_cairo_context_for_group_target(void *handle)
{
    OpenflCairo *source = handle;
    return context_for_surface(source->get_group_target(source->context));
}

#define SURFACE_QUERY(name) \
    int openfl_cairo_surface_##name(void *handle) { \
        OpenflCairo *image = handle; \
        return image->image_surface_get_##name(image->surface); \
    }

SURFACE_QUERY(format)
SURFACE_QUERY(width)
SURFACE_QUERY(height)
SURFACE_QUERY(stride)

void openfl_cairo_flush(void *handle)
{
    OpenflCairo *image = handle;
    image->surface_flush(image->surface);
}

void openfl_cairo_set_source_surface(void *handle, void *source_handle, double x, double y)
{
    OpenflCairo *image = handle;
    OpenflCairo *source = source_handle;
    source->surface_mark_dirty(source->surface);
    image->set_source_surface(image->context, source->surface, x, y);
}

void *openfl_cairo_create_pattern(int kind, void *source_handle, double a, double b, double c, double d, double e, double f)
{
    OpenflCairo *root = allocate_image();
    if (!root) return NULL;

    OpenflCairo *source = source_handle;
    switch (kind) {
        case 0: root->pattern = root->pattern_create_rgba(a, b, c, d); break;
        case 1: root->pattern = root->pattern_create_linear(a, b, c, d); break;
        case 2: root->pattern = root->pattern_create_radial(a, b, c, d, e, f); break;
        case 3: root->pattern = root->pattern_create_for_surface(source->surface); break;
        case 4: root->pattern = root->pattern_reference(source->get_source(source->context)); break;
    }

    if (root->pattern && root->pattern_status(root->pattern) == 0) return root;
    openfl_cairo_close(root);
    return NULL;
}

void openfl_cairo_set_source_pattern(void *handle, void *pattern_handle)
{
    OpenflCairo *image = handle;
    OpenflCairo *pattern = pattern_handle;
    image->set_source(image->context, pattern->pattern);
}

void *openfl_cairo_pop_group(void *handle)
{
    OpenflCairo *root = allocate_image();
    if (!root) return NULL;
    OpenflCairo *image = handle;
    root->pattern = image->pop_group(image->context);
    if (root->pattern) return root;
    openfl_cairo_close(root);
    return NULL;
}

void openfl_cairo_mask(void *handle, void *pattern_handle)
{
    OpenflCairo *image = handle;
    OpenflCairo *pattern = pattern_handle;
    image->mask(image->context, pattern->pattern);
}

void openfl_cairo_mask_surface(void *handle, void *source_handle, double x, double y)
{
    OpenflCairo *image = handle;
    OpenflCairo *source = source_handle;
    source->surface_mark_dirty(source->surface);
    image->mask_surface(image->context, source->surface, x, y);
}

void openfl_cairo_pattern_add_stop(void *handle, double offset, double r, double g, double b, double a)
{
    OpenflCairo *root = handle;
    root->pattern_add_color_stop_rgba(root->pattern, offset, r, g, b, a);
}

int openfl_cairo_pattern_stop_count(void *handle)
{
    OpenflCairo *root = handle;
    int count = 0;
    root->pattern_get_color_stop_count(root->pattern, &count);
    return count;
}

#define PATTERN_PROPERTY(name) \
    int openfl_cairo_pattern_get_##name(void *handle) { \
        OpenflCairo *root = handle; \
        return root->pattern_get_##name(root->pattern); \
    } \
    void openfl_cairo_pattern_set_##name(void *handle, int value) { \
        OpenflCairo *root = handle; \
        root->pattern_set_##name(root->pattern, value); \
    }

PATTERN_PROPERTY(extend)
PATTERN_PROPERTY(filter)

void openfl_cairo_pattern_get_matrix(void *handle, unsigned char *destination)
{
    OpenflCairo *root = handle;
    cairo_matrix_t matrix;
    root->pattern_get_matrix(root->pattern, &matrix);
    memcpy(destination, &matrix, sizeof(matrix));
}

void openfl_cairo_pattern_set_matrix(void *handle, double a, double b, double c, double d, double tx, double ty)
{
    OpenflCairo *root = handle;
    cairo_matrix_t matrix = {a, b, c, d, tx, ty};
    root->pattern_set_matrix(root->pattern, &matrix);
}

bool openfl_cairo_copy_pixels(void *handle, unsigned char *out, int length)
{
    OpenflCairo *image = handle;
    if (!image || !out || image->height <= 0 || image->image_surface_get_format(image->surface) != 0 ||
        image->width > INT32_MAX / 4 / image->height || length != image->width * image->height * 4)
        return false;
    if (image->status(image->context) != 0)
        return false;
    image->surface_flush(image->surface);
    const unsigned char *data = image->image_surface_get_data(image->surface);
    if (!data)
        return false;
    const int stride = image->image_surface_get_stride(image->surface);
    for (int y = 0; y < image->height; y++) {
        const unsigned char *row = data + (size_t)y * stride;
        for (int x = 0; x < image->width; x++) {
            uint32_t argb;
            memcpy(&argb, row + x * 4, sizeof(argb));
            /* Cairo stores premultiplied native-endian ARGB32. Expose premultiplied RGBA bytes. */
            *out++ = (unsigned char)(argb >> 16);
            *out++ = (unsigned char)(argb >> 8);
            *out++ = (unsigned char)argb;
            *out++ = (unsigned char)(argb >> 24);
        }
    }
    return true;
}

bool openfl_cairo_replace_pixels(void *handle, const unsigned char *pixels, int length)
{
    OpenflCairo *image = handle;
    if (!image || !pixels || image->height <= 0 || image->image_surface_get_format(image->surface) != 0 ||
        image->width > INT32_MAX / 4 / image->height || length != image->width * image->height * 4)
        return false;
    if (image->status(image->context) != 0)
        return false;
    image->surface_flush(image->surface);
    unsigned char *data = image->image_surface_get_data(image->surface);
    if (!data)
        return false;
    const int stride = image->image_surface_get_stride(image->surface);
    for (int y = 0; y < image->height; y++) {
        unsigned char *row = data + (size_t)y * stride;
        for (int x = 0; x < image->width; x++) {
            const uint32_t argb = ((uint32_t)pixels[3] << 24) | ((uint32_t)pixels[0] << 16)
                | ((uint32_t)pixels[1] << 8) | pixels[2];
            memcpy(row + x * 4, &argb, sizeof(argb));
            pixels += 4;
        }
    }
    image->surface_mark_dirty(image->surface);
    return true;
}

void openfl_cairo_paint_image(void *handle, void *source, double alpha, bool smoothing)
{
    OpenflCairo *target = handle;
    OpenflCairo *image = source;
    target->set_source_surface(target->context, image->surface, 0, 0);
    /* CAIRO_FILTER_GOOD or CAIRO_FILTER_NEAREST. */
    target->pattern_set_filter(target->get_source(target->context), smoothing ? 1 : 3);
    if (alpha == 1)
        target->paint(target->context);
    else
        target->paint_with_alpha(target->context, alpha);
}

void openfl_cairo_set_matrix(void *handle, double a, double b, double c, double d, double tx, double ty)
{
    OpenflCairo *image = handle;
    const cairo_matrix_t matrix = {a, b, c, d, tx, ty};
    image->set_matrix(image->context, &matrix);
}

#define DRAW_0(name) \
    void openfl_cairo_##name(void *handle) { \
        OpenflCairo *image = handle; \
        image->name(image->context); \
    }
#define DRAW_1(name, type) \
    void openfl_cairo_##name(void *handle, type value) { \
        OpenflCairo *image = handle; \
        image->name(image->context, value); \
    }
#define DRAW_2(name) \
    void openfl_cairo_##name(void *handle, double x, double y) { \
        OpenflCairo *image = handle; \
        image->name(image->context, x, y); \
    }

DRAW_0(identity_matrix)
DRAW_2(translate)
DRAW_2(scale)
DRAW_1(rotate, double)
DRAW_0(save)
DRAW_0(restore)
DRAW_0(push_group)
DRAW_1(push_group_with_content, int)
DRAW_0(pop_group_to_source)
DRAW_0(new_path)
DRAW_0(close_path)
DRAW_2(move_to)
DRAW_2(line_to)
DRAW_2(rel_move_to)
DRAW_2(rel_line_to)
DRAW_0(clip)
DRAW_0(clip_preserve)
DRAW_0(reset_clip)
DRAW_0(copy_page)
DRAW_0(show_page)
DRAW_1(set_operator, int)
DRAW_1(set_antialias, int)
DRAW_1(set_fill_rule, int)
DRAW_1(set_line_cap, int)
DRAW_1(set_line_join, int)
DRAW_1(set_line_width, double)
DRAW_1(set_miter_limit, double)
DRAW_1(set_tolerance, double)
DRAW_0(fill)
DRAW_0(fill_preserve)
DRAW_0(stroke)
DRAW_0(stroke_preserve)
DRAW_0(paint)
DRAW_1(paint_with_alpha, double)

void openfl_cairo_quadratic_to(void *handle, double cx, double cy, double x, double y)
{
    OpenflCairo *image = handle;
    double current_x = cx;
    double current_y = cy;
    if (image->has_current_point(image->context))
        image->get_current_point(image->context, &current_x, &current_y);
    else
        image->move_to(image->context, cx, cy);
    const double weight = 2.0 / 3.0;
    image->curve_to(image->context, current_x + weight * (cx - current_x), current_y + weight * (cy - current_y),
        x + weight * (cx - x), y + weight * (cy - y), x, y);
}

void openfl_cairo_curve_to(void *handle, double x1, double y1, double x2, double y2, double x3, double y3)
{
    OpenflCairo *image = handle;
    image->curve_to(image->context, x1, y1, x2, y2, x3, y3);
}

void openfl_cairo_rel_curve_to(void *handle, double x1, double y1, double x2, double y2, double x3, double y3)
{
    OpenflCairo *image = handle;
    image->rel_curve_to(image->context, x1, y1, x2, y2, x3, y3);
}

void openfl_cairo_arc(void *handle, double x, double y, double radius, double start, double end)
{
    OpenflCairo *image = handle;
    image->arc(image->context, x, y, radius, start, end);
}

void openfl_cairo_arc_negative(void *handle, double x, double y, double radius, double start, double end)
{
    OpenflCairo *image = handle;
    image->arc_negative(image->context, x, y, radius, start, end);
}

void openfl_cairo_rectangle(void *handle, double x, double y, double width, double height)
{
    OpenflCairo *image = handle;
    image->rectangle(image->context, x, y, width, height);
}

void openfl_cairo_set_source(void *handle, double red, double green, double blue, double alpha)
{
    OpenflCairo *image = handle;
    image->set_source_rgba(image->context, red, green, blue, alpha);
}

double openfl_cairo_get_line_width(void *handle)
{
    OpenflCairo *image = handle;
    return image->get_line_width(image->context);
}

#define QUERY_0(result, name) \
    result openfl_cairo_##name(void *handle) { \
        OpenflCairo *image = handle; \
        return image->name(image->context); \
    }

QUERY_0(int, status)
QUERY_0(int, get_antialias)
QUERY_0(int, get_fill_rule)
QUERY_0(int, get_line_cap)
QUERY_0(int, get_line_join)
QUERY_0(int, get_operator)
QUERY_0(double, get_miter_limit)
QUERY_0(double, get_tolerance)
QUERY_0(int, get_dash_count)
QUERY_0(bool, has_current_point)

#define QUERY_POINT(name) \
    bool openfl_cairo_##name(void *handle, double x, double y) { \
        OpenflCairo *image = handle; \
        return image->name(image->context, x, y) != 0; \
    }

QUERY_POINT(in_clip)
QUERY_POINT(in_fill)
QUERY_POINT(in_stroke)

#define EXTENTS(name) \
    void openfl_cairo_##name(void *handle, double x1, double y1, double x2, double y2) { \
        OpenflCairo *image = handle; \
        image->name(image->context, &x1, &y1, &x2, &y2); \
    }

EXTENTS(clip_extents)
EXTENTS(fill_extents)
EXTENTS(stroke_extents)

bool openfl_cairo_get_dash(void *handle, unsigned char *destination, int count)
{
    OpenflCairo *image = handle;
    if (!destination || count <= 0 || count > INT32_MAX / 8 || count != image->get_dash_count(image->context)) return false;
    size_t length = (size_t)count * sizeof(double);
    double *dashes = malloc(length);
    if (!dashes) return false;
    image->get_dash(image->context, dashes, NULL);
    memcpy(destination, dashes, length);
    free(dashes);
    return true;
}

bool openfl_cairo_set_dash(void *handle, const unsigned char *source, int count)
{
    OpenflCairo *image = handle;
    if (count == 0) {
        image->set_dash(image->context, NULL, 0, 0);
        return true;
    }
    if (!source || count < 0 || count > INT32_MAX / 8) return false;
    size_t length = (size_t)count * sizeof(double);
    double *dashes = malloc(length);
    if (!dashes) return false;
    memcpy(dashes, source, length);
    image->set_dash(image->context, dashes, count, 0);
    free(dashes);
    return true;
}

void openfl_cairo_get_current_point(void *handle, unsigned char *destination)
{
    OpenflCairo *image = handle;
    double point[2] = {0, 0};
    image->get_current_point(image->context, &point[0], &point[1]);
    memcpy(destination, point, sizeof(point));
}

void openfl_cairo_get_matrix(void *handle, unsigned char *destination)
{
    OpenflCairo *image = handle;
    cairo_matrix_t matrix;
    image->get_matrix(image->context, &matrix);
    memcpy(destination, &matrix, sizeof(matrix));
}

void openfl_cairo_transform(void *handle, double a, double b, double c, double d, double tx, double ty)
{
    OpenflCairo *image = handle;
    cairo_matrix_t matrix = {a, b, c, d, tx, ty};
    image->transform(image->context, &matrix);
}

#ifdef OPENFL_HASHLINK
DEFINE_PRIM(_BYTES, create, _I32 _I32);
DEFINE_PRIM(_BYTES, create_for_data, _BYTES _I32 _I32 _I32 _I32 _I32 _I32);
DEFINE_PRIM(_BYTES, context_for_surface, _BYTES);
DEFINE_PRIM(_BYTES, context_for_group_target, _BYTES);
DEFINE_PRIM(_I32, surface_format, _BYTES);
DEFINE_PRIM(_I32, surface_width, _BYTES);
DEFINE_PRIM(_I32, surface_height, _BYTES);
DEFINE_PRIM(_I32, surface_stride, _BYTES);
DEFINE_PRIM(_I32, stride_for_width, _I32 _I32);
DEFINE_PRIM(_VOID, close, _BYTES);
DEFINE_PRIM(_BYTES, create_ft_font_face, _BYTES _I32 _I32);
DEFINE_PRIM(_BYTES, get_font_face, _BYTES);
DEFINE_PRIM(_VOID, set_font_face, _BYTES _BYTES);
DEFINE_PRIM(_I32, font_face_status, _BYTES);
DEFINE_PRIM(_VOID, set_font_size, _BYTES _F64);
DEFINE_PRIM(_BOOL, show_glyphs, _BYTES _BYTES _I32);
DEFINE_PRIM(_VOID, show_text, _BYTES _BYTES);
DEFINE_PRIM(_VOID, text_path, _BYTES _BYTES);
DEFINE_PRIM(_I32, version, _NO_ARG);
DEFINE_PRIM(_I32, version_string, _BYTES _I32);
DEFINE_PRIM(_BYTES, create_font_options, _BYTES);
DEFINE_PRIM(_VOID, set_font_options, _BYTES _BYTES);
DEFINE_PRIM(_I32, font_options_get, _BYTES _I32);
DEFINE_PRIM(_VOID, font_options_set, _BYTES _I32 _I32);
DEFINE_PRIM(_VOID, arc_negative, _BYTES _F64 _F64 _F64 _F64 _F64);
DEFINE_PRIM(_VOID, rel_move_to, _BYTES _F64 _F64);
DEFINE_PRIM(_VOID, rel_line_to, _BYTES _F64 _F64);
DEFINE_PRIM(_VOID, rel_curve_to, _BYTES _F64 _F64 _F64 _F64 _F64 _F64);
DEFINE_PRIM(_VOID, clip_preserve, _BYTES);
DEFINE_PRIM(_VOID, copy_page, _BYTES);
DEFINE_PRIM(_VOID, show_page, _BYTES);
DEFINE_PRIM(_VOID, clip_extents, _BYTES _F64 _F64 _F64 _F64);
DEFINE_PRIM(_VOID, fill_extents, _BYTES _F64 _F64 _F64 _F64);
DEFINE_PRIM(_VOID, stroke_extents, _BYTES _F64 _F64 _F64 _F64);
DEFINE_PRIM(_BOOL, in_clip, _BYTES _F64 _F64);
DEFINE_PRIM(_BOOL, in_fill, _BYTES _F64 _F64);
DEFINE_PRIM(_BOOL, in_stroke, _BYTES _F64 _F64);
DEFINE_PRIM(_F64, get_miter_limit, _BYTES);
DEFINE_PRIM(_VOID, set_miter_limit, _BYTES _F64);
DEFINE_PRIM(_F64, get_tolerance, _BYTES);
DEFINE_PRIM(_VOID, set_tolerance, _BYTES _F64);
DEFINE_PRIM(_I32, get_dash_count, _BYTES);
DEFINE_PRIM(_BOOL, get_dash, _BYTES _BYTES _I32);
DEFINE_PRIM(_BOOL, set_dash, _BYTES _BYTES _I32);
DEFINE_PRIM(_VOID, flush, _BYTES);
DEFINE_PRIM(_VOID, set_source_surface, _BYTES _BYTES _F64 _F64);
DEFINE_PRIM(_BYTES, create_pattern, _I32 _BYTES _F64 _F64 _F64 _F64 _F64 _F64);
DEFINE_PRIM(_VOID, set_source_pattern, _BYTES _BYTES);
DEFINE_PRIM(_VOID, push_group, _BYTES);
DEFINE_PRIM(_VOID, push_group_with_content, _BYTES _I32);
DEFINE_PRIM(_BYTES, pop_group, _BYTES);
DEFINE_PRIM(_VOID, pop_group_to_source, _BYTES);
DEFINE_PRIM(_VOID, mask, _BYTES _BYTES);
DEFINE_PRIM(_VOID, mask_surface, _BYTES _BYTES _F64 _F64);
DEFINE_PRIM(_VOID, pattern_add_stop, _BYTES _F64 _F64 _F64 _F64 _F64);
DEFINE_PRIM(_I32, pattern_stop_count, _BYTES);
DEFINE_PRIM(_I32, pattern_get_extend, _BYTES);
DEFINE_PRIM(_VOID, pattern_set_extend, _BYTES _I32);
DEFINE_PRIM(_I32, pattern_get_filter, _BYTES);
DEFINE_PRIM(_VOID, pattern_set_filter, _BYTES _I32);
DEFINE_PRIM(_VOID, pattern_get_matrix, _BYTES _BYTES);
DEFINE_PRIM(_VOID, pattern_set_matrix, _BYTES _F64 _F64 _F64 _F64 _F64 _F64);
DEFINE_PRIM(_BOOL, copy_pixels, _BYTES _BYTES _I32);
DEFINE_PRIM(_BOOL, replace_pixels, _BYTES _BYTES _I32);
DEFINE_PRIM(_VOID, paint_image, _BYTES _BYTES _F64 _BOOL);
DEFINE_PRIM(_VOID, set_matrix, _BYTES _F64 _F64 _F64 _F64 _F64 _F64);
DEFINE_PRIM(_VOID, get_matrix, _BYTES _BYTES);
DEFINE_PRIM(_VOID, transform, _BYTES _F64 _F64 _F64 _F64 _F64 _F64);
DEFINE_PRIM(_VOID, identity_matrix, _BYTES);
DEFINE_PRIM(_VOID, translate, _BYTES _F64 _F64);
DEFINE_PRIM(_VOID, scale, _BYTES _F64 _F64);
DEFINE_PRIM(_VOID, rotate, _BYTES _F64);
DEFINE_PRIM(_VOID, save, _BYTES);
DEFINE_PRIM(_VOID, restore, _BYTES);
DEFINE_PRIM(_VOID, new_path, _BYTES);
DEFINE_PRIM(_VOID, close_path, _BYTES);
DEFINE_PRIM(_VOID, move_to, _BYTES _F64 _F64);
DEFINE_PRIM(_VOID, line_to, _BYTES _F64 _F64);
DEFINE_PRIM(_VOID, quadratic_to, _BYTES _F64 _F64 _F64 _F64);
DEFINE_PRIM(_VOID, curve_to, _BYTES _F64 _F64 _F64 _F64 _F64 _F64);
DEFINE_PRIM(_VOID, arc, _BYTES _F64 _F64 _F64 _F64 _F64);
DEFINE_PRIM(_VOID, rectangle, _BYTES _F64 _F64 _F64 _F64);
DEFINE_PRIM(_VOID, clip, _BYTES);
DEFINE_PRIM(_VOID, reset_clip, _BYTES);
DEFINE_PRIM(_VOID, set_source, _BYTES _F64 _F64 _F64 _F64);
DEFINE_PRIM(_VOID, set_operator, _BYTES _I32);
DEFINE_PRIM(_VOID, set_antialias, _BYTES _I32);
DEFINE_PRIM(_VOID, set_fill_rule, _BYTES _I32);
DEFINE_PRIM(_VOID, set_line_cap, _BYTES _I32);
DEFINE_PRIM(_VOID, set_line_join, _BYTES _I32);
DEFINE_PRIM(_F64, get_line_width, _BYTES);
DEFINE_PRIM(_VOID, set_line_width, _BYTES _F64);
DEFINE_PRIM(_VOID, fill, _BYTES);
DEFINE_PRIM(_VOID, fill_preserve, _BYTES);
DEFINE_PRIM(_VOID, stroke, _BYTES);
DEFINE_PRIM(_VOID, stroke_preserve, _BYTES);
DEFINE_PRIM(_VOID, paint, _BYTES);
DEFINE_PRIM(_VOID, paint_with_alpha, _BYTES _F64);
DEFINE_PRIM(_I32, status, _BYTES);
DEFINE_PRIM(_I32, get_antialias, _BYTES);
DEFINE_PRIM(_I32, get_fill_rule, _BYTES);
DEFINE_PRIM(_I32, get_line_cap, _BYTES);
DEFINE_PRIM(_I32, get_line_join, _BYTES);
DEFINE_PRIM(_I32, get_operator, _BYTES);
DEFINE_PRIM(_BOOL, has_current_point, _BYTES);
DEFINE_PRIM(_VOID, get_current_point, _BYTES _BYTES);
#endif
