// Lime's system/CFFI.h for its carried Vulkan code: HashLink's declarations, with Lime's names for them, when it
// is built for HashLink, and hxcpp's CFFI, its primitives registered statically in the application, otherwise.
#ifndef LIME_SYSTEM_CFFI_H
#define LIME_SYSTEM_CFFI_H

#ifdef OPENFL_HASHLINK

#define HL_NAME(n) flighthost_vulkan_##n
#include <hl.h>
#undef _GUID
#undef DEFINE_PRIM
#define DEFINE_HL_PRIM(t, name, args) DEFINE_PRIM_WITH_NAME(t, name, args, name)

typedef vdynamic hl_vdynamic;
typedef vobj hl_vobj;
typedef vvirtual hl_vvirtual;
typedef varray hl_varray;
typedef vclosure hl_vclosure;
typedef vdynobj hl_vdynobj;
typedef venum hl_venum;
typedef vstring hl_vstring;

#undef hl_aptr
#define hl_aptr(a,t)	((t*)(((hl_varray*)(a))+1))

// HashLink has no hxcpp values; the declarations below only name the type
typedef struct _value* value;

#else

#ifndef STATIC_LINK
#define STATIC_LINK
#endif
#include <hx/CFFIPrime.h>

typedef struct hl_type hl_type;

#endif

#endif
