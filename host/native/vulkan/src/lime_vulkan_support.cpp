// Lime 8.4's CFFIPointer (project/src/system/CFFIPointer.cpp) and Bytes (project/src/utils/Bytes.cpp), MIT, see
// THIRD_PARTY_NOTICES, for its carried Vulkan code: each built for the one target it serves, Bytes without reading
// files or QuickVec, and HashLink's collector called directly where Lime goes through System::GCAllocateBytes.
#include "lime_vulkan_support.h"

#include <cstdlib>
#include <cstring>

namespace lime {

	#ifdef OPENFL_HASHLINK

	HL_CFFIPointer* HLCFFIPointer (void* handle, hl_finalizer finalizer) {

		if (handle) {

			HL_CFFIPointer* pointer = (HL_CFFIPointer*)hl_gc_alloc_finalizer (sizeof (HL_CFFIPointer));
			pointer->finalizer = finalizer ? (void*)finalizer : 0;
			pointer->ptr = handle;
			return pointer;

		} else {

			return 0;

		}

	}

	#else

	value CFFIPointer (void* ptr, hx::finalizer finalizer) {

		if (ptr) {

			value handle = cffi::alloc_pointer (ptr);

			if (finalizer) {

				val_gc (handle, finalizer);

			}

			return handle;

		} else {

			return alloc_null ();

		}

	}


	value CFFIPointer (value handle, hx::finalizer finalizer) {

		if (!val_is_null (handle) && finalizer) {

			val_gc (handle, finalizer);

		}

		return handle;

	}

	#endif


	static char borrowedMarker;
	#define BORROWED_TYPE ((hl_type*)&borrowedMarker)

	#ifndef OPENFL_HASHLINK
	static int id_b;
	static int id_length;
	static bool init = false;
	static bool useBuffer = false;

	inline void _initializeBytes () {

		if (!init) {

			id_b = val_id ("b");
			id_length = val_id ("length");

			buffer _buffer = alloc_buffer_len (1);

			if (buffer_data (_buffer) && buffer_size (_buffer) == 1) {

				useBuffer = true;

			}

			init = true;

		}

	}
	#endif


	Bytes::Bytes () {

		#ifndef OPENFL_HASHLINK
		_initializeBytes ();
		#endif

		t = 0;
		b = 0;
		length = 0;

	}


	Bytes::~Bytes () {

		if (t != BORROWED_TYPE && b) {

			free (b);

		}

	}


	bool Bytes::TryResize (int size) {

		#ifdef OPENFL_HASHLINK
		// A HashLink Bytes is the collector's object, and its memory has to be the collector's too
		if (t && t != BORROWED_TYPE) {

			if (size == length && (size <= 0 || b)) {

				return true;

			}

			unsigned char* data = 0;

			if (size > 0) {

				data = (unsigned char*)hl_gc_alloc_noptr (size);

				if (!data) {

					return false;

				}

				if (b && length) {

					memcpy (data, b, length < size ? length : size);

				}

			}

			b = data;
			length = size > 0 ? size : 0;
			return true;

		}
		#endif

		if (size != length || (length > 0 && !b)) {

			unsigned char* data = 0;
			unsigned char* oldB = b;
			bool freeOldB = false;

			if (size > 0 && b) {

				if (t != BORROWED_TYPE) {

					data = (unsigned char*)realloc (b, sizeof (char) * size);

					if (!data) {

						return false;

					}

					b = data;
					length = size;
					return true;

				}

			}

			if (size > 0) {

				data = (unsigned char*)malloc (sizeof (char) * size);

				if (!data) {

					return false;

				}

				if (b && length) {

					memcpy (data, b, length < size ? length : size);

				}

			}

			if (t == BORROWED_TYPE) {

				t = 0;

			} else if (oldB) {

				freeOldB = true;

			}

			b = data;
			length = size > 0 ? size : 0;

			if (freeOldB) {

				free (oldB);

			}

		}

		return (size == length || (size <= 0 && length == 0));

	}


	void Bytes::Resize (int size) {

		TryResize (size);

	}


	#ifndef OPENFL_HASHLINK
	Bytes::Bytes (value bytes) {

		_initializeBytes ();

		t = 0;
		b = 0;
		length = 0;

		Set (bytes);

	}


	void Bytes::Set (value bytes) {

		int newLength = 0;
		unsigned char* newB = 0;
		bool isNull = val_is_null (bytes);

		if (!isNull) {

			value lengthVal = val_field (bytes, id_length);
			value bVal = val_field (bytes, id_b);

			newLength = val_int (lengthVal);

			if (newLength > 0) {

				if (val_is_string (bVal)) {

					newB = (unsigned char*)val_string (bVal);

				} else {

					newB = (unsigned char*)buffer_data (val_to_buffer (bVal));

				}

			}

		}

		if (b && t != BORROWED_TYPE) {

			free (b);

		}

		if (isNull) {

			t = 0;
			length = 0;
			b = 0;

		} else {

			t = BORROWED_TYPE;
			length = newLength;
			b = newB;

		}

	}


	value Bytes::Value () {

		return alloc_null ();

	}


	value Bytes::Value (value bytes) {

		if (val_is_null (bytes) || !b) {

			return alloc_null ();

		} else {

			alloc_field (bytes, id_length, alloc_int (length));

			if (useBuffer) {

				value _buffer = val_field (bytes, id_b);

				if (val_is_null (_buffer) || (char*)b != buffer_data (val_to_buffer (_buffer))) {

					buffer bufferValue = alloc_buffer_len (length);
					_buffer = buffer_val (bufferValue);
					memcpy ((unsigned char*)buffer_data (bufferValue), b, length);
					alloc_field (bytes, id_b, _buffer);

				}

			} else {

				value _string = val_field (bytes, id_b);

				if (val_is_null (_string) || (const char*)b != val_string (_string)) {

					value data = alloc_raw_string (length);
					memcpy ((void*)val_string (data), b, length);
					alloc_field (bytes, id_b, data);

				}

			}

			return bytes;

		}

	}
	#endif

}
