#include "flighthost_file_watcher.h"

#include <stdlib.h>

/* Lime's FileWatcher (native/thirdparty/lime/system/FileWatcher.cpp) */
extern void *lime_file_watcher_create(void);
extern void lime_file_watcher_release(void *watcher);
extern long lime_file_watcher_add_directory(void *watcher, const char *directory, int recursive);
extern int lime_file_watcher_remove_directory(void *watcher, long watchID);
extern int lime_file_watcher_take_events(void *watcher, unsigned char *result, int capacity);
extern int lime_file_watcher_delivery_requested(void);

/* The native watchers of the watchers that watch a folder, by id */
typedef struct
{
	int id;
	void *watcher;
} Entry;

static Entry *entries = 0;
static int entryCount = 0;
static int entryCapacity = 0;

static int IndexOf(int id)
{
	for (int i = 0; i < entryCount; i++)
	{
		if (entries[i].id == id) return i;
	}

	return -1;
}

static void Release(int index)
{
	lime_file_watcher_release(entries[index].watcher);
	entries[index] = entries[entryCount - 1];
	entryCount--;
}

int flighthost_file_watcher_add(int watcher, const unsigned char *directory, int recursive)
{
	int index = IndexOf(watcher);
	int created = index < 0;

	if (created)
	{
		if (entryCount == entryCapacity)
		{
			int capacity = entryCapacity ? entryCapacity * 2 : 8;
			Entry *grown = (Entry *)realloc(entries, sizeof(Entry) * capacity);
			if (!grown) return -7;
			entries = grown;
			entryCapacity = capacity;
		}

		void *native = lime_file_watcher_create();
		if (!native) return -7;
		index = entryCount++;
		entries[index].id = watcher;
		entries[index].watcher = native;
	}

	long id = lime_file_watcher_add_directory(entries[index].watcher, (const char *)directory, recursive);

	/* A watcher that watches nothing holds nothing */
	if (id < 0 && created) Release(index);
	return (int)id;
}

void flighthost_file_watcher_remove(int watcher, int watch)
{
	int index = IndexOf(watcher);
	if (index < 0) return;
	if (lime_file_watcher_remove_directory(entries[index].watcher, watch)) Release(index);
}

void flighthost_file_watcher_dispose(int watcher)
{
	int index = IndexOf(watcher);
	if (index >= 0) Release(index);
}

int flighthost_file_watcher_take(int watcher, unsigned char *buffer, int capacity)
{
	int index = IndexOf(watcher);
	return index < 0 ? 0 : lime_file_watcher_take_events(entries[index].watcher, buffer, capacity);
}

int flighthost_file_watcher_delivery_requested(void)
{
	return lime_file_watcher_delivery_requested();
}

#ifdef OPENFL_HASHLINK
#define HL_NAME(name) flighthost_file_watcher_##name
#include <hl.h>

/* Starting or ending a watch starts or joins the watcher's thread, during which the collector may run */
HL_PRIM int HL_NAME(add_hl)(int watcher, vbyte *directory, bool recursive)
{
	hl_blocking(true);
	int result = flighthost_file_watcher_add(watcher, directory, recursive ? 1 : 0);
	hl_blocking(false);
	return result;
}
DEFINE_PRIM_WITH_NAME(_I32, add_hl, _I32 _BYTES _BOOL, add);
HL_PRIM void HL_NAME(remove_hl)(int watcher, int watch)
{
	hl_blocking(true);
	flighthost_file_watcher_remove(watcher, watch);
	hl_blocking(false);
}
DEFINE_PRIM_WITH_NAME(_VOID, remove_hl, _I32 _I32, remove);
HL_PRIM void HL_NAME(dispose_hl)(int watcher)
{
	hl_blocking(true);
	flighthost_file_watcher_dispose(watcher);
	hl_blocking(false);
}
DEFINE_PRIM_WITH_NAME(_VOID, dispose_hl, _I32, dispose);
HL_PRIM int HL_NAME(take_hl)(int watcher, vbyte *buffer, int capacity)
{
	return flighthost_file_watcher_take(watcher, buffer, capacity);
}
DEFINE_PRIM_WITH_NAME(_I32, take_hl, _I32 _BYTES _I32, take);
HL_PRIM bool HL_NAME(delivery_requested_hl)(void)
{
	return flighthost_file_watcher_delivery_requested() != 0;
}
DEFINE_PRIM_WITH_NAME(_BOOL, delivery_requested_hl, _NO_ARG, delivery_requested);
#endif
