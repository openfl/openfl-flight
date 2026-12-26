#ifndef OPENFL_HARFBUZZ_IMPL_H
#define OPENFL_HARFBUZZ_IMPL_H

/* The shaping bridge shares this translation unit's FreeType loader and face storage. */
typedef struct {
    uint32_t glyph, mask, cluster, internal1, internal2;
} OpenflHbGlyphInfo;

typedef struct {
    int32_t x_advance, y_advance, x_offset, y_offset, internal;
} OpenflHbGlyphPosition;

#define HB_FUNCTIONS(X) \
    X(void *, blob_create, (const char *, unsigned int, int, void *, void (*)(void *))) \
    X(void, blob_destroy, (void *)) \
    X(void *, face_create, (void *, unsigned int)) \
    X(void, face_destroy, (void *)) \
    X(void, face_set_upem, (void *, unsigned int)) \
    X(void, face_set_glyph_count, (void *, unsigned int)) \
    X(void *, font_create, (void *)) \
    X(void *, font_get_empty, (void)) \
    X(void *, font_create_sub_font, (void *)) \
    X(void, font_destroy, (void *)) \
    X(void, font_make_immutable, (void *)) \
    X(int, font_is_immutable, (void *)) \
    X(void, font_get_scale, (void *, int *, int *)) \
    X(void, font_set_scale, (void *, int, int)) \
    X(void, font_set_ppem, (void *, unsigned int, unsigned int)) \
    X(void, font_get_ppem, (void *, unsigned int *, unsigned int *)) \
    X(int, font_glyph_from_string, (void *, const char *, int, uint32_t *)) \
    X(void, font_glyph_to_string, (void *, uint32_t, char *, unsigned int)) \
    X(void, font_get_glyph_advance_for_direction, (void *, uint32_t, int, int32_t *, int32_t *)) \
    X(void, font_get_glyph_kerning_for_direction, (void *, uint32_t, uint32_t, int, int32_t *, int32_t *)) \
    X(void, font_get_glyph_origin_for_direction, (void *, uint32_t, int, int32_t *, int32_t *)) \
    X(void *, ft_font_create_referenced, (void *)) \
    X(int, ft_font_get_load_flags, (void *)) \
    X(void, ft_font_set_load_flags, (void *, int)) \
    X(void, ft_font_changed, (void *)) \
    X(void *, buffer_create, (void)) \
    X(void, buffer_destroy, (void *)) \
    X(void, buffer_add, (void *, uint32_t, unsigned int)) \
    X(void, buffer_set_content_type, (void *, int)) \
    X(void, buffer_set_direction, (void *, int)) \
    X(void, buffer_set_script, (void *, uint32_t)) \
    X(void, buffer_set_language, (void *, const void *)) \
    X(void, buffer_set_flags, (void *, unsigned int)) \
    X(void, buffer_set_cluster_level, (void *, int)) \
    X(void, buffer_set_replacement_codepoint, (void *, uint32_t)) \
    X(int, buffer_allocation_successful, (void *)) \
    X(const OpenflHbGlyphInfo *, buffer_get_glyph_infos, (void *, unsigned int *)) \
    X(const OpenflHbGlyphPosition *, buffer_get_glyph_positions, (void *, unsigned int *)) \
    X(const void *, language_from_string, (const char *, int)) \
    X(void, shape, (void *, void *, const void *, unsigned int))

#define HB_FIELD(result, name, parameters) result (*name) parameters;
static struct { HB_FUNCTIONS(HB_FIELD) } hb;
#undef HB_FIELD
static bool openfl_hb_available;

/* HarfBuzz is linked in, built with FreeType (HAVE_FREETYPE), as for Cairo and FreeType above */
#define HB_DECLARE(result, name, parameters) extern result hb_##name parameters;
HB_FUNCTIONS(HB_DECLARE)
#undef HB_DECLARE

static void load_harfbuzz(void)
{
#define HB_LOAD(result, name, parameters) hb.name = hb_##name;
    HB_FUNCTIONS(HB_LOAD)
#undef HB_LOAD
    openfl_hb_available = true;
}
#undef HB_FUNCTIONS

#ifdef _WIN32
static BOOL CALLBACK initialize_harfbuzz(PINIT_ONCE once, PVOID parameter, PVOID *context)
{
    (void)once;
    (void)parameter;
    (void)context;
    load_harfbuzz();
    return TRUE;
}
#endif

static bool has_harfbuzz(void)
{
#ifdef _WIN32
    static INIT_ONCE once = INIT_ONCE_STATIC_INIT;
    InitOnceExecuteOnce(&once, initialize_harfbuzz, NULL, NULL);
#else
    static pthread_once_t once = PTHREAD_ONCE_INIT;
    pthread_once(&once, load_harfbuzz);
#endif
    return openfl_hb_available;
}

typedef struct {
    FreeTypeFace *face;
    unsigned int references;
} OpenflHbFreeType;

typedef struct {
#ifdef OPENFL_HASHLINK
    void (*finalize)(void *);
#endif
    void *font;
    OpenflHbFreeType *ft;
} OpenflHbFont;

static OpenflHbFont *wrap_hb_font(void *font, OpenflHbFreeType *ft)
{
    if (!font) return NULL;
#ifdef OPENFL_HASHLINK
    OpenflHbFont *handle = hl_gc_alloc_finalizer(sizeof(*handle));
    if (handle) handle->finalize = openfl_cairo_hb_font_close;
#else
    OpenflHbFont *handle = calloc(1, sizeof(*handle));
#endif
    if (!handle) {
        hb.font_destroy(font);
        return NULL;
    }
    handle->font = font;
    handle->ft = ft;
    if (ft) ++ft->references;
    return handle;
}

void *openfl_cairo_hb_font(const unsigned char *bytes, int length, int index, int upem, int glyph_count, bool freetype, int ft_size)
{
    if (!has_harfbuzz() || length < 0 || (length != 0 && !bytes)) return NULL;
    if (freetype) {
        FreeTypeFace *face = open_free_type_face(bytes, length, true);
        if (!face) return NULL;
        OpenflHbFreeType *ft = calloc(1, sizeof(*ft));
        if (!ft || (ft_size >= 0 && !set_free_type_size(face, ft_size, 96))) {
            free(ft);
            close_free_type_face(face);
            return NULL;
        }
        ft->face = face;
        OpenflHbFont *handle = wrap_hb_font(hb.ft_font_create_referenced(face->face), ft);
        if (!handle) {
            close_free_type_face(face);
            free(ft);
        }
        return handle;
    }
    if (length == 0) return wrap_hb_font(hb.font_get_empty(), NULL);
    void *blob = hb.blob_create((const char *)bytes, (unsigned int)length, 0, NULL, NULL);
    void *face = hb.face_create(blob, (unsigned int)index);
    hb.blob_destroy(blob);
    if (upem > 0) hb.face_set_upem(face, (unsigned int)upem);
    if (glyph_count >= 0) hb.face_set_glyph_count(face, (unsigned int)glyph_count);
    OpenflHbFont *handle = wrap_hb_font(hb.font_create(face), NULL);
    hb.face_destroy(face);
    return handle;
}

void *openfl_cairo_hb_sub_font(void *value)
{
    OpenflHbFont *font = value;
    return font ? wrap_hb_font(hb.font_create_sub_font(font->font), font->ft) : NULL;
}

void openfl_cairo_hb_font_close(void *value)
{
    OpenflHbFont *font = value;
    if (!font || !font->font) return;
    hb.font_destroy(font->font);
    font->font = NULL;
    if (font->ft && --font->ft->references == 0) {
        close_free_type_face(font->ft->face);
        free(font->ft);
    }
#ifndef OPENFL_HASHLINK
    free(font);
#endif
}

bool openfl_cairo_hb_font_immutable(void *value)
{
    OpenflHbFont *font = value;
    return font && hb.font_is_immutable(font->font);
}

void openfl_cairo_hb_font_freeze(void *value)
{
    OpenflHbFont *font = value;
    if (font) hb.font_make_immutable(font->font);
}

void openfl_cairo_hb_font_get_scale(void *value, unsigned char *result)
{
    OpenflHbFont *font = value;
    int scale[2] = {0};
    if (font) hb.font_get_scale(font->font, &scale[0], &scale[1]);
    memcpy(result, scale, sizeof(scale));
}

void openfl_cairo_hb_font_get_ppem(void *value, unsigned char *result)
{
    OpenflHbFont *font = value;
    unsigned int ppem[2] = {0};
    if (font) hb.font_get_ppem(font->font, &ppem[0], &ppem[1]);
    const int32_t values[2] = {(int32_t)ppem[0], (int32_t)ppem[1]};
    memcpy(result, values, sizeof(values));
}

void openfl_cairo_hb_font_set_scale(void *value, int x, int y, bool ppem)
{
    OpenflHbFont *font = value;
    if (!font) return;
    if (ppem) hb.font_set_ppem(font->font, (unsigned int)x, (unsigned int)y);
    else hb.font_set_scale(font->font, x, y);
}

int openfl_cairo_hb_font_get_load_flags(void *value)
{
    OpenflHbFont *font = value;
    return font && font->ft ? hb.ft_font_get_load_flags(font->font) : 0;
}

void openfl_cairo_hb_font_set_load_flags(void *value, int flags)
{
    OpenflHbFont *font = value;
    if (font && font->ft) hb.ft_font_set_load_flags(font->font, flags);
}

int openfl_cairo_hb_font_glyph_from_string(void *value, const unsigned char *text, int length)
{
    OpenflHbFont *font = value;
    uint32_t glyph = 0;
    /* -1 where HarfBuzz reads no glyph from the text, as Lime 8.4 gives */
    return font && text && hb.font_glyph_from_string(font->font, (const char *)text, length, &glyph) ? (int)glyph : -1;
}

int openfl_cairo_hb_font_glyph_to_string(void *value, int glyph, unsigned char *result, int capacity)
{
    OpenflHbFont *font = value;
    if (!font || !result || capacity <= 0) return -1;
    result[capacity - 1] = 0;
    hb.font_glyph_to_string(font->font, (uint32_t)glyph, (char *)result, (unsigned int)capacity);
    return (int)strlen((const char *)result);
}

void openfl_cairo_hb_font_glyph_vector(void *value, int operation, int glyph, int second, int direction, unsigned char *result)
{
    OpenflHbFont *font = value;
    int32_t vector[2] = {0};
    if (font) {
        switch (operation) {
            case 0: hb.font_get_glyph_advance_for_direction(font->font, (uint32_t)glyph, direction, &vector[0], &vector[1]); break;
            case 1: hb.font_get_glyph_kerning_for_direction(font->font, (uint32_t)glyph, (uint32_t)second, direction, &vector[0], &vector[1]); break;
            case 2: hb.font_get_glyph_origin_for_direction(font->font, (uint32_t)glyph, direction, &vector[0], &vector[1]); break;
        }
    }
    memcpy(result, vector, sizeof(vector));
}

/* features: feature_count records of hb_feature_t's tag, value, start and end, each 32 bits, an end of -1 being
   HB_FEATURE_GLOBAL_END */
void *openfl_cairo_hb_shape(void *value, const unsigned char *items, int length, int direction, int script, const unsigned char *language,
    int cluster_level, int flags, int replacement, const unsigned char *features, int feature_count, unsigned char *size)
{
    OpenflHbFont *font = value;
    if (!font || !items || length <= 0 || length % 8 != 0) return NULL;
    void *buffer = hb.buffer_create();
    hb.buffer_set_content_type(buffer, 1);
    hb.buffer_set_direction(buffer, direction);
    hb.buffer_set_script(buffer, (uint32_t)script);
    if (language) hb.buffer_set_language(buffer, hb.language_from_string((const char *)language, -1));
    hb.buffer_set_cluster_level(buffer, cluster_level);
    hb.buffer_set_flags(buffer, (unsigned int)flags);
    hb.buffer_set_replacement_codepoint(buffer, (uint32_t)replacement);
    for (int i = 0; i < length; i += 8) {
        uint32_t item[2];
        memcpy(item, items + i, sizeof(item));
        hb.buffer_add(buffer, item[0], item[1]);
    }
    uint32_t *feature_records = NULL;
    if (features && feature_count > 0 && feature_count <= INT32_MAX / 16) {
        feature_records = malloc((size_t)feature_count * 16);
        if (feature_records) memcpy(feature_records, features, (size_t)feature_count * 16);
    }
    hb.shape(font->font, buffer, feature_records, feature_records ? (unsigned int)feature_count : 0);
    free(feature_records);
    unsigned int count = 0;
    const OpenflHbGlyphInfo *info = hb.buffer_get_glyph_infos(buffer, &count);
    const OpenflHbGlyphPosition *positions = hb.buffer_get_glyph_positions(buffer, NULL);
    int32_t *result = NULL;
    if (info && positions && hb.buffer_allocation_successful(buffer) && count <= INT32_MAX / 28) {
        const int32_t byte_length = (int32_t)(count * 28);
        result = malloc(byte_length > 0 ? (size_t)byte_length : 1);
        if (result) {
            for (unsigned int i = 0; i < count; ++i) {
                const int32_t glyph[] = {(int32_t)info[i].glyph, (int32_t)info[i].mask, (int32_t)info[i].cluster,
                    positions[i].x_advance, positions[i].y_advance, positions[i].x_offset, positions[i].y_offset};
                memcpy(result + i * 7, glyph, sizeof(glyph));
            }
            memcpy(size, &byte_length, sizeof(byte_length));
        }
    }
    hb.buffer_destroy(buffer);
    return result;
}

void openfl_cairo_hb_shape_copy(void *result, unsigned char *destination, int length)
{
    if (result && destination && length > 0) memcpy(destination, result, (size_t)length);
}

void openfl_cairo_hb_shape_free(void *result)
{
    free(result);
}

#ifdef OPENFL_HASHLINK
#define HB_FONT _ABSTRACT(openfl_harfbuzz_font)
DEFINE_PRIM(HB_FONT, hb_font, _BYTES _I32 _I32 _I32 _I32 _BOOL _I32);
DEFINE_PRIM(HB_FONT, hb_sub_font, HB_FONT);
DEFINE_PRIM(_BOOL, hb_font_immutable, HB_FONT);
DEFINE_PRIM(_VOID, hb_font_freeze, HB_FONT);
DEFINE_PRIM(_VOID, hb_font_get_scale, HB_FONT _BYTES);
DEFINE_PRIM(_VOID, hb_font_get_ppem, HB_FONT _BYTES);
DEFINE_PRIM(_VOID, hb_font_set_scale, HB_FONT _I32 _I32 _BOOL);
DEFINE_PRIM(_I32, hb_font_get_load_flags, HB_FONT);
DEFINE_PRIM(_VOID, hb_font_set_load_flags, HB_FONT _I32);
DEFINE_PRIM(_I32, hb_font_glyph_from_string, HB_FONT _BYTES _I32);
DEFINE_PRIM(_I32, hb_font_glyph_to_string, HB_FONT _I32 _BYTES _I32);
DEFINE_PRIM(_VOID, hb_font_glyph_vector, HB_FONT _I32 _I32 _I32 _I32 _BYTES);
DEFINE_PRIM(_BYTES, hb_shape, HB_FONT _BYTES _I32 _I32 _I32 _BYTES _I32 _I32 _I32 _BYTES _I32 _BYTES);
DEFINE_PRIM(_VOID, hb_shape_copy, _BYTES _BYTES _I32);
DEFINE_PRIM(_VOID, hb_shape_free, _BYTES);
#undef HB_FONT
#endif
#endif
