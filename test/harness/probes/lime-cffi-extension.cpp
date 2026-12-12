#define IMPLEMENT_API
#include <hx/CFFIPrime.h>
#include <cstdint>

static int bump(int value)
{
	return value + 2;
}

DEFINE_PRIME1(bump);

static unsigned char sample_bytes[] = {2, 3, 5, 7};
DEFINE_KIND(pointer_sample_kind);

static value make_pointer()
{
	return alloc_abstract(pointer_sample_kind, sample_bytes);
}
DEFINE_PRIM(make_pointer, 0);

static value pointer_address()
{
	return alloc_float(static_cast<double>(reinterpret_cast<uintptr_t>(sample_bytes)));
}
DEFINE_PRIM(pointer_address, 0);
