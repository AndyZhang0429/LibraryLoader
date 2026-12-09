// Demo: resolve the public headers of the loaded packages and print their versions.
#include <cstdio>

#include <openssl/opensslv.h>

#include <boost/version.hpp>

#include <brotli/decode.h>

#include <nghttp2/nghttp2.h>

#include <zlib.h>
#include <zstd.h>

#include <ares.h>
#include <curl/curl.h>
#include <gmp.h>
#include <libssh2.h>
#include <lz4.h>
#define PCRE2_CODE_UNIT_WIDTH 8   // pcre2.h requires the code unit width
#include <pcre2.h>
#include <uv.h>

#include <unicode/uversion.h>

#include <fmt/format.h>

#include <nlohmann/json.hpp>

#include <spdlog/spdlog.h>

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

    std::printf("fmt     : %s\n",
                fmt::format("{}.{}.{}",
                            FMT_VERSION / 10000,
                            FMT_VERSION / 100 % 100,
                            FMT_VERSION % 100)
                    .c_str());
    std::printf("spdlog  : %d.%d.%d\n", SPDLOG_VER_MAJOR, SPDLOG_VER_MINOR, SPDLOG_VER_PATCH);

    const nlohmann::json summary = {{"demo", true}, {"packages", 17}};
    std::printf("json    : %d.%d.%d (%s)\n",
                NLOHMANN_JSON_VERSION_MAJOR,
                NLOHMANN_JSON_VERSION_MINOR,
                NLOHMANN_JSON_VERSION_PATCH,
                summary.dump().c_str());

    std::printf("lz4     : %s\n", LZ4_versionString());
    std::printf("libuv   : %s\n", uv_version_string());
    std::printf("c-ares  : %s\n", ares_version(nullptr));
    std::printf("libssh2 : %s\n", libssh2_version(0));
    std::printf("curl    : %s\n", curl_version());

    char pcre2_version[64] = {0};
    pcre2_config(PCRE2_CONFIG_VERSION, pcre2_version);
    std::printf("pcre2   : %s\n", pcre2_version);

    UVersionInfo icu_version;
    char icu_version_text[U_MAX_VERSION_STRING_LENGTH];
    u_getVersion(icu_version);
    u_versionToString(icu_version, icu_version_text);
    std::printf("icu     : %s\n", icu_version_text);

    mpz_t gmp_power;
    mpz_init_set_ui(gmp_power, 2);
    mpz_pow_ui(gmp_power, gmp_power, 100);
    char gmp_text[64];
    mpz_get_str(gmp_text, 10, gmp_power);
    std::printf("gmp     : %s (%d.%d.%d) 2^100=%s\n",
                gmp_version,
                __GNU_MP_VERSION, __GNU_MP_VERSION_MINOR, __GNU_MP_VERSION_PATCHLEVEL,
                gmp_text);
    mpz_clear(gmp_power);

    return 0;
}
