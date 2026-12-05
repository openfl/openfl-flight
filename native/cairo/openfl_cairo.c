#include "openfl_cairo.h"

#include <stdint.h>
#include <stdlib.h>
#include <string.h>

#ifdef _WIN32
#include <windows.h>
#else
#include <dlfcn.h>
#endif

typedef struct _cairo cairo_t;
typedef struct _cairo_surface cairo_surface_t;
typedef struct _cairo_pattern cairo_pattern_t;
typedef struct cairo_matrix {
    double xx, yx, xy, yy, x0, y0;
} cairo_matrix_t;

#define CAIRO_FUNCTIONS(X) \
    X(cairo_surface_t *, image_surface_create, (int format, int width, int height)) \
    X(unsigned char *, image_surface_get_data, (cairo_surface_t *surface)) \
    X(int, image_surface_get_stride, (cairo_surface_t *surface)) \
    X(void, surface_destroy, (cairo_surface_t *surface)) \
    X(void, surface_flush, (cairo_surface_t *surface)) \
    X(void, surface_mark_dirty, (cairo_surface_t *surface)) \
    X(int, surface_status, (cairo_surface_t *surface)) \
    X(cairo_t *, create, (cairo_surface_t *surface)) \
    X(void, destroy, (cairo_t *context)) \
    X(int, status, (cairo_t *context)) \
    X(void, set_matrix, (cairo_t *context, const cairo_matrix_t *matrix)) \
    X(void, identity_matrix, (cairo_t *context)) \
    X(void, translate, (cairo_t *context, double x, double y)) \
    X(void, scale, (cairo_t *context, double x, double y)) \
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
    X(cairo_pattern_t *, get_source, (cairo_t *context)) \
    X(void, pattern_set_filter, (cairo_pattern_t *pattern, int filter)) \
    X(void, set_operator, (cairo_t *context, int op)) \
    X(void, set_antialias, (cairo_t *context, int antialias)) \
    X(double, get_line_width, (cairo_t *context)) \
    X(void, set_line_width, (cairo_t *context, double width)) \
    X(void, fill, (cairo_t *context)) \
    X(void, fill_preserve, (cairo_t *context)) \
    X(void, stroke, (cairo_t *context)) \
    X(void, stroke_preserve, (cairo_t *context)) \
    X(void, paint, (cairo_t *context)) \
    X(void, paint_with_alpha, (cairo_t *context, double alpha))

typedef struct OpenflCairo {
    void *library;
    cairo_t *context;
    cairo_surface_t *surface;
    int width, height;
#define DECLARE_FUNCTION(result, name, arguments) result (*name) arguments;
    CAIRO_FUNCTIONS(DECLARE_FUNCTION)
#undef DECLARE_FUNCTION
} OpenflCairo;

static void *open_library(void)
{
#ifdef _WIN32
    return LoadLibraryA("libcairo-2.dll");
#elif defined(__APPLE__)
    return dlopen("libcairo.2.dylib", RTLD_LOCAL | RTLD_NOW);
#else
    return dlopen("libcairo.so.2", RTLD_LOCAL | RTLD_NOW);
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
    if (image->library) {
#ifdef _WIN32
        FreeLibrary((HMODULE)image->library);
#else
        dlclose(image->library);
#endif
    }
    free(image);
}

void *openfl_cairo_create(int width, int height)
{
    if (width <= 0 || height <= 0 || width > INT32_MAX / 4 / height)
        return NULL;
    OpenflCairo *image = calloc(1, sizeof(*image));
    if (!image)
        return NULL;
    image->library = open_library();
    if (!image->library)
        goto failed;

#define LOAD_FUNCTION(result, name, arguments) \
    image->name = (result (*) arguments)load_symbol(image->library, "cairo_" #name); \
    if (!image->name) goto failed;
    CAIRO_FUNCTIONS(LOAD_FUNCTION)
#undef LOAD_FUNCTION

    /* cairo_image_surface_create(CAIRO_FORMAT_ARGB32, width, height). */
    image->surface = image->image_surface_create(0, width, height);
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

bool openfl_cairo_copy_pixels(void *handle, unsigned char *out, int length)
{
    OpenflCairo *image = handle;
    if (!image || !out || length != image->width * image->height * 4)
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
    if (!image || !pixels || length != image->width * image->height * 4)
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
DRAW_0(save)
DRAW_0(restore)
DRAW_0(new_path)
DRAW_0(close_path)
DRAW_2(move_to)
DRAW_2(line_to)
DRAW_0(clip)
DRAW_0(reset_clip)
DRAW_1(set_operator, int)
DRAW_1(set_antialias, int)
DRAW_1(set_line_width, double)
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

void openfl_cairo_arc(void *handle, double x, double y, double radius, double start, double end)
{
    OpenflCairo *image = handle;
    image->arc(image->context, x, y, radius, start, end);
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

#ifdef OPENFL_HASHLINK
#define HL_NAME(name) openfl_cairo_##name
#include <hl.h>

DEFINE_PRIM(_BYTES, create, _I32 _I32);
DEFINE_PRIM(_VOID, close, _BYTES);
DEFINE_PRIM(_BOOL, copy_pixels, _BYTES _BYTES _I32);
DEFINE_PRIM(_BOOL, replace_pixels, _BYTES _BYTES _I32);
DEFINE_PRIM(_VOID, paint_image, _BYTES _BYTES _F64 _BOOL);
DEFINE_PRIM(_VOID, set_matrix, _BYTES _F64 _F64 _F64 _F64 _F64 _F64);
DEFINE_PRIM(_VOID, identity_matrix, _BYTES);
DEFINE_PRIM(_VOID, translate, _BYTES _F64 _F64);
DEFINE_PRIM(_VOID, scale, _BYTES _F64 _F64);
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
DEFINE_PRIM(_F64, get_line_width, _BYTES);
DEFINE_PRIM(_VOID, set_line_width, _BYTES _F64);
DEFINE_PRIM(_VOID, fill, _BYTES);
DEFINE_PRIM(_VOID, fill_preserve, _BYTES);
DEFINE_PRIM(_VOID, stroke, _BYTES);
DEFINE_PRIM(_VOID, stroke_preserve, _BYTES);
DEFINE_PRIM(_VOID, paint, _BYTES);
DEFINE_PRIM(_VOID, paint_with_alpha, _BYTES _F64);
#endif
