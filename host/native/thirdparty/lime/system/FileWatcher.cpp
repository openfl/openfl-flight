// Lime 8.4.0-rc.1's FileWatcher (project/src/system/FileWatcher.cpp and include/system/FileWatcher.h, MIT) over
// efsw, with C entry points for bindings written in C. What changes: the queue's lock is std::mutex rather than Lime's
// Mutex, and where Lime asks its application to deliver between frames (Application::RequestDeliveryOfCurrent), a
// flag is raised that the application's loop takes (lime_file_watcher_delivery_requested). Its events are taken as
// one string of records rather than through a callback.

// include order is important
#include <efsw/efsw.hpp>
#include <atomic>
#include <map>
#include <mutex>
#include <string>
#include <string.h>
#include <vector>


namespace lime {


	struct FileWatcherEvent {

		long watchID;
		std::string dir;
		std::string file;
		int action;
		std::string oldFile;

	};


	// Raised by any watcher's thread as it queues an event, and taken by the application's loop
	static std::atomic<int> deliveryRequested (0);


	class FileWatcher {

		public:

			FileWatcher ();
			~FileWatcher ();

			long AddDirectory (const std::string directory, bool recursive);
			bool IsEmpty () { return listeners.empty (); }
			void QueueEvent (FileWatcherEvent event);
			void RemoveDirectory (long watchID);
			void TakeEvents (std::vector<FileWatcherEvent>* events);

			// The records taken and not yet copied out (lime_file_watcher_take_events)
			std::string taken;

		private:

			void* fileWatcher;
			std::mutex mutex;
			std::vector<FileWatcherEvent> queue;
			std::map<long, void*> listeners;

	};


	class UpdateListener : public efsw::FileWatchListener {

		public:

			UpdateListener (FileWatcher* _watcher) {

				watcher = _watcher;

			}

			void handleFileAction (efsw::WatchID watchid, const std::string& dir, const std::string& filename, efsw::Action action, std::string oldFilename = "") {

				FileWatcherEvent event = { watchid, std::string (dir.begin (), dir.end ()), std::string (filename.begin (), filename.end ()), action, oldFilename };
				watcher->QueueEvent (event);

			}

			FileWatcher* watcher;

	};


	FileWatcher::FileWatcher () {

		fileWatcher = 0;

	}


	FileWatcher::~FileWatcher () {

		// Ends its thread, which may be queueing an event, before the queue goes
		if (fileWatcher) {

			delete (efsw::FileWatcher*)fileWatcher;

		}

		std::map<long, void*>::iterator it;

		for (it = listeners.begin (); it != listeners.end (); it++) {

			delete (UpdateListener*)it->second;

		}

	}


	long FileWatcher::AddDirectory (std::string directory, bool recursive) {

		bool started = (fileWatcher != 0);

		if (!started) {

			fileWatcher = new efsw::FileWatcher ();

		}

		UpdateListener* listener = new UpdateListener (this);
		efsw::WatchID watchID = ((efsw::FileWatcher*)fileWatcher)->addWatch (directory, listener, true);

		if (watchID >= 0) {

			listeners[watchID] = listener;

			if (!started) {

				((efsw::FileWatcher*)fileWatcher)->watch ();

			}

		} else {

			delete listener;

			if (!started) {

				delete (efsw::FileWatcher*)fileWatcher;
				fileWatcher = 0;

			}

		}

		return watchID;

	}


	void FileWatcher::QueueEvent (FileWatcherEvent event) {

		mutex.lock ();
		queue.push_back (event);
		mutex.unlock ();

		// Heard of in the application's next update, which an idle frame rate may have put a
		// long way off, so it is asked to be heard between frames. This is one of the watcher's
		// threads.
		deliveryRequested.store (1);

	}


	void FileWatcher::RemoveDirectory (long watchID) {

		if (!fileWatcher || listeners.find (watchID) == listeners.end ()) return;

		((efsw::FileWatcher*)fileWatcher)->removeWatch (watchID);
		delete (UpdateListener*)listeners[watchID];
		listeners.erase (watchID);

		if (listeners.empty ()) {

			// Watching nothing, it ends its thread and closes what it held open now,
			// and what it heard and wasn't heard of is dropped
			delete (efsw::FileWatcher*)fileWatcher;
			fileWatcher = 0;

			mutex.lock ();
			queue.clear ();
			mutex.unlock ();
			taken.clear ();

		}

	}


	// Takes what was heard since the last call, so the callback can run without the lock,
	// and can add or remove a directory
	void FileWatcher::TakeEvents (std::vector<FileWatcherEvent>* events) {

		mutex.lock ();
		events->swap (queue);
		mutex.unlock ();

	}


}


extern "C" void* lime_file_watcher_create () {

	return new lime::FileWatcher ();

}


extern "C" void lime_file_watcher_release (void* watcher) {

	delete (lime::FileWatcher*)watcher;

}


// The watch's id, or one of efsw's errors, below zero
extern "C" long lime_file_watcher_add_directory (void* watcher, const char* directory, int recursive) {

	return ((lime::FileWatcher*)watcher)->AddDirectory (directory ? directory : "", recursive != 0);

}


// Whether it watches nothing now, its thread ended
extern "C" int lime_file_watcher_remove_directory (void* watcher, long watchID) {

	lime::FileWatcher* fileWatcher = (lime::FileWatcher*)watcher;
	fileWatcher->RemoveDirectory (watchID);
	return fileWatcher->IsEmpty () ? 1 : 0;

}


// What was heard since the last take, as records of directory, file, action and old file split by 0x1F, each ended by
// 0x1E, into result: their length, which nothing is copied for, and they wait for the next take, where capacity is short
extern "C" int lime_file_watcher_take_events (void* watcher, unsigned char* result, int capacity) {

	lime::FileWatcher* fileWatcher = (lime::FileWatcher*)watcher;

	std::vector<lime::FileWatcherEvent> events;
	fileWatcher->TakeEvents (&events);

	for (size_t i = 0; i < events.size (); i++) {

		lime::FileWatcherEvent& event = events[i];
		std::string& taken = fileWatcher->taken;
		taken += event.dir;
		taken += '\x1F';
		taken += event.file;
		taken += '\x1F';
		taken += std::to_string (event.action);
		taken += '\x1F';
		taken += event.oldFile;
		taken += '\x1E';

	}

	int length = (int)fileWatcher->taken.size ();

	if (result && capacity >= length) {

		memcpy (result, fileWatcher->taken.data (), length);
		fileWatcher->taken.clear ();

	}

	return length;

}


// Whether a watcher heard something since the last call
extern "C" int lime_file_watcher_delivery_requested () {

	return lime::deliveryRequested.exchange (0);

}
