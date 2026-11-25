# ada — vendored WHATWG URL parser (Feature 005, D11)

**What:** the single-header ("amalgamated") release of
[ada](https://github.com/ada-url/ada), a WHATWG URL Standard parser in C++,
including its UTS-46 IDNA processing.

**Why this library:** it's the engine of the reference runtime. Node v24.16.0
reports `process.versions.ada = 3.4.4`, and that runtime generated
`specs/005-threat-intelligence/contracts/hostname-vectors.v2.json`. Using the
same engine on the device means the hostname the user approves is the one the
server re-validates. The D11 evaluation is in
`specs/005-threat-intelligence/plan.md` §6.1.

**Correction (2026-11-25).** An earlier note said workerd's `URL` uses ada too.
Local workerd 1.20260815.1 doesn't behave like ada 3.4.4: it accepts every
malformed A-label, and it rejects three Bidi cases that ada accepts. So the
server no longer relies on its runtime's IDNA. It also requires agreement with
tr46 (security review S30).

**Used for:** extracting one hostname from one link, on the device, for FR-25.
Dart binds exactly five C functions: `ada_parse`, `ada_is_valid`,
`ada_get_hostname`, `ada_get_host_type` and `ada_free`.

| Field | Value |
|---|---|
| Version | **3.4.4** (`ADA_VERSION` in `ada.h`) |
| Source | `https://github.com/ada-url/ada/releases/download/v3.4.4/singleheader.zip` (official release asset), retrieved 2026-11-25 |
| Licences | **Apache-2.0 OR MIT**, at the user's choice; both texts are included, retrieved from the `v3.4.4` tag |
| Built by | `android/app/src/main/cpp/CMakeLists.txt`, with the Android NDK; from source, with no prebuilt binary |

## SHA-256 of every vendored file

`test/unit/intel/contract_integrity_test.dart` checks these, so a modified copy
fails the build.

| File | SHA-256 |
|---|---|
| `ada.cpp` | `ac8fba37ceddb7c10ca5a24fd57a0f0a0ca32cd3d391e40c6f9f6b7af3801fd4` |
| `ada.h` | `f20418137a442ee59208d1e25dbae5f12c63c361c935ca31002af45896f3ad6f` |
| `ada_c.h` | `cdf7b3000d25302a0a3c486badbaf7f2082175f4a14eb098fec456523dd75789` |
| `LICENSE-MIT` | `af0d7d2cef91fc243cf4ad98570b03d1f26f5e0227cad0f5f4a7376e2feb3160` |
| `LICENSE-APACHE` | `508d4676d4083e874df706f302d9d42e5e7f9aed3f5a7ea614dc6d2b2252a22f` |

The release archive itself (`singleheader.zip`) had SHA-256
`cb0dc03516129e3bfc2c23b24bff039a01fc7ccec1a7585458c425cb57bf9fcb`.

## Licence obligations (reviewed 2026-11-25)

- ada is **Apache-2.0 OR MIT**. PhishGuard **elects MIT**. Its one condition is
  that the copyright and permission notice accompany copies, and every APK is a
  copy: `libphishguard_url.so` is built into all of them, whether or not FR-25
  is enabled. `lib/data/intel/ada_licence.dart` registers `LICENSE-MIT`
  verbatim with Flutter's `LicenseRegistry`, and a test keeps the two identical.
- The upstream release has no `NOTICE` file, so there are no Apache §4(d)
  obligations, even under the Apache option.
- **Open, for the owner (release gate):**
  - The app has **no licences screen** at all. That is an app-wide gap, and it
    covers every dependency, not just ada. A registered notice only satisfies
    the obligation once something shows it, for example `showLicensePage`.
  - ada's IDNA tables are derived from Unicode Character Database files, and
    ada ships no Unicode notice. Whether the Unicode License v3 notice must
    also be shown needs a licence check before release.

## Build: integrity and reproducibility (reviewed 2026-11-25)

| Property | Evidence |
|---|---|
| ABIs built | arm64-v8a, armeabi-v7a, x86_64 (ELF class and machine checked with `llvm-readelf`) |
| 16 KB pages | Every `LOAD` segment is aligned to `0x4000` |
| Hardening | Full RELRO, `BIND_NOW`, non-executable stack, `-fstack-protector-strong`, `-D_FORTIFY_SOURCE=2`, PIC |
| Dependencies | `NEEDED` is only `libc`, `libm`, `libdl`. libc++ is linked statically |
| Exports | **Exactly** the five bound functions (`android/app/src/main/cpp/phishguard_url.map`). Before 2026-11-25 there were about 850, including ada's C++ API and libc++ |
| No build paths | `-ffile-prefix-map` for the sources, the build folder and the NDK. The unstripped release libraries contain no absolute path |
| Reproducible | A clean rebuild gives byte-identical libraries for all three ABIs. arm64-v8a built from a copy at a **different path** is byte-identical too (`6f3df658…1dd75`). Same machine, NDK 28.2.13676358, CMake 3.22.1, API 24 |
| Not yet shown | Byte-identical output on a **second machine or OS**. That's for the release pipeline |

## Device compatibility: what is and isn't established

- **Established:** on the x86_64 emulator (Pixel 8 AVD), every contract vector
  and the FFI edge cases pass under the real library.
- **Not established:** **arm64-v8a and armeabi-v7a have never been executed.**
  The debug APK packages their libraries, but the emulator runs x86_64, so they
  are only built and checked statically (above). Emulator success does not
  establish physical-device compatibility. The vector test must pass on at
  least one physical arm64-v8a device before FR-25 can ship (tasks.md T541,
  owner-run).

## FFI boundary (reviewed 2026-11-25)

- The binding signatures match `ada_c.h` exactly: `ada_url` is `void*`,
  `ada_string` is `{const char*, size_t}` returned by value, and the host type
  is `uint8_t` (0 domain, 1 IPv4, 2 IPv6).
- Input is a `malloc`'d, length-delimited UTF-8 copy, so an embedded NUL can't
  truncate it, and it's freed in a `finally`.
- The `ada_url` is freed in the same `finally`, including on early returns.
- The hostname bytes are copied before `ada_free`, because they point into
  ada's buffer. Any non-ASCII or NUL byte makes the result null, failing
  closed.
- ada's C functions are `noexcept`. An allocation failure therefore ends the
  process rather than corrupting memory. That's accepted, since it happens
  only under out-of-memory.

## Security and updates

- **Advisories:** check `https://github.com/ada-url/ada/security` and the
  release notes at every milestone, and before every release.
- **Procedure.** Update only together with the server reference:
  1. Download the official release `singleheader.zip`, into an empty folder.
  2. Record its SHA-256, and the SHA-256 of each file, in the table above.
  3. Rebuild, and repeat the checks in the build table above, including the
     exports.
  4. Regenerate the vectors with the Node release that bundles the same ada
     (`server/scripts/build_hostname_vectors.mjs`), and confirm
     `referenceAdaVersion`.
  5. Run the device vector test on the emulator **and** on a physical arm64
     device.

  **A changed expectation is a contract change and needs review** (security
  review S21, S27, S30).
- ada and the server's tr46 check are separate implementations. Where they
  disagree, the server refuses the value (`idnaReferenceVectors` in the
  contract). An update to either one can move that list, and its test fails
  until the change is reviewed.
