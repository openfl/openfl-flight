#ifndef LIME_GRAPHICS_OPENGL_OPENGL_SHARE_GROUPS_H
#define LIME_GRAPHICS_OPENGL_OPENGL_SHARE_GROUPS_H

/*
	lime-flight's version of Lime's OpenGLShareGroups.h, with the calls VideoDecoder.cpp makes (Get, Exists, Shares).

	Lime records each context as it makes it. lime-flight's contexts are made by Flight's host, so lime-flight's
	window code numbers the groups of windows whose contexts share (lime._internal.flight.GLShareGroups, as SDL shares a
	new context with the one current) and says, while video is in use, which group the current context is in and when
	a group's last window has gone (native/video).
*/

#include <map>
#include <mutex>
#include <set>

namespace lime {

	class OpenGLShareGroups {

		public:

			// The current context is one of `group`'s
			static void Set (void* context, int group) {

				if (!context || !group) return;
				State* state = GetState ();
				std::lock_guard<std::mutex> lock (state->mutex);
				state->contexts[context] = group;
				state->groups.insert (group);

			}

			// `group`'s last context has gone
			static void Gone (int group) {

				State* state = GetState ();
				std::lock_guard<std::mutex> lock (state->mutex);
				state->groups.erase (group);
				for (std::map<void*, int>::iterator i = state->contexts.begin (); i != state->contexts.end ();) {

					if (i->second == group) state->contexts.erase (i++);
					else ++i;

				}

			}

			// Whether a group still has a context
			static bool Exists (int group) {

				if (!group) return false;
				State* state = GetState ();
				std::lock_guard<std::mutex> lock (state->mutex);
				return state->groups.find (group) != state->groups.end ();

			}

			// The group of a context lime-flight's windows have, or 0 for any other
			static int Get (void* context) {

				if (!context) return 0;
				State* state = GetState ();
				std::lock_guard<std::mutex> lock (state->mutex);
				std::map<void*, int>::iterator found = state->contexts.find (context);
				return found != state->contexts.end () ? found->second : 0;

			}

			// As Lime's: whether an object made with context, in group, can be used where current is current
			static bool Shares (void* context, int group, void* current) {

				if (!current) return false;
				int currentGroup = Get (current);
				if (group || currentGroup) return group == currentGroup;
				return context == current;

			}

		private:

			struct State {

				std::mutex mutex;
				std::map<void*, int> contexts;
				std::set<int> groups;

			};

			// Never destroyed, as threads can still be closing videos while static destructors run
			static State* GetState () {

				static State* state = new State ();
				return state;

			}

	};

}

#endif
