#include "openfl_cairo.h"

#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#ifdef OPENFL_HASHLINK
#define HL_NAME(name) openfl_cairo_##name
#include <hl.h>
#endif

#ifdef _WIN32
#include <windows.h>
#else
#include <pthread.h>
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
    X(void *, font_face_get_user_data, (cairo_font_face_t *face, const cairo_user_data_key_t *key)) \
    X(int, font_face_get_type, (cairo_font_face_t *face)) \
    X(const char *, font_options_get_variations, (cairo_font_options_t *options)) \
    X(void, font_options_set_variations, (cairo_font_options_t *options, const char *variations)) \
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

/* Cairo, FreeType and HarfBuzz are linked in from the sources vendored in native/thirdparty at the commits Lime
   8.4 pins, as Lime links them, so every machine draws with the same library. The binding keeps its own
   ABI-compatible declarations instead of the libraries' headers, and its tables are filled from the linked symbols. */
#define DECLARE_CAIRO(result, name, arguments) extern result cairo_##name arguments;
CAIRO_FUNCTIONS(DECLARE_CAIRO)
#undef DECLARE_CAIRO

/* The FreeType functions and the one Cairo FreeType function the binding calls through casts at each use */
#define LINKED_SYMBOLS(X) \
    X(FT_Init_FreeType) X(FT_New_Memory_Face) X(FT_Done_FreeType) X(FT_Done_Face) X(FT_Set_Char_Size) \
    X(FT_Load_Glyph) X(FT_Render_Glyph) X(FT_Set_Transform) X(FT_Set_Charmap) X(FT_Get_First_Char) \
    X(FT_Get_Next_Char) X(FT_Outline_Decompose) X(FT_Get_Kerning) X(cairo_ft_font_face_create_for_ft_face) \
    X(FT_Get_Char_Index) X(FT_Get_MM_Var) X(FT_Get_Var_Design_Coordinates) X(FT_Set_Var_Design_Coordinates) \
    X(FT_Done_MM_Var) X(FT_Property_Set)
#define DECLARE_LINKED(name) extern void name(void);
LINKED_SYMBOLS(DECLARE_LINKED)
#undef DECLARE_LINKED

static void *load_symbol(const char *name)
{
#define FIND_LINKED(symbol) if (strcmp(name, #symbol) == 0) return (void *)symbol;
    LINKED_SYMBOLS(FIND_LINKED)
#undef FIND_LINKED
    return NULL;
}

static OpenflCairo cairo_api;

static void load_cairo(void)
{
#define LOAD_FUNCTION(result, name, arguments) cairo_api.name = cairo_##name;
    CAIRO_FUNCTIONS(LOAD_FUNCTION)
#undef LOAD_FUNCTION
    cairo_api.library = &cairo_api;
}

#ifdef _WIN32
static BOOL CALLBACK initialize_cairo(PINIT_ONCE once, PVOID parameter, PVOID *context)
{
    (void)once;
    (void)parameter;
    (void)context;
    load_cairo();
    return TRUE;
}
#endif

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
#ifdef _WIN32
    static INIT_ONCE once = INIT_ONCE_STATIC_INIT;
    InitOnceExecuteOnce(&once, initialize_cairo, NULL, NULL);
#else
    static pthread_once_t once = PTHREAD_ONCE_INIT;
    pthread_once(&once, load_cairo);
#endif
    if (!cairo_api.library) return NULL;

#ifdef OPENFL_HASHLINK
    OpenflCairo *image = (OpenflCairo *)hl_gc_alloc_finalizer(sizeof(OpenflCairo));
#else
    OpenflCairo *image = malloc(sizeof(OpenflCairo));
#endif
    if (!image) return NULL;
    *image = cairo_api;
#ifdef OPENFL_HASHLINK
    image->finalize = openfl_cairo_close;
#endif
    return image;
}

typedef struct {
    void *library;
    void *face;
    unsigned char *bytes;
    int (*done_library)(void *library);
    int (*done_face)(void *face);
    /* A face can be shared by a Lime Font, the HarfBuzz fonts made from it and the Cairo faces that wrap it */
    unsigned int references;
} FreeTypeFace;

static const cairo_user_data_key_t free_type_key = {0};

static void close_free_type_face(void *data)
{
    FreeTypeFace *font = data;
    if (!font || --font->references > 0) return;
    if (font->face) font->done_face(font->face);
    if (font->library) font->done_library(font->library);
    free(font->bytes);
    free(font);
}

static FreeTypeFace *open_free_type_face_at(const unsigned char *bytes, int length, bool copy, int index)
{
    if (!bytes || length <= 0 || index < 0) return NULL;
    FreeTypeFace *font = calloc(1, sizeof(*font));
    if (!font) return NULL;
    font->references = 1;
    int (*init)(void **) = (int (*)(void **))load_symbol("FT_Init_FreeType");
    int (*new_face)(void *, const unsigned char *, long, long, void **) =
        (int (*)(void *, const unsigned char *, long, long, void **))load_symbol("FT_New_Memory_Face");
    font->done_library = (int (*)(void *))load_symbol("FT_Done_FreeType");
    font->done_face = (int (*)(void *))load_symbol("FT_Done_Face");
    if (!init || !new_face || !font->done_library || !font->done_face || init(&font->library) != 0) goto failed;

    if (copy) {
        font->bytes = malloc((size_t)length);
        if (!font->bytes) goto failed;
        memcpy(font->bytes, bytes, (size_t)length);
        bytes = font->bytes;
    }
    if (new_face(font->library, bytes, length, index, &font->face) != 0) goto failed;
    return font;

failed:
    close_free_type_face(font);
    return NULL;
}

static FreeTypeFace *open_free_type_face(const unsigned char *bytes, int length, bool copy)
{
    return open_free_type_face_at(bytes, length, copy, 0);
}

/* Public FreeType ABI prefixes used to read the active slot without development headers. */
typedef struct {
    void *data;
    void (*finalize)(void *);
} FreeTypeGeneric;

typedef struct {
    long num_faces, face_index, face_flags, style_flags, num_glyphs;
    char *family_name, *style_name;
    int num_fixed_sizes;
    void *available_sizes;
    int num_charmaps;
    void **charmaps;
    FreeTypeGeneric generic;
    long x_min, y_min, x_max, y_max;
    unsigned short units_per_em;
    short ascender, descender, height, max_advance_width, max_advance_height;
    short underline_position, underline_thickness;
    void *glyph;
} FreeTypeFaceRecord;

typedef struct {
    unsigned int rows, width;
    int pitch;
    unsigned char *buffer;
    unsigned short num_grays;
    unsigned char pixel_mode, palette_mode;
    void *palette;
} FreeTypeBitmap;

typedef struct {
    long x, y;
} FreeTypeVector;

typedef struct {
    short contours, points;
    FreeTypeVector *positions;
    char *tags;
    short *ends;
    int flags;
} FreeTypeOutline;

typedef struct {
    void *library, *face, *next;
    unsigned int glyph_index;
    FreeTypeGeneric generic;
    long width, height;
    long horizontal_x, horizontal_y, horizontal_advance;
    long vertical_x, vertical_y, vertical_advance;
    long linear_horizontal_advance, linear_vertical_advance, advance_x, advance_y;
    uint32_t format;
    FreeTypeBitmap bitmap;
    int bitmap_left, bitmap_top;
    FreeTypeOutline outline;
} FreeTypeGlyphSlotRecord;

enum {
    FREE_TYPE_LOAD_NO_BITMAP = 1 << 3,
    FREE_TYPE_LOAD_FORCE_AUTOHINT = 1 << 5,
    FREE_TYPE_FACE_KERNING = 1 << 6,
    FREE_TYPE_RENDER_NORMAL = 0,
    FREE_TYPE_PIXEL_MODE_MONO = 1,
    FREE_TYPE_PIXEL_MODE_GRAY = 2,
    FREE_TYPE_PIXEL_MODE_LCD = 5,
    FREE_TYPE_PIXEL_MODE_BGRA = 7,
    FREE_TYPE_LOAD_NO_HINTING = 1 << 1,
    FREE_TYPE_FORMAT_OUTLINE = 0x6f75746c,
};

static bool set_free_type_size(FreeTypeFace *font, int point_size, unsigned int dpi)
{
    if (point_size < 0 || point_size > INT32_MAX / 64) return false;
    int (*set_char_size)(void *, long, long, unsigned int, unsigned int) =
        (int (*)(void *, long, long, unsigned int, unsigned int))load_symbol("FT_Set_Char_Size");
    return set_char_size && set_char_size(font->face, 0, (long)point_size * 64, dpi, dpi) == 0;
}

#include "openfl_harfbuzz_impl.h"
#include "openfl_system_fonts_impl.h"

static void *load_free_type_glyph(FreeTypeFace *font, int glyph, int font_size, int32_t flags)
{
    if (glyph < 0) return NULL;
    if (font_size >= 0 && !set_free_type_size(font, font_size, 96)) return NULL;
    int (*load_glyph)(void *, unsigned int, int32_t) =
        (int (*)(void *, unsigned int, int32_t))load_symbol("FT_Load_Glyph");
    if (!load_glyph || load_glyph(font->face, (unsigned int)glyph, flags) != 0) return NULL;

    FreeTypeFaceRecord face;
    memcpy(&face, font->face, sizeof(face));
    return face.glyph;
}

typedef struct {
    int length;
    unsigned char rgba[];
} FreeTypeGlyphPixels;

typedef struct {
    int width, height, left, top;
    unsigned char *pixels;
} FreeTypeCoverage;

static bool copy_free_type_coverage(FreeTypeCoverage *coverage, const FreeTypeGlyphSlotRecord *slot)
{
    const FreeTypeBitmap *bitmap = &slot->bitmap;
    if (bitmap->width == 0 || bitmap->rows == 0) return true;
    if (!bitmap->buffer || bitmap->pixel_mode != FREE_TYPE_PIXEL_MODE_GRAY
        || bitmap->width > (uint32_t)(INT32_MAX / 4) / bitmap->rows
        || bitmap->width > (uint64_t)(bitmap->pitch < 0 ? -(int64_t)bitmap->pitch : bitmap->pitch)) return false;

    int width = (int)bitmap->width;
    int height = (int)bitmap->rows;
    unsigned char *pixels = malloc((size_t)width * height);
    if (!pixels) return false;
    for (int y = 0; y < height; y++)
        memcpy(pixels + (size_t)y * width, bitmap->buffer + (ptrdiff_t)y * bitmap->pitch, (size_t)width);
    *coverage = (FreeTypeCoverage){width, height, slot->bitmap_left, slot->bitmap_top, pixels};
    return true;
}

/* A glyph the font gives as a bitmap of its own, which FreeType loads in place of the outline where the font has one
   at the size, as Lime renders it: 1-bit, grey, LCD or BGRA, as RGBA. `white` gives white with the coverage as alpha,
   as Lime's renderGlyphWithLoadFlags() does, where renderGlyph() gives the coverage in every component. */
static FreeTypeGlyphPixels *copy_free_type_bitmap(const FreeTypeGlyphSlotRecord *slot, bool white, unsigned char *bounds)
{
    const FreeTypeBitmap *bitmap = &slot->bitmap;
    int width;
    switch (bitmap->pixel_mode) {
    case FREE_TYPE_PIXEL_MODE_LCD: width = (int)(bitmap->width / 3); break;
    case FREE_TYPE_PIXEL_MODE_MONO:
    case FREE_TYPE_PIXEL_MODE_GRAY:
    case FREE_TYPE_PIXEL_MODE_BGRA: width = (int)bitmap->width; break;
    default: return NULL;
    }
    int height = (int)bitmap->rows;
    if (width <= 0 || height <= 0 || !bitmap->buffer || width > (INT32_MAX / 4) / height) return NULL;
    int pixel_length = width * height * 4;
    FreeTypeGlyphPixels *image = calloc(1, sizeof(*image) + (size_t)pixel_length);
    if (!image) return NULL;
    image->length = pixel_length;
    const int32_t geometry[] = {width, height, slot->bitmap_left, slot->bitmap_top};
    memcpy(bounds, geometry, sizeof(geometry));
    int pitch = bitmap->pitch;
    for (int y = 0; y < height; y++) {
        /* A negative pitch has the bottom row first */
        const unsigned char *row = pitch >= 0 ? bitmap->buffer + (ptrdiff_t)y * pitch : bitmap->buffer + (ptrdiff_t)(height - 1 - y) * -pitch;
        unsigned char *pixel = image->rgba + (size_t)y * width * 4;
        for (int x = 0; x < width; x++, pixel += 4) {
            unsigned char r, g, b, a;
            switch (bitmap->pixel_mode) {
            case FREE_TYPE_PIXEL_MODE_LCD:
                r = row[x * 3];
                g = row[x * 3 + 1];
                b = row[x * 3 + 2];
                a = (unsigned char)((r + g + b) / 3);
                if (white) r = g = b = 255;
                break;
            case FREE_TYPE_PIXEL_MODE_MONO:
                a = (row[x >> 3] & (0x80 >> (x & 7))) ? 255 : 0;
                r = g = b = white ? 255 : a;
                break;
            case FREE_TYPE_PIXEL_MODE_GRAY:
                a = row[x];
                r = g = b = white ? 255 : a;
                break;
            default:
                b = row[x * 4];
                g = row[x * 4 + 1];
                r = row[x * 4 + 2];
                a = row[x * 4 + 3];
                break;
            }
            pixel[0] = r;
            pixel[1] = g;
            pixel[2] = b;
            pixel[3] = a;
        }
    }
    return image;
}

/* renderGlyph(): the glyph at the face's size as Lime renders it for LCD, shifted right `subpixel` 64ths of a pixel */
static FreeTypeGlyphPixels *render_lime_glyph(FreeTypeFace *font, int glyph, long subpixel, unsigned char *bounds)
{
    if (!bounds) return NULL;
    FreeTypeGlyphPixels *image = NULL;
    FreeTypeCoverage coverage[3] = {{0}};
    int (*render_glyph)(void *, int) = (int (*)(void *, int))load_symbol("FT_Render_Glyph");
    void (*set_transform)(void *, const void *, const FreeTypeVector *) =
        (void (*)(void *, const void *, const FreeTypeVector *))load_symbol("FT_Set_Transform");
    if (!render_glyph || !set_transform) return NULL;

    /* A font's own bitmap is given as it is, which the shifted samples below can't take */
    void *loaded = load_free_type_glyph(font, glyph, -1, FREE_TYPE_LOAD_FORCE_AUTOHINT);
    if (!loaded) return NULL;
    FreeTypeGlyphSlotRecord first;
    memcpy(&first, loaded, sizeof(first));
    if (first.format != FREE_TYPE_FORMAT_OUTLINE) {
        if (render_glyph(loaded, FREE_TYPE_RENDER_NORMAL) != 0) return NULL;
        memcpy(&first, loaded, sizeof(first));
        return copy_free_type_bitmap(&first, false, bounds);
    }

    // Lime uses Harmony's three shifted grayscale samples even when the system FreeType uses LCD filtering.
    const FreeTypeVector offsets[] = {{21 + subpixel, 0}, {subpixel, 0}, {-21 + subpixel, 0}};
    int64_t left = INT64_MAX, right = INT64_MIN, bottom = INT64_MAX, top = INT64_MIN;
    for (int channel = 0; channel < 3; channel++) {
        set_transform(font->face, NULL, &offsets[channel]);
        void *glyph_slot = load_free_type_glyph(font, glyph, -1, FREE_TYPE_LOAD_FORCE_AUTOHINT);
        if (!glyph_slot || render_glyph(glyph_slot, FREE_TYPE_RENDER_NORMAL) != 0) goto done;
        FreeTypeGlyphSlotRecord slot;
        memcpy(&slot, glyph_slot, sizeof(slot));
        FreeTypeCoverage *sample = &coverage[channel];
        if (!copy_free_type_coverage(sample, &slot)) goto done;
        if (!sample->pixels) continue;
        if (sample->left < left) left = sample->left;
        if (sample->top > top) top = sample->top;
        int64_t sample_right = (int64_t)sample->left + sample->width;
        int64_t sample_bottom = (int64_t)sample->top - sample->height;
        if (sample_right > right) right = sample_right;
        if (sample_bottom < bottom) bottom = sample_bottom;
    }
    if (left > right || bottom > top) goto done;
    int64_t width = right - left;
    int64_t height = top - bottom;
    if (height == 0 || width == 0 || width > (INT32_MAX / 4) / height) goto done;
    int pixel_length = (int)(width * height * 4);
    image = calloc(1, sizeof(*image) + (size_t)pixel_length);
    if (!image) goto done;
    image->length = pixel_length;
    const int32_t geometry[] = {(int32_t)width, (int32_t)height, (int32_t)left, (int32_t)top};
    memcpy(bounds, geometry, sizeof(geometry));
    for (int channel = 0; channel < 3; channel++) {
        const FreeTypeCoverage *sample = &coverage[channel];
        if (!sample->pixels) continue;
        const size_t x_offset = (size_t)(sample->left - left);
        const size_t y_offset = (size_t)(top - sample->top);
        for (int y = 0; y < sample->height; y++) {
            unsigned char *pixel = image->rgba + ((y_offset + y) * (size_t)width + x_offset) * 4 + channel;
            const unsigned char *row = sample->pixels + (size_t)y * sample->width;
            for (int x = 0; x < sample->width; x++) pixel[x * 4] = row[x];
        }
    }
    for (int offset = 0; offset < pixel_length; offset += 4) {
        unsigned char *pixel = image->rgba + offset;
        pixel[3] = (unsigned char)((pixel[0] + pixel[1] + pixel[2]) / 3);
    }

done:
    set_transform(font->face, NULL, NULL);
    for (int channel = 0; channel < 3; channel++) free(coverage[channel].pixels);
    return image;
}

/* renderGlyphWithLoadFlags() with flags: Lime's FT_LOAD_NO_BITMAP | FT_LOAD_DEFAULT | flags, rendered normally, or in
   the mode the flags' load target names where they ask FT_LOAD_RENDER */
static FreeTypeGlyphPixels *render_glyph_with_flags(FreeTypeFace *font, int glyph, int flags, long subpixel, unsigned char *bounds)
{
    if (!bounds) return NULL;
    int (*render_glyph)(void *, int) = (int (*)(void *, int))load_symbol("FT_Render_Glyph");
    void (*set_transform)(void *, const void *, const FreeTypeVector *) =
        (void (*)(void *, const void *, const FreeTypeVector *))load_symbol("FT_Set_Transform");
    if (!render_glyph || !set_transform) return NULL;
    const FreeTypeVector delta = {subpixel, 0};
    if (subpixel != 0) set_transform(font->face, NULL, &delta);
    void *loaded = load_free_type_glyph(font, glyph, -1, FREE_TYPE_LOAD_NO_BITMAP | flags);
    if (subpixel != 0) set_transform(font->face, NULL, NULL);
    if (!loaded || render_glyph(loaded, FREE_TYPE_RENDER_NORMAL) != 0) return NULL;
    FreeTypeGlyphSlotRecord slot;
    memcpy(&slot, loaded, sizeof(slot));
    return copy_free_type_bitmap(&slot, true, bounds);
}

bool openfl_cairo_copy_ft_glyph(void *handle, unsigned char *destination, int length)
{
    const FreeTypeGlyphPixels *image = handle;
    if (!image || !destination || length != image->length) return false;
    memcpy(destination, image->rgba, (size_t)length);
    return true;
}

void openfl_cairo_free_ft_glyph(void *handle) { free(handle); }

typedef struct {
    void *face;
    unsigned int encoding;
    unsigned short platform_id, encoding_id;
} FreeTypeCharMap;

typedef struct {
    int (*move)(const FreeTypeVector *, void *);
    int (*line)(const FreeTypeVector *, void *);
    int (*conic)(const FreeTypeVector *, const FreeTypeVector *, void *);
    int (*cubic)(const FreeTypeVector *, const FreeTypeVector *, const FreeTypeVector *, void *);
    int shift;
    long delta;
} FreeTypeOutlineCallbacks;

typedef struct {
    size_t length, capacity;
    unsigned char *bytes;
    FreeTypeVector position;
    bool failed;
} FreeTypeOutlineData;

static bool append_outline_data(FreeTypeOutlineData *data, const void *bytes, size_t length)
{
    if (data->failed) return false;
    if (length <= INT32_MAX - data->length) {
        size_t size = data->length + length;
        if (size <= data->capacity) {
            if (length > 0) memcpy(data->bytes + data->length, bytes, length);
            data->length = size;
            return true;
        }
        size_t capacity = data->capacity ? data->capacity * 2 : 4096;
        if (capacity < size || capacity > INT32_MAX) capacity = size;
        unsigned char *buffer = realloc(data->bytes, capacity);
        if (buffer) {
            data->bytes = buffer;
            data->capacity = capacity;
            memcpy(data->bytes + data->length, bytes, length);
            data->length = size;
            return true;
        }
    }
    data->failed = true;
    return false;
}

static bool append_outline_int(FreeTypeOutlineData *data, int32_t value)
{
    return append_outline_data(data, &value, sizeof(value));
}

/* A string as its length and its bytes, or a length of -1 for none */
static bool append_outline_string(FreeTypeOutlineData *data, const char *value)
{
    if (!value) return append_outline_int(data, -1);
    size_t length = strlen(value);
    return length <= INT32_MAX && append_outline_int(data, (int32_t)length) && append_outline_data(data, value, length);
}

static int append_outline_command(FreeTypeOutlineData *data, int32_t operation, const FreeTypeVector *points, int count)
{
    int32_t command[7] = {operation};
    FreeTypeVector previous = operation == 1 ? (FreeTypeVector){0, 0} : data->position;
    for (int i = 0; i < count; i++) {
        command[1 + i * 2] = (int32_t)(points[i].x - previous.x);
        command[2 + i * 2] = (int32_t)(points[i].y - previous.y);
        previous = points[i];
    }
    data->position = previous;
    return append_outline_data(data, command, (size_t)(1 + count * 2) * sizeof(int32_t)) ? 0 : 1;
}

static int outline_move(const FreeTypeVector *to, void *data) { return append_outline_command(data, 1, to, 1); }
static int outline_line(const FreeTypeVector *to, void *data) { return append_outline_command(data, 2, to, 1); }

static int outline_conic(const FreeTypeVector *control, const FreeTypeVector *to, void *data)
{
    const FreeTypeVector points[] = {*control, *to};
    return append_outline_command(data, 3, points, 2);
}

static int outline_cubic(const FreeTypeVector *first, const FreeTypeVector *second, const FreeTypeVector *to, void *data)
{
    const FreeTypeVector points[] = {*first, *second, *to};
    return append_outline_command(data, 4, points, 3);
}

static bool decompose_free_type_face(FreeTypeFace *font, FreeTypeOutlineData *data, FreeTypeOutlineData *indices, bool hinted)
{
    int (*set_charmap)(void *, void *) = (int (*)(void *, void *))load_symbol("FT_Set_Charmap");
    unsigned long (*first_character)(void *, unsigned int *) =
        (unsigned long (*)(void *, unsigned int *))load_symbol("FT_Get_First_Char");
    unsigned long (*next_character)(void *, unsigned long, unsigned int *) =
        (unsigned long (*)(void *, unsigned long, unsigned int *))load_symbol("FT_Get_Next_Char");
    int (*decompose)(FreeTypeOutline *, const FreeTypeOutlineCallbacks *, void *) =
        (int (*)(FreeTypeOutline *, const FreeTypeOutlineCallbacks *, void *))load_symbol("FT_Outline_Decompose");
    int (*get_kerning)(void *, unsigned int, unsigned int, unsigned int, FreeTypeVector *) =
        (int (*)(void *, unsigned int, unsigned int, unsigned int, FreeTypeVector *))load_symbol("FT_Get_Kerning");
    if (!set_charmap || !first_character || !next_character || !decompose || !get_kerning || !set_free_type_size(font, 320, 72))
        return false;

    FreeTypeFaceRecord face;
    memcpy(&face, font->face, sizeof(face));
    for (int i = 0; i < face.num_charmaps; i++) {
        FreeTypeCharMap map;
        memcpy(&map, face.charmaps[i], sizeof(map));
        if ((map.platform_id == 0 && map.encoding_id == 3) || (map.platform_id == 3 && map.encoding_id == 1))
            set_charmap(font->face, face.charmaps[i]);
    }

    const int32_t metadata[] = {(int32_t)face.face_flags, (int32_t)face.style_flags, face.units_per_em,
        face.ascender, face.descender, face.height};
    if (!append_outline_data(data, metadata, sizeof(metadata)) || !append_outline_string(data, face.family_name)
        || !append_outline_string(data, face.style_name)) return false;
    size_t count_offset = data->length;
    if (!append_outline_int(data, 0)) return false;

    const FreeTypeOutlineCallbacks callbacks = {outline_move, outline_line, outline_conic, outline_cubic, 0, 0};
    unsigned int glyph;
    for (unsigned long character = first_character(font->face, &glyph); glyph != 0;
        character = next_character(font->face, character, &glyph)) {
        void *glyph_slot = load_free_type_glyph(font, (int)glyph, -1,
            FREE_TYPE_LOAD_NO_BITMAP | (hinted ? FREE_TYPE_LOAD_FORCE_AUTOHINT : FREE_TYPE_LOAD_NO_HINTING));
        if (!glyph_slot) continue;
        FreeTypeGlyphSlotRecord slot;
        memcpy(&slot, glyph_slot, sizeof(slot));
        if (slot.format != FREE_TYPE_FORMAT_OUTLINE) continue;
        const int32_t record[] = {(int32_t)character, (int32_t)slot.horizontal_advance, (int32_t)slot.horizontal_x,
            (int32_t)(slot.horizontal_x + slot.width), (int32_t)(slot.horizontal_y - slot.height), (int32_t)slot.horizontal_y, 0};
        size_t record_offset = data->length;
        if (!append_outline_data(data, record, sizeof(record))) return false;
        int error = decompose(&slot.outline, &callbacks, data);
        if (data->failed) return false;
        if (error) {
            data->length = record_offset;
            continue;
        }
        int32_t points = (int32_t)((data->length - record_offset - sizeof(record)) / sizeof(int32_t));
        memcpy(data->bytes + record_offset + sizeof(record) - sizeof(points), &points, sizeof(points));
        if (!append_outline_int(indices, (int32_t)glyph)) return false;
    }
    int32_t count = (int32_t)(indices->length / sizeof(int32_t));
    memcpy(data->bytes + count_offset, &count, sizeof(count));
    count_offset = data->length;
    if (!append_outline_int(data, 0)) return false;
    if (face.face_flags & FREE_TYPE_FACE_KERNING) {
        const uint32_t *glyphs = (const uint32_t *)indices->bytes;
        for (int i = 0; i < count; i++) {
            for (int j = 0; j < count; j++) {
                FreeTypeVector value;
                if (get_kerning(font->face, glyphs[i], glyphs[j], 0, &value) != 0 || (value.x == 0 && value.y == 0)) continue;
                const int32_t pair[] = {i, j, (int32_t)value.x, (int32_t)value.y};
                if (!append_outline_data(data, pair, sizeof(pair))) return false;
            }
        }
    }
    int32_t pairs = (int32_t)((data->length - count_offset - sizeof(pairs)) / (4 * sizeof(pairs)));
    memcpy(data->bytes + count_offset, &pairs, sizeof(pairs));
    return true;
}

static FreeTypeOutlineData *decompose_lime_font(FreeTypeFace *font, bool hinted, unsigned char *result_length)
{
    FreeTypeOutlineData *data = calloc(1, sizeof(*data));
    FreeTypeOutlineData indices = {0};
    bool ok = data && decompose_free_type_face(font, data, &indices, hinted);
    free(indices.bytes);
    if (!ok) {
        openfl_cairo_free_ft_font(data);
        return NULL;
    }
    const int32_t size = (int32_t)data->length;
    memcpy(result_length, &size, sizeof(size));
    return data;
}

bool openfl_cairo_copy_ft_font(void *handle, unsigned char *destination, int length)
{
    const FreeTypeOutlineData *data = handle;
    if (!data || !destination || length < 0 || (size_t)length != data->length) return false;
    memcpy(destination, data->bytes, (size_t)length);
    return true;
}

void openfl_cairo_free_ft_font(void *handle)
{
    FreeTypeOutlineData *data = handle;
    if (!data) return;
    free(data->bytes);
    free(data);
}

/* A Lime Font's FreeType face, kept for the font's life as Lime keeps it: its size, its variation's design
   coordinates and its library's stem darkening are the font's, and HarfBuzz and Cairo draw with the same face */
typedef struct {
#ifdef OPENFL_HASHLINK
    void (*finalize)(void *);
#endif
    FreeTypeFace *face;
} OpenflFtFont;

/* FT_Var_Axis and FT_MM_Var, whose layout FreeType keeps */
typedef struct {
    char *name;
    long minimum, def, maximum;
    unsigned long tag;
    unsigned int strid;
} FreeTypeVarAxis;

typedef struct {
    unsigned int num_axis, num_designs, num_namedstyles;
    FreeTypeVarAxis *axis;
    void *namedstyle;
} FreeTypeMMVar;

enum {
    FREE_TYPE_STYLE_ITALIC = 1,
    FREE_TYPE_STYLE_BOLD = 2,
};

void openfl_cairo_ft_font_close(void *handle)
{
    OpenflFtFont *font = handle;
    if (!font || !font->face) return;
    close_free_type_face(font->face);
    font->face = NULL;
#ifndef OPENFL_HASHLINK
    free(font);
#endif
}

void *openfl_cairo_ft_font_open(const unsigned char *bytes, int length, int index)
{
    FreeTypeFace *face = open_free_type_face_at(bytes, length, true, index);
    if (!face) return NULL;
#ifdef OPENFL_HASHLINK
    OpenflFtFont *font = hl_gc_alloc_finalizer(sizeof(*font));
    if (font) font->finalize = openfl_cairo_ft_font_close;
#else
    OpenflFtFont *font = calloc(1, sizeof(*font));
#endif
    if (!font) {
        close_free_type_face(face);
        return NULL;
    }
    font->face = face;
    return font;
}

static FreeTypeFace *ft_font_face(void *handle)
{
    OpenflFtFont *font = handle;
    return font ? font->face : NULL;
}

/* destination: face flags, style flags, glyph count, units per em, ascender, descender, height, underline position
   and thickness, and the number of faces in the file, as ten 32-bit integers */
bool openfl_cairo_ft_font_info(void *handle, unsigned char *destination)
{
    FreeTypeFace *font = ft_font_face(handle);
    if (!font || !destination) return false;
    FreeTypeFaceRecord face;
    memcpy(&face, font->face, sizeof(face));
    const int32_t info[] = {(int32_t)face.face_flags, (int32_t)face.style_flags, (int32_t)face.num_glyphs, face.units_per_em,
        face.ascender, face.descender, face.height, face.underline_position, face.underline_thickness, (int32_t)face.num_faces};
    memcpy(destination, info, sizeof(info));
    return true;
}

/* The family name as FreeType reads it, its UTF-8 length returned and as much as fits copied */
int openfl_cairo_ft_font_family_name(void *handle, unsigned char *destination, int capacity)
{
    FreeTypeFace *font = ft_font_face(handle);
    if (!font) return -1;
    FreeTypeFaceRecord face;
    memcpy(&face, font->face, sizeof(face));
    if (!face.family_name) return -1;
    size_t length = strlen(face.family_name);
    if (length > INT32_MAX) return -1;
    if (destination && capacity > 0) memcpy(destination, face.family_name, length < (size_t)capacity ? length : (size_t)capacity);
    return (int)length;
}

int openfl_cairo_ft_font_glyph_index(void *handle, int character)
{
    FreeTypeFace *font = ft_font_face(handle);
    unsigned int (*char_index)(void *, unsigned long) = (unsigned int (*)(void *, unsigned long))load_symbol("FT_Get_Char_Index");
    if (!font || !char_index || character < 0) return 0;
    return (int)char_index(font->face, (unsigned long)character);
}

/* Lime's Font.__setSize(): a failure, as at a size a bitmap font hasn't, keeps the size before */
void openfl_cairo_ft_font_set_size(void *handle, int size, int dpi)
{
    FreeTypeFace *font = ft_font_face(handle);
    if (font && dpi > 0) set_free_type_size(font, size, (unsigned int)dpi);
}

/* destination: seven 32-bit integers, as openfl_cairo_read_sized_ft_glyph_metrics() gives, at the face's size */
bool openfl_cairo_ft_font_glyph_metrics(void *handle, int glyph, unsigned char *destination)
{
    FreeTypeFace *font = ft_font_face(handle);
    if (!font || !destination) return false;
    void *glyph_slot = load_free_type_glyph(font, glyph, -1, FREE_TYPE_LOAD_NO_BITMAP | FREE_TYPE_LOAD_FORCE_AUTOHINT);
    if (!glyph_slot) return false;
    FreeTypeGlyphSlotRecord slot;
    memcpy(&slot, glyph_slot, sizeof(slot));
    const int32_t metrics[] = {(int32_t)slot.height, (int32_t)slot.horizontal_x, (int32_t)slot.horizontal_y,
        (int32_t)slot.horizontal_advance, (int32_t)slot.vertical_x, (int32_t)slot.vertical_y, (int32_t)slot.vertical_advance};
    memcpy(destination, metrics, sizeof(metrics));
    return true;
}

/* At the face's size: flags -1 renders as renderGlyph() does, others as renderGlyphWithLoadFlags() with them. subpixel
   shifts the outline right, in 64ths of a pixel. The result is copied and freed as openfl_cairo_render_ft_glyph()'s. */
void *openfl_cairo_ft_font_render_glyph(void *handle, int glyph, int flags, int subpixel, unsigned char *bounds)
{
    FreeTypeFace *font = ft_font_face(handle);
    if (!font || !bounds || glyph < 0) return NULL;
    return flags == -1 ? render_lime_glyph(font, glyph, subpixel, bounds) : render_glyph_with_flags(font, glyph, flags, subpixel, bounds);
}

void *openfl_cairo_ft_font_decompose(void *handle, bool hinted, unsigned char *result_length)
{
    FreeTypeFace *font = ft_font_face(handle);
    if (!font || !result_length) return NULL;
    return decompose_lime_font(font, hinted, result_length);
}

static FreeTypeMMVar *get_free_type_axes(FreeTypeFace *font)
{
    int (*get_mm_var)(void *, FreeTypeMMVar **) = (int (*)(void *, FreeTypeMMVar **))load_symbol("FT_Get_MM_Var");
    FreeTypeMMVar *axes = NULL;
    if (!get_mm_var || get_mm_var(font->face, &axes) != 0) return NULL;
    return axes;
}

static void done_free_type_axes(FreeTypeFace *font, FreeTypeMMVar *axes)
{
    int (*done_mm_var)(void *, FreeTypeMMVar *) = (int (*)(void *, FreeTypeMMVar *))load_symbol("FT_Done_MM_Var");
    if (axes && done_mm_var) done_mm_var(font->library, axes);
}

/* The face's design coordinates, or the axes' defaults where FreeType gives none */
static long *get_free_type_coordinates(FreeTypeFace *font, const FreeTypeMMVar *axes)
{
    int (*get_coordinates)(void *, unsigned int, long *) =
        (int (*)(void *, unsigned int, long *))load_symbol("FT_Get_Var_Design_Coordinates");
    long *coordinates = calloc(axes->num_axis ? axes->num_axis : 1, sizeof(long));
    if (!coordinates) return NULL;
    if (!get_coordinates || get_coordinates(font->face, axes->num_axis, coordinates) != 0)
        for (unsigned int i = 0; i < axes->num_axis; i++) coordinates[i] = axes->axis[i].def;
    return coordinates;
}

#define FREE_TYPE_TAG(a, b, c, d) (((unsigned long)(a) << 24) | ((unsigned long)(b) << 16) | ((unsigned long)(c) << 8) | (unsigned long)(d))

/* Lime's Font.setVariation(): the axis tagged `tag` set to `coordinate`, within its bounds, the others kept. The
   face is bold from a weight of 600 and italic for an italic or slanted design where the font varies them. */
bool openfl_cairo_ft_font_set_variation(void *handle, int tag, double coordinate)
{
    FreeTypeFace *font = ft_font_face(handle);
    int (*set_coordinates)(void *, unsigned int, long *) =
        (int (*)(void *, unsigned int, long *))load_symbol("FT_Set_Var_Design_Coordinates");
    if (!font || !set_coordinates) return false;
    FreeTypeMMVar *axes = get_free_type_axes(font);
    if (!axes) return false;
    long *coordinates = get_free_type_coordinates(font, axes);
    bool found = false;
    for (unsigned int i = 0; coordinates && i < axes->num_axis; i++) {
        if (axes->axis[i].tag != (unsigned long)(unsigned int)tag) continue;
        double fixed = coordinate * 65536.0;
        if (fixed < (double)axes->axis[i].minimum) fixed = (double)axes->axis[i].minimum;
        if (fixed > (double)axes->axis[i].maximum) fixed = (double)axes->axis[i].maximum;
        coordinates[i] = (long)fixed;
        found = true;
        break;
    }
    bool applied = found && set_coordinates(font->face, axes->num_axis, coordinates) == 0;
    if (applied) {
        FreeTypeFaceRecord *face = font->face;
        bool has_weight = false, has_italic = false, bold = false, italic = false;
        for (unsigned int i = 0; i < axes->num_axis; i++) {
            unsigned long axis = axes->axis[i].tag;
            if (axis == FREE_TYPE_TAG('w', 'g', 'h', 't')) {
                has_weight = true;
                bold = coordinates[i] >= 600L * 65536L;
            }
            if (axis == FREE_TYPE_TAG('i', 't', 'a', 'l')) {
                has_italic = true;
                italic = italic || coordinates[i] >= 32768;
            }
            if (axis == FREE_TYPE_TAG('s', 'l', 'n', 't')) {
                has_italic = true;
                italic = italic || coordinates[i] != 0;
            }
        }
        if (has_weight) face->style_flags = bold ? face->style_flags | FREE_TYPE_STYLE_BOLD : face->style_flags & ~FREE_TYPE_STYLE_BOLD;
        if (has_italic) face->style_flags = italic ? face->style_flags | FREE_TYPE_STYLE_ITALIC : face->style_flags & ~FREE_TYPE_STYLE_ITALIC;
    }
    free(coordinates);
    done_free_type_axes(font, axes);
    return applied;
}

int openfl_cairo_ft_font_style_flags(void *handle)
{
    FreeTypeFace *font = ft_font_face(handle);
    if (!font) return 0;
    FreeTypeFaceRecord face;
    memcpy(&face, font->face, sizeof(face));
    return (int)face.style_flags;
}

/* The face's design coordinates as Cairo's font options take them, "wght=700.0000000000000000,opsz=...", written
   exactly and with a point whatever the locale, or an empty string for a face that doesn't vary */
static bool free_type_variations(FreeTypeFace *font, char *text, size_t capacity)
{
    text[0] = 0;
    FreeTypeMMVar *axes = get_free_type_axes(font);
    if (!axes) return false;
    long *coordinates = get_free_type_coordinates(font, axes);
    size_t length = 0;
    for (unsigned int i = 0; coordinates && i < axes->num_axis; i++) {
        unsigned long tag = axes->axis[i].tag;
        long value = coordinates[i];
        unsigned long long magnitude = value < 0 ? (unsigned long long)(-(long long)value) : (unsigned long long)value;
        int written = snprintf(text + length, capacity - length, "%s%c%c%c%c=%s%llu.%016llu", i > 0 ? "," : "",
            (char)((tag >> 24) & 0xFF), (char)((tag >> 16) & 0xFF), (char)((tag >> 8) & 0xFF), (char)(tag & 0xFF),
            value < 0 ? "-" : "", magnitude >> 16, (magnitude & 0xFFFF) * 152587890625ULL);
        if (written < 0 || (size_t)written >= capacity - length) {
            text[0] = 0;
            break;
        }
        length += (size_t)written;
    }
    free(coordinates);
    done_free_type_axes(font, axes);
    return text[0] != 0;
}

/* Lime's Font.stemDarkening, set on the font's own FreeType library for each driver that darkens */
void openfl_cairo_ft_font_set_stem_darkening(void *handle, bool enable)
{
    FreeTypeFace *font = ft_font_face(handle);
    int (*property_set)(void *, const char *, const char *, const void *) =
        (int (*)(void *, const char *, const char *, const void *))load_symbol("FT_Property_Set");
    if (!font || !property_set) return;
    unsigned char no_darkening = enable ? 0 : 1;
    static const char *const modules[] = {"cff", "autofitter", "t1cid", "type1"};
    for (int i = 0; i < 4; i++) property_set(font->library, modules[i], "no-stem-darkening", &no_darkening);
}

/* Lime's Font.stemDarkeningParameters: eight 32-bit integers */
void openfl_cairo_ft_font_set_stem_darkening_parameters(void *handle, const unsigned char *parameters)
{
    FreeTypeFace *font = ft_font_face(handle);
    int (*property_set)(void *, const char *, const char *, const void *) =
        (int (*)(void *, const char *, const char *, const void *))load_symbol("FT_Property_Set");
    if (!font || !property_set || !parameters) return;
    int values[8];
    memcpy(values, parameters, sizeof(values));
    static const char *const modules[] = {"cff", "autofitter", "t1cid", "type1"};
    for (int i = 0; i < 4; i++) property_set(font->library, modules[i], "darkening-parameters", values);
}

/* CairoFTFontFace.create(): a Cairo face over the font's own FreeType face, which it keeps while Cairo does */
void *openfl_cairo_ft_font_cairo_face(void *handle, int load_flags)
{
    FreeTypeFace *font = ft_font_face(handle);
    if (!font) return NULL;
    cairo_font_face_t *(*create_face)(void *, int) =
        (cairo_font_face_t *(*)(void *, int))load_symbol("cairo_ft_font_face_create_for_ft_face");
    OpenflCairo *image = create_face ? allocate_image() : NULL;
    if (!image) return NULL;
    image->font_face = create_face(font->face, load_flags);
    ++font->references;
    if (image->font_face && image->font_face_status(image->font_face) == 0
        && image->font_face_set_user_data(image->font_face, &free_type_key, font, close_free_type_face) == 0)
        return image;
    close_free_type_face(font);
    openfl_cairo_close(image);
    return NULL;
}

/* HBFTFont: a HarfBuzz font over the font's own FreeType face, so it takes up the face's size and variation */
void *openfl_cairo_ft_font_hb_font(void *handle)
{
    FreeTypeFace *face = ft_font_face(handle);
    if (!face || !has_harfbuzz()) return NULL;
    OpenflHbFreeType *ft = calloc(1, sizeof(*ft));
    if (!ft) return NULL;
    ++face->references;
    ft->face = face;
    OpenflHbFont *font = wrap_hb_font(hb.ft_font_create_referenced(face->face), ft);
    if (!font) {
        close_free_type_face(face);
        free(ft);
    }
    return font;
}

/* hb_ft_font_changed(), for a HarfBuzz font over a FreeType face whose size has changed */
void openfl_cairo_hb_ft_font_changed(void *value)
{
    OpenflHbFont *font = value;
    if (font && font->ft) hb.ft_font_changed(font->font);
}

/* Cairo copies a FreeType face's design coordinates when it first draws with it, and puts that copy back on the face
   for each glyph it loads, so a Font.setVariation() since then changed nothing Cairo drew and was undone for the
   Font too. The face's coordinates are given to the context as its font options' variations, which Cairo applies
   over its copy, as Lime does (#2562) */
static void apply_cairo_font_variations(OpenflCairo *context)
{
    enum { CAIRO_FONT_TYPE_FT = 1 };
    cairo_font_face_t *face = context->get_font_face(context->context);
    if (!face || context->font_face_get_type(face) != CAIRO_FONT_TYPE_FT) return;
    FreeTypeFace *font = context->font_face_get_user_data(face, &free_type_key);
    char variations[1024];
    if (!font || !free_type_variations(font, variations, sizeof(variations))) return;
    cairo_font_options_t *options = context->font_options_create();
    if (!options) return;
    context->get_font_options(context->context, options);
    const char *current = context->font_options_get_variations(options);
    if (!current || strcmp(current, variations) != 0) {
        context->font_options_set_variations(options, variations);
        context->set_font_options(context->context, options);
    }
    context->font_options_destroy(options);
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
    apply_cairo_font_variations(context);
}

int openfl_cairo_font_face_status(void *handle)
{
    OpenflCairo *font = handle;
    return font->font_face_status(font->font_face);
}

void openfl_cairo_set_font_size(void *handle, double size)
{
    OpenflCairo *context = handle;
    // Only Cairo's size is set: sizing the Lime Font's face as well left it at another size than the one Cairo had
    // set and remembered, so a scaled context drew its text at the wrong size (#2576)
    apply_cairo_font_variations(context);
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
    if (!pixels || offset < 0 || offset > length) return NULL;
    OpenflCairo *image = allocate_image();
    if (!image) return NULL;
    /* A size, format or stride Cairo refuses gives its surface in error, which never touches the pixels, as
       Lime's cairo_image_surface_create_for_data does: its status says why, and drawing on it does nothing.
       Cairo's checks: sizes up to 32767, a known format, and a stride of whole words that holds a row. */
    int minimum = image->format_stride_for_width(format, width);
    bool refused = width < 0 || height < 0 || width > 32767 || height > 32767 || minimum < 0 || (stride & 3) != 0
        || stride < minimum;
    if (refused) {
        image->surface = image->image_surface_create_for_data(pixels + offset, format, width, height, stride);
        image->context = image->create(image->surface);
        image->width = image->image_surface_get_width(image->surface);
        image->height = image->image_surface_get_height(image->surface);
        return image;
    }
    /* Cairo reads stride bytes for each row but the last, which needs only the row's own */
    long long needed = height == 0 ? 0 : (long long)stride * (height - 1) + minimum;
    if (needed > (long long)(length - offset)) {
        openfl_cairo_close(image);
        return NULL;
    }
    image->surface = image->image_surface_create_for_data(pixels + offset, format, width, height, stride);
    return initialize_context(image, width, height);
}

static OpenflCairo *context_for_surface(cairo_surface_t *surface)
{
    if (!surface) return NULL;
    OpenflCairo *image = allocate_image();
    if (!image) return NULL;
    image->surface = image->surface_reference(surface);
    /* A surface in error gives a context in the same error, as cairo_create does */
    if (image->surface_status(surface) != 0) {
        image->context = image->create(image->surface);
        image->width = image->height = 0;
        return image;
    }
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

/* An ARGB32 image surface's own memory, flushed, for code that reads or writes its pixels in place
   (BitmapData.draw): NULL for another format or a surface in error. A caller that writes marks it dirty. */
unsigned char *openfl_cairo_surface_data(void *handle)
{
    OpenflCairo *image = handle;
    if (!image || image->image_surface_get_format(image->surface) != 0 || image->status(image->context) != 0)
        return NULL;
    image->surface_flush(image->surface);
    return image->image_surface_get_data(image->surface);
}

void openfl_cairo_mark_dirty(void *handle)
{
    OpenflCairo *image = handle;
    image->surface_mark_dirty(image->surface);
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

/* The clip (0), fill (1) or stroke (2) extents, as x1, y1, x2 and y2 */
void openfl_cairo_get_extents(void *handle, int kind, unsigned char *destination)
{
    OpenflCairo *image = handle;
    double extents[4] = {0, 0, 0, 0};
    if (kind == 0) image->clip_extents(image->context, &extents[0], &extents[1], &extents[2], &extents[3]);
    else if (kind == 1) image->fill_extents(image->context, &extents[0], &extents[1], &extents[2], &extents[3]);
    else if (kind == 2) image->stroke_extents(image->context, &extents[0], &extents[1], &extents[2], &extents[3]);
    memcpy(destination, extents, sizeof(extents));
}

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
DEFINE_PRIM(_BYTES, surface_data, _BYTES);
DEFINE_PRIM(_VOID, mark_dirty, _BYTES);
DEFINE_PRIM(_I32, stride_for_width, _I32 _I32);
DEFINE_PRIM(_VOID, close, _BYTES);
DEFINE_PRIM(_BOOL, copy_ft_glyph, _BYTES _BYTES _I32);
DEFINE_PRIM(_VOID, free_ft_glyph, _BYTES);
DEFINE_PRIM(_ABSTRACT(openfl_ft_font), ft_font_open, _BYTES _I32 _I32);
DEFINE_PRIM(_BOOL, ft_font_info, _ABSTRACT(openfl_ft_font) _BYTES);
DEFINE_PRIM(_I32, ft_font_family_name, _ABSTRACT(openfl_ft_font) _BYTES _I32);
DEFINE_PRIM(_I32, ft_font_glyph_index, _ABSTRACT(openfl_ft_font) _I32);
DEFINE_PRIM(_VOID, ft_font_set_size, _ABSTRACT(openfl_ft_font) _I32 _I32);
DEFINE_PRIM(_BOOL, ft_font_glyph_metrics, _ABSTRACT(openfl_ft_font) _I32 _BYTES);
DEFINE_PRIM(_BYTES, ft_font_render_glyph, _ABSTRACT(openfl_ft_font) _I32 _I32 _I32 _BYTES);
DEFINE_PRIM(_BYTES, ft_font_decompose, _ABSTRACT(openfl_ft_font) _BOOL _BYTES);
DEFINE_PRIM(_BOOL, ft_font_set_variation, _ABSTRACT(openfl_ft_font) _I32 _F64);
DEFINE_PRIM(_I32, ft_font_style_flags, _ABSTRACT(openfl_ft_font));
DEFINE_PRIM(_VOID, ft_font_set_stem_darkening, _ABSTRACT(openfl_ft_font) _BOOL);
DEFINE_PRIM(_VOID, ft_font_set_stem_darkening_parameters, _ABSTRACT(openfl_ft_font) _BYTES);
DEFINE_PRIM(_BYTES, ft_font_cairo_face, _ABSTRACT(openfl_ft_font) _I32);
DEFINE_PRIM(_ABSTRACT(openfl_harfbuzz_font), ft_font_hb_font, _ABSTRACT(openfl_ft_font));
DEFINE_PRIM(_VOID, hb_ft_font_changed, _ABSTRACT(openfl_harfbuzz_font));
DEFINE_PRIM(_BOOL, copy_ft_font, _BYTES _BYTES _I32);
DEFINE_PRIM(_VOID, free_ft_font, _BYTES);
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
DEFINE_PRIM(_VOID, get_extents, _BYTES _I32 _BYTES);
#endif
