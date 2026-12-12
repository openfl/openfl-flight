#define IMPLEMENT_API
#include <hx/CFFIPrime.h>

static int bump(int value)
{
	return value + 2;
}

DEFINE_PRIME1(bump);
