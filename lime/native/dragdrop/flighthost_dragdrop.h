#ifndef FLIGHTHOST_DRAGDROP_H
#define FLIGHTHOST_DRAGDROP_H

#ifdef __cplusplus
extern "C" {
#endif

/*
 * Drag and drop between a window and other applications on X11, through XDND. Every call is made on the thread
 * that runs the windows. Actions are flags: 1 copy, 2 move, 4 link.
 *
 * Data is given as MIME types and their bytes. Items to drag out are encoded as repeated little-endian u32 type
 * length, type, u32 data length, data.
 */

/* Whether drags work here: an X server is reachable and libX11 loads */
int flighthost_dragdrop_is_supported(void);

/* Lets the X11 window take drags, which then come from flighthost_dragdrop_next with id, or gives them back */
int flighthost_dragdrop_set_target(double window, int id, int enabled);

/*
 * Drags items out of the X11 window, whose pointer the display holds while its button is down. Returns -1 as the
 * drag goes on, ending later with a complete event carrying id, or 0 when it cannot start.
 */
int flighthost_dragdrop_start(double window, double display, const unsigned char *items, int length, int allowed, int id);

/*
 * The next drag event, or 0 when there is none: 1 enter, 2 over, 3 leave, 4 drop or 5 complete. out takes seven
 * native-endian 32-bit ints: the type, the target window's id, x and y in the window, the actions the source
 * allows, and for a complete event, the drag's id and the action taken. An enter, over or drop is answered with flighthost_dragdrop_respond,
 * and its data can be read until then.
 */
int flighthost_dragdrop_next(unsigned char *out);

/* The action the drop would take, or took, for the last enter, over or drop; 0 refuses it */
void flighthost_dragdrop_respond(int action);

/* Whether the drag being answered offers the MIME type */
int flighthost_dragdrop_offers(const unsigned char *type, int length);

/* The drag's data in the MIME type: -1 when there is none, or else its length, copied to dest when it fits */
int flighthost_dragdrop_get(const unsigned char *type, int length, unsigned char *dest, int capacity);

#ifdef __cplusplus
}
#endif

#endif
