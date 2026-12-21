#ifndef OPENFL_SYSTEM_FONTS_IMPL_H
#define OPENFL_SYSTEM_FONTS_IMPL_H

/* The fonts the system has installed, as Lime 8.4's Font.fromSystem(), fromSystemFallback() and getSystemFontNames()
   find them, carried from Lime's SystemFonts.cpp. On Linux fontconfig is loaded when the application first asks for
   a font, as SDL loads the X11 libraries, so nothing links it. Each lookup writes its answer as UTF-8 into
   `destination` and returns the answer's length, which the caller asks again with more room for where it is more
   than `capacity`, or -1 for none. A face is given as its index in its file, 0x1F, and the file's path. */

#if defined(__linux__) && !defined(__ANDROID__)
#include <dlfcn.h>
#include <strings.h>

typedef unsigned char FcChar8;
typedef unsigned int FcChar32;
typedef int FcBool;
typedef struct _FcPattern FcPattern;
typedef struct _FcConfig FcConfig;
typedef struct _FcCharSet FcCharSet;
typedef struct _FcObjectSet FcObjectSet;
typedef struct {
    int nfont;
    int sfont;
    FcPattern **fonts;
} FcFontSet;
typedef enum { FcResultMatch, FcResultNoMatch, FcResultTypeMismatch, FcResultNoId, FcResultOutOfMemory } FcResult;
typedef enum { FcMatchPattern, FcMatchFont, FcMatchScan } FcMatchKind;

enum { FC_WEIGHT_REGULAR = 80, FC_WEIGHT_BOLD = 200, FC_SLANT_ROMAN = 0, FC_SLANT_ITALIC = 100 };

#define FONTCONFIG_FUNCTIONS(X) \
    X(FcBool, Init, (void)) \
    X(FcPattern *, PatternCreate, (void)) \
    X(void, PatternDestroy, (FcPattern *)) \
    X(FcBool, PatternAddString, (FcPattern *, const char *, const FcChar8 *)) \
    X(FcBool, PatternAddInteger, (FcPattern *, const char *, int)) \
    X(FcResult, PatternGetString, (const FcPattern *, const char *, int, FcChar8 **)) \
    X(FcResult, PatternGetInteger, (const FcPattern *, const char *, int, int *)) \
    X(FcResult, PatternGetCharSet, (const FcPattern *, const char *, int, FcCharSet **)) \
    X(FcBool, ConfigSubstitute, (FcConfig *, FcPattern *, FcMatchKind)) \
    X(void, DefaultSubstitute, (FcPattern *)) \
    X(FcPattern *, FontMatch, (FcConfig *, FcPattern *, FcResult *)) \
    X(FcFontSet *, FontSort, (FcConfig *, FcPattern *, FcBool, FcCharSet **, FcResult *)) \
    X(FcFontSet *, FontList, (FcConfig *, FcPattern *, FcObjectSet *)) \
    X(void, FontSetDestroy, (FcFontSet *)) \
    X(FcBool, CharSetHasChar, (const FcCharSet *, FcChar32)) \
    X(FcObjectSet *, ObjectSetCreate, (void)) \
    X(FcBool, ObjectSetAdd, (FcObjectSet *, const char *)) \
    X(void, ObjectSetDestroy, (FcObjectSet *))

#define FONTCONFIG_FIELD(result, name, parameters) result (*name) parameters;
static struct { FONTCONFIG_FUNCTIONS(FONTCONFIG_FIELD) } fc;
#undef FONTCONFIG_FIELD
static bool fontconfig_available;

static void load_fontconfig(void)
{
    void *library = dlopen("libfontconfig.so.1", RTLD_NOW | RTLD_LOCAL);
    if (!library) return;
#define FONTCONFIG_LOAD(result, name, parameters) \
    *(void **)(&fc.name) = dlsym(library, "Fc" #name); \
    if (!fc.name) return;
    FONTCONFIG_FUNCTIONS(FONTCONFIG_LOAD)
#undef FONTCONFIG_LOAD
    fontconfig_available = fc.Init() != 0;
}
#undef FONTCONFIG_FUNCTIONS

static bool has_fontconfig(void)
{
    static pthread_once_t once = PTHREAD_ONCE_INIT;
    pthread_once(&once, load_fontconfig);
    return fontconfig_available;
}

static FcPattern *create_font_pattern(const char *family, bool bold, bool italic)
{
    FcPattern *pattern = fc.PatternCreate();
    if (!pattern) return NULL;
    if (family && family[0]) fc.PatternAddString(pattern, "family", (const FcChar8 *)family);
    fc.PatternAddInteger(pattern, "weight", bold ? FC_WEIGHT_BOLD : FC_WEIGHT_REGULAR);
    fc.PatternAddInteger(pattern, "slant", italic ? FC_SLANT_ITALIC : FC_SLANT_ROMAN);
    return pattern;
}

static int write_font_answer(const char *text, unsigned char *destination, int capacity)
{
    size_t length = strlen(text);
    if (length > INT32_MAX) return -1;
    if (destination && capacity > 0) memcpy(destination, text, length < (size_t)capacity ? length : (size_t)capacity);
    return (int)length;
}

static int write_font_match(FcPattern *font, unsigned char *destination, int capacity)
{
    FcChar8 *file = NULL;
    int index = 0;
    if (fc.PatternGetString(font, "file", 0, &file) != FcResultMatch || !file) return -1;
    if (fc.PatternGetInteger(font, "index", 0, &index) != FcResultMatch) index = 0;
    size_t length = strlen((const char *)file);
    char *match = malloc(length + 16);
    if (!match) return -1;
    /* The upper bits of a variable font's index name one of its named instances */
    snprintf(match, length + 16, "%d\x1f%s", index & 0xFFFF, (const char *)file);
    int written = write_font_answer(match, destination, capacity);
    free(match);
    return written;
}

/* The first code point of UTF-8 text */
static FcChar32 first_character(const char *text)
{
    const unsigned char *c = (const unsigned char *)text;
    if (c[0] < 0x80) return c[0];
    if ((c[0] & 0xE0) == 0xC0 && c[1]) return ((c[0] & 0x1F) << 6) | (c[1] & 0x3F);
    if ((c[0] & 0xF0) == 0xE0 && c[1] && c[2]) return ((c[0] & 0x0F) << 12) | ((c[1] & 0x3F) << 6) | (c[2] & 0x3F);
    if ((c[0] & 0xF8) == 0xF0 && c[1] && c[2] && c[3])
        return ((c[0] & 0x07) << 18) | ((c[1] & 0x3F) << 12) | ((c[2] & 0x3F) << 6) | (c[3] & 0x3F);
    return 0xFFFD;
}

/* The face of an installed family closest to the weight and slant asked for, found by any of the family's names */
int openfl_cairo_system_font_find(const unsigned char *family, bool bold, bool italic, unsigned char *destination, int capacity)
{
    const char *name = (const char *)family;
    if (!name || !name[0] || !has_fontconfig()) return -1;
    FcPattern *pattern = create_font_pattern(name, bold, italic);
    if (!pattern) return -1;
    fc.ConfigSubstitute(NULL, pattern, FcMatchPattern);
    fc.DefaultSubstitute(pattern);
    FcResult result;
    FcPattern *font = fc.FontMatch(NULL, pattern, &result);
    fc.PatternDestroy(pattern);
    if (!font) return -1;

    /* fontconfig always gives a font, so it has to be of the family asked for, by any of its names, unless that was
       one of fontconfig's generic families, which it resolves itself */
    bool found = strcasecmp(name, "sans-serif") == 0 || strcasecmp(name, "serif") == 0 || strcasecmp(name, "monospace") == 0;
    FcChar8 *candidate = NULL;
    for (int i = 0; !found && fc.PatternGetString(font, "family", i, &candidate) == FcResultMatch; i++)
        found = candidate && strcasecmp((const char *)candidate, name) == 0;
    int written = found ? write_font_match(font, destination, capacity) : -1;
    fc.PatternDestroy(font);
    return written;
}

/* An installed face with a glyph for the start of `text`, as desktop text falls back on one, after `family`, for
   `language` (a BCP 47 tag) or the user's own */
int openfl_cairo_system_font_fallback(const unsigned char *text, const unsigned char *family, bool bold, bool italic,
    const unsigned char *language, unsigned char *destination, int capacity)
{
    if (!text || !text[0] || !has_fontconfig()) return -1;
    FcChar32 character = first_character((const char *)text);
    FcPattern *pattern = create_font_pattern((const char *)family, bold, italic);
    if (!pattern) return -1;
    if (language && language[0]) fc.PatternAddString(pattern, "lang", language);
    fc.ConfigSubstitute(NULL, pattern, FcMatchPattern);
    fc.DefaultSubstitute(pattern);
    /* The fonts in fontconfig's order for the family and language, of which the first with the character is the one
       desktop text falls back on */
    FcResult result;
    FcFontSet *fonts = fc.FontSort(NULL, pattern, 0, NULL, &result);
    fc.PatternDestroy(pattern);
    if (!fonts) return -1;
    int written = -1;
    for (int i = 0; i < fonts->nfont && written < 0; i++) {
        FcCharSet *charset = NULL;
        if (fc.PatternGetCharSet(fonts->fonts[i], "charset", 0, &charset) == FcResultMatch && charset
            && fc.CharSetHasChar(charset, character))
            written = write_font_match(fonts->fonts[i], destination, capacity);
    }
    fc.FontSetDestroy(fonts);
    return written;
}

/* The name of every installed family, a line each, in the user's language where it has one */
int openfl_cairo_system_font_names(unsigned char *destination, int capacity)
{
    if (!has_fontconfig()) return -1;
    FcPattern *pattern = fc.PatternCreate();
    FcObjectSet *objects = fc.ObjectSetCreate();
    if (!pattern || !objects) {
        if (pattern) fc.PatternDestroy(pattern);
        if (objects) fc.ObjectSetDestroy(objects);
        return -1;
    }
    fc.ObjectSetAdd(objects, "family");
    FcFontSet *fonts = fc.FontList(NULL, pattern, objects);
    fc.ObjectSetDestroy(objects);
    fc.PatternDestroy(pattern);
    if (!fonts) return -1;
    size_t length = 0;
    for (int pass = 0; pass < 2; pass++) {
        size_t offset = 0;
        for (int i = 0; i < fonts->nfont; i++) {
            /* A font lists its family's names in each of its languages, the first being the default */
            FcChar8 *name = NULL;
            if (fc.PatternGetString(fonts->fonts[i], "family", 0, &name) != FcResultMatch || !name) continue;
            size_t size = strlen((const char *)name);
            if (pass == 1 && destination) {
                if (offset + size + 1 <= (size_t)capacity) {
                    memcpy(destination + offset, name, size);
                    destination[offset + size] = '\n';
                }
            }
            offset += size + 1;
        }
        length = offset;
        if (!destination || length > (size_t)capacity) break;
    }
    fc.FontSetDestroy(fonts);
    return length > INT32_MAX ? -1 : (int)length;
}

#else

/* Windows (DirectWrite), macOS and iOS (Core Text) and Android are not carried yet (agents/flight-gaps.md) */
int openfl_cairo_system_font_find(const unsigned char *family, bool bold, bool italic, unsigned char *destination, int capacity)
{
    (void)family, (void)bold, (void)italic, (void)destination, (void)capacity;
    return -1;
}

int openfl_cairo_system_font_fallback(const unsigned char *text, const unsigned char *family, bool bold, bool italic,
    const unsigned char *language, unsigned char *destination, int capacity)
{
    (void)text, (void)family, (void)bold, (void)italic, (void)language, (void)destination, (void)capacity;
    return -1;
}

int openfl_cairo_system_font_names(unsigned char *destination, int capacity)
{
    (void)destination, (void)capacity;
    return -1;
}

#endif

#ifdef OPENFL_HASHLINK
DEFINE_PRIM(_I32, system_font_find, _BYTES _BOOL _BOOL _BYTES _I32);
DEFINE_PRIM(_I32, system_font_fallback, _BYTES _BYTES _BOOL _BOOL _BYTES _BYTES _I32);
DEFINE_PRIM(_I32, system_font_names, _BYTES _I32);
#endif

#endif
