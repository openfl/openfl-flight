#ifndef FLIGHTHOST_CURL_H
#define FLIGHTHOST_CURL_H

#ifdef __cplusplus
extern "C" {
#endif

typedef struct FlighthostCurl FlighthostCurl;
typedef struct FlighthostCurlMulti FlighthostCurlMulti;

FlighthostCurl *flighthost_curl_create(void);
FlighthostCurl *flighthost_curl_clone(FlighthostCurl *curl);
void flighthost_curl_close(FlighthostCurl *curl);
void flighthost_curl_reset(FlighthostCurl *curl);
int flighthost_curl_perform(FlighthostCurl *curl);
int flighthost_curl_pause(FlighthostCurl *curl, int mask);
int flighthost_curl_global_init(int flags);
void flighthost_curl_global_cleanup(void);
double flighthost_curl_get_date(const unsigned char *text, int now);

int flighthost_curl_option_kind(int option);
int flighthost_curl_set_number(FlighthostCurl *curl, int option, double value);
int flighthost_curl_set_string(FlighthostCurl *curl, int option, const unsigned char *value);
int flighthost_curl_set_list(FlighthostCurl *curl, int option, const unsigned char *encoded, int length);
int flighthost_curl_set_bytes(FlighthostCurl *curl, int option, const unsigned char *bytes, int length);
int flighthost_curl_set_callback(FlighthostCurl *curl, int option, int enabled);

double flighthost_curl_info_number(FlighthostCurl *curl, int info);
int flighthost_curl_info_string(FlighthostCurl *curl, int info, unsigned char *result, int capacity);
int flighthost_curl_info_list(FlighthostCurl *curl, int info, unsigned char *result, int capacity);
int flighthost_curl_version(unsigned char *result, int capacity);
int flighthost_curl_certificates(unsigned char *result, int capacity);
int flighthost_curl_set_error_buffer(FlighthostCurl *curl, int enabled);
int flighthost_curl_error_buffer(FlighthostCurl *curl, unsigned char *result, int capacity);
int flighthost_curl_version_info(int type, unsigned char *result);
int flighthost_curl_error(int code, unsigned char *result, int capacity);
int flighthost_curl_escape(FlighthostCurl *curl, int decode, const unsigned char *source,
    int length, unsigned char *result, int capacity);
int flighthost_curl_read(FlighthostCurl *curl, int headers, unsigned char *result, int capacity);
double flighthost_curl_progress(FlighthostCurl *curl, int transfer, int index);

FlighthostCurlMulti *flighthost_curl_multi_create(void);
void flighthost_curl_multi_close(FlighthostCurlMulti *multi);
int flighthost_curl_multi_add(FlighthostCurlMulti *multi, FlighthostCurl *curl);
int flighthost_curl_multi_remove(FlighthostCurlMulti *multi, FlighthostCurl *curl);
int flighthost_curl_multi_perform(FlighthostCurlMulti *multi);
int flighthost_curl_multi_wait(FlighthostCurlMulti *multi, int timeout);
int flighthost_curl_multi_poll(FlighthostCurlMulti *multi, int timeout);
int flighthost_curl_multi_wakeup(FlighthostCurlMulti *multi);
int flighthost_curl_multi_running(FlighthostCurlMulti *multi);
int flighthost_curl_multi_set_number(FlighthostCurlMulti *multi, int option, double value);
FlighthostCurl *flighthost_curl_multi_read(FlighthostCurlMulti *multi, unsigned char *result);

#ifdef __cplusplus
}
#endif
#endif
