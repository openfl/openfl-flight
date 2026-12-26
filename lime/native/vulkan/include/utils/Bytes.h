// Lime's utils/Bytes.h for its carried Vulkan code, without reading files or Lime's QuickVec
#ifndef LIME_UTILS_BYTES_H
#define LIME_UTILS_BYTES_H

#include <system/CFFI.h>

namespace lime {

	struct Bytes {

		hl_type* t;
		int length;
		unsigned char* b;

		Bytes ();
		~Bytes ();

		bool TryResize (int size);
		void Resize (int size);

		#ifndef OPENFL_HASHLINK
		Bytes (value bytes);
		void Set (value bytes);
		value Value (value bytes);
		value Value ();
		#endif

	};

}

#endif
