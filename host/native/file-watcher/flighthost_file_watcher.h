#ifndef FLIGHTHOST_FILE_WATCHER_H
#define FLIGHTHOST_FILE_WATCHER_H

#ifdef __cplusplus
extern "C" {
#endif

/*
	Lime 8.4's file watchers, over Lime's FileWatcher and efsw (native/thirdparty/lime/system, native/thirdparty/efsw).
	A watcher is named by an id of the caller's; its native watcher, and the thread that watches, exist only while it
	watches a folder. Every call is made from the main thread.
*/

/* Starts watching directory (UTF-8) for watcher: the watch's id, or one of efsw's errors, below zero */
int flighthost_file_watcher_add(int watcher, const unsigned char *directory, int recursive);
/* Stops a watch; once watcher watches nothing, its thread ends and what it had not given is dropped */
void flighthost_file_watcher_remove(int watcher, int watch);
/* Stops every watch of watcher */
void flighthost_file_watcher_dispose(int watcher);
/*
	What watcher heard since the last take, as records of directory, file, action and old file split by 0x1F, each
	ended by 0x1E, into buffer: their length, which nothing is copied for where capacity is short
*/
int flighthost_file_watcher_take(int watcher, unsigned char *buffer, int capacity);
/* Whether any watcher heard something since the last call, as Lime asks for a delivery between frames */
int flighthost_file_watcher_delivery_requested(void);

#ifdef __cplusplus
}
#endif

#endif
