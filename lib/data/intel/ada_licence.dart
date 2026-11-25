/// The licence notice for the vendored ada library (third_party/ada).
///
/// ada is compiled into every APK as `libphishguard_url.so`, whether or not
/// FR-25 is enabled, so its notice must travel with the app. ada is licensed
/// "Apache-2.0 OR MIT"; PhishGuard elects MIT, whose only condition is that
/// this notice accompanies copies. `registerAdaLicence` adds it to Flutter's
/// LicenseRegistry, which any standard licences page lists.
///
/// test/unit/intel/contract_integrity_test.dart keeps this text identical to
/// third_party/ada/LICENSE-MIT.
library;

import 'package:flutter/foundation.dart';

/// The packages the notice covers, as shown on a licences page.
const List<String> adaLicencePackages = ['ada (WHATWG URL parser, v3.4.4)'];

/// third_party/ada/LICENSE-MIT, verbatim.
const String adaMitLicence = '''
Copyright 2023 Yagiz Nizipli and Daniel Lemire

Permission is hereby granted, free of charge, to any person obtaining a copy of
this software and associated documentation files (the "Software"), to deal in
the Software without restriction, including without limitation the rights to
use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of
the Software, and to permit persons to whom the Software is furnished to do so,
subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS
FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR
COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER
IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN
CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
''';

/// Adds the ada notice to the app's licence registry. Call once at startup.
void registerAdaLicence() {
  LicenseRegistry.addLicense(
    () => Stream.value(
      const LicenseEntryWithLineBreaks(adaLicencePackages, adaMitLicence),
    ),
  );
}
