#ifndef FLIGHTHOST_ZLIB_H
#define FLIGHTHOST_ZLIB_H

#ifdef __cplusplus
extern "C" {
#endif

/* The most bytes deflating length bytes can give, in either framing */
int flighthost_zlib_bound(int length);

/*
 * Deflates input at level (-1 for zlib's default, 0 to 9) as a zlib stream, or a raw one when raw is set, into dest.
 * Returns the length written, or -1 when it does not fit or zlib fails.
 */
int flighthost_zlib_deflate(const unsigned char *input, int length, int level, int raw, unsigned char *dest, int capacity);

#ifdef __cplusplus
}
#endif

#endif
