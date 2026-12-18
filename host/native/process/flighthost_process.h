#ifndef FLIGHTHOST_PROCESS_H
#define FLIGHTHOST_PROCESS_H

#ifdef __cplusplus
extern "C" {
#endif

typedef struct FlighthostChild FlighthostChild;

FlighthostChild *flighthost_child_spawn(const unsigned char *executable, const unsigned char *directory,
    const unsigned char *arguments, int count);
int flighthost_child_read(FlighthostChild *child, int output, unsigned char *bytes, int length);
int flighthost_child_write(FlighthostChild *child, const unsigned char *bytes, int offset, int length);
void flighthost_child_close_input(FlighthostChild *child);
int flighthost_child_wait(FlighthostChild *child,
#ifndef OPENFL_FLIGHT_PROCESS
    int block,
#endif
    unsigned char *code);
int flighthost_child_kill(FlighthostChild *child);
void flighthost_child_free(FlighthostChild *child);

#ifdef __cplusplus
}
#endif

#endif
