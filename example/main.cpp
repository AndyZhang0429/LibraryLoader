// Demo: resolve the public headers of the loaded packages and print their versions.
#include <cstdio>

#include <openssl/opensslv.h>

#include <boost/version.hpp>

#include <brotli/decode.h>

#include <nghttp2/nghttp2.h>

#include <zlib.h>
#include <zstd.h>

int main() {
    std::printf("openssl : %s\n", OPENSSL_VERSION_TEXT);
    std::printf("boost   : %d.%d.%d\n",
                BOOST_VERSION / 100000,
                BOOST_VERSION / 100 % 1000,
                BOOST_VERSION % 100);
    std::printf("zlib    : %s\n", zlibVersion());
    std::printf("nghttp2 : %s\n", nghttp2_version(0)->version_str);
    std::printf("brotli  : %u\n", static_cast<unsigned>(BrotliDecoderVersion()));
    std::printf("zstd    : %s\n", ZSTD_versionString());
    return 0;
}
