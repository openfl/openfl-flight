// C entry points to Lime's CURL certificate handling (CURLCertificates.cpp, from Lime 8.4.0-rc.1, MIT), for
// bindings written in C. Lime gives every easy handle the platform's trusted roots and its bundled ones, as
// curl built with mbedTLS has no certificate store of its own.
#include <curl/curl.h>

namespace lime {

	void CURL_SetCertificates (CURL* curl);
	void CURL_UseOwnCertificates (CURL* curl, int option);

}

extern "C" void lime_curl_set_certificates (void* curl) {

	lime::CURL_SetCertificates ((CURL*)curl);

}

extern "C" void lime_curl_use_own_certificates (void* curl, int option) {

	lime::CURL_UseOwnCertificates ((CURL*)curl, option);

}
