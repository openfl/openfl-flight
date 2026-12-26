// C entry points to Lime's CURL certificate handling (CURLCertificates.cpp, from Lime 8.4.0-rc.1, MIT), for
// bindings written in C. Lime gives every easy handle the platform's trusted roots and its bundled ones, as
// curl built with mbedTLS has no certificate store of its own.
#include <curl/curl.h>
#include <string.h>
#include <string>

namespace lime {

	const std::string& CURL_GetCertificates ();
	void CURL_SetCertificates (CURL* curl);
	void CURL_UseOwnCertificates (CURL* curl, int option);

}

extern "C" void lime_curl_set_certificates (void* curl) {

	lime::CURL_SetCertificates ((CURL*)curl);

}

extern "C" void lime_curl_use_own_certificates (void* curl, int option) {

	lime::CURL_UseOwnCertificates ((CURL*)curl, option);

}

// The authorities every easy handle is given, as PEM, into result: their length, which nothing is copied for where
// capacity is short, or 0 where there are none
extern "C" int lime_curl_copy_certificates (unsigned char* result, int capacity) {

	const std::string& pem = lime::CURL_GetCertificates ();
	int length = (int)pem.size ();
	if (result && capacity >= length) memcpy (result, pem.c_str (), length);
	return length;

}
