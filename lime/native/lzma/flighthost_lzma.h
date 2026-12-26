#ifndef FLIGHTHOST_LZMA_H
#define FLIGHTHOST_LZMA_H

#ifdef __cplusplus
extern "C" {
#endif

/* The most an .lzma stream of `length` bytes can take, as Lime sizes its output buffer, with its 13-byte header */
int flighthost_lzma_bound(int length);
/* `input` as an .lzma stream at preset `level` (-1 for Lime's default), into `dest`; its length, or -1 */
int flighthost_lzma_compress(const unsigned char *input, int length, int level, unsigned char *dest, int capacity);

#ifdef __cplusplus
}
#endif
#endif
