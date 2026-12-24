#ifndef OPENFL_VORBIS_H
#define OPENFL_VORBIS_H

#include <stdbool.h>

#ifdef __cplusplus
extern "C" {
#endif

void *openfl_vorbis_open_bytes(const unsigned char *bytes, int length);
void *openfl_vorbis_open_file(const unsigned char *path);
void openfl_vorbis_close(void *handle);
int openfl_vorbis_live_count(void);
int openfl_vorbis_query(void *handle, int operation, int stream);
void openfl_vorbis_position(void *handle, int operation, int stream, unsigned char *result);
double openfl_vorbis_time(void *handle, bool total, int stream);
int openfl_vorbis_seek(void *handle, int operation, int low, int high);
int openfl_vorbis_seek_time(void *handle, int operation, double seconds);
int openfl_vorbis_crosslap(void *handle, void *other);
bool openfl_vorbis_info(void *handle, int stream, unsigned char *result);
int openfl_vorbis_comment(void *handle, int stream, int index, unsigned char *result, int length);
int openfl_vorbis_read(void *handle, unsigned char *output, int offset, int length, bool big_endian, int word, bool is_signed);
int openfl_vorbis_read_float(void *handle, unsigned char *output, int length, int samples);
int openfl_vorbis_bitstream(void *handle);
int openfl_vorbis_render_stereo(void *handle, unsigned char *output, int frames, double start, double step);

#ifdef __cplusplus
}
#endif
#endif
