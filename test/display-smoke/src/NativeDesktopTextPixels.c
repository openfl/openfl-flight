#include <X11/Xlib.h>
#include <X11/Xutil.h>
#include <stdlib.h>

int main(int argc, char **argv) {
    if (argc != 2) return 2;
    Display *display = XOpenDisplay(NULL);
    if (!display) return 2;
    Window window = strtoul(argv[1], NULL, 0);
    XImage *image = XGetImage(display, window, 20, 15, 120, 65, AllPlanes, ZPixmap);
    if (!image) {
        XCloseDisplay(display);
        return 1;
    }
    unsigned long rgb = image->red_mask | image->green_mask | image->blue_mask;
    unsigned long paper = XGetPixel(image, 108, 53) & rgb;
    int glyph_pixels = 0;
    for (int y = 2; y < 45; ++y) {
        for (int x = 2; x < 110; ++x) {
            if ((XGetPixel(image, x, y) & rgb) == image->red_mask) ++glyph_pixels;
        }
    }
    XDestroyImage(image);
    XCloseDisplay(display);
    return paper == rgb && glyph_pixels > 25 ? 0 : 1;
}
