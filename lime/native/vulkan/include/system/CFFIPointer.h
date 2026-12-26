// Lime's system/CFFIPointer.h for its carried Vulkan code
#ifndef LIME_SYSTEM_CFFI_POINTER_H
#define LIME_SYSTEM_CFFI_POINTER_H

#include <system/CFFI.h>

#ifndef OPENFL_HASHLINK
namespace hx {

	class Object;
	typedef void (*finalizer)(value v);

}
#endif

namespace lime {

	struct HL_CFFIPointer {

		void* finalizer;
		void* ptr;

	};

	typedef void (*hl_finalizer)(void* v);

	#ifdef OPENFL_HASHLINK
	HL_CFFIPointer* HLCFFIPointer (void* ptr, hl_finalizer finalizer = 0);
	#else
	value CFFIPointer (void* ptr, hx::finalizer finalizer = 0);
	value CFFIPointer (value handle, hx::finalizer finalizer = 0);
	#endif

}

#endif
