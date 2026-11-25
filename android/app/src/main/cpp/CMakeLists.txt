# Feature 005 (D11): builds the vendored ada WHATWG URL parser into
# libphishguard_url.so, which lib/data/intel/ada_host_parser.dart loads over
# dart:ffi to extract and normalise a hostname on the device.
#
# Built from source (third_party/ada, pinned to v3.4.4 with SHA-256s in its
# README); no prebuilt binary is used. Only the C API in ada_c.h is called.

cmake_minimum_required(VERSION 3.22.1)
project(phishguard_url LANGUAGES CXX)

# Normalised (no `..`), so the -ffile-prefix-map below matches the path the
# compiler records.
get_filename_component(ADA_DIR "${CMAKE_CURRENT_SOURCE_DIR}/../../../../../third_party/ada" ABSOLUTE)

add_library(phishguard_url SHARED "${ADA_DIR}/ada.cpp")
target_include_directories(phishguard_url PRIVATE "${ADA_DIR}")
# ada 3.x requires C++20.
target_compile_features(phishguard_url PRIVATE cxx_std_20)
target_compile_options(phishguard_url PRIVATE -O2)
# Reproducibility: no absolute build path in the binary or its debug data, so
# the same sources and NDK give the same bytes on any checkout.
target_compile_options(phishguard_url PRIVATE
  "-ffile-prefix-map=${ADA_DIR}=third_party/ada"
  "-ffile-prefix-map=${CMAKE_CURRENT_SOURCE_DIR}=android/app/src/main/cpp"
  "-ffile-prefix-map=${CMAKE_BINARY_DIR}=build"
  "-ffile-prefix-map=${CMAKE_ANDROID_NDK}=ndk")
# 16 KB page alignment, required for newer Android devices.
target_link_options(phishguard_url PRIVATE "-Wl,-z,max-page-size=16384")
# Export only the five bound functions (phishguard_url.map); fail the link if
# any of them is missing.
set(PHISHGUARD_URL_MAP "${CMAKE_CURRENT_SOURCE_DIR}/phishguard_url.map")
target_link_options(phishguard_url PRIVATE
  "-Wl,--version-script=${PHISHGUARD_URL_MAP}"
  "-Wl,--no-undefined-version")
set_target_properties(phishguard_url PROPERTIES LINK_DEPENDS "${PHISHGUARD_URL_MAP}")
