/// The licence notices of the on-device OCR components (Feature 011,
/// third_party/tesseract/README.md).
///
/// They ship in every APK, so their notices travel with it, on the licence
/// page the home screen opens. The texts are the vendored files themselves,
/// bundled as assets, so there is one copy of each.
///
/// libjpeg's licence asks that the app's documentation state that it "is
/// based in part on the work of the Independent JPEG Group"; its entry says
/// so first.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Asset paths of the vendored licence texts.
const String kApacheLicenceAsset = 'third_party/tesseract/LICENSE-APACHE-2.0';

/// Leptonica's BSD-2-Clause notice.
const String kLeptonicaLicenceAsset = 'third_party/tesseract/LICENSE-leptonica';

/// libjpeg's "LEGAL ISSUES" section.
const String kLibjpegLicenceAsset = 'third_party/tesseract/LICENSE-libjpeg';

/// libpng's notice.
const String kLibpngLicenceAsset = 'third_party/tesseract/LICENSE-libpng';

/// The statement libjpeg's licence requires.
const String kIjgAcknowledgement =
    'This software is based in part on the work of the Independent JPEG '
    'Group.';

/// The packages each notice covers, as a licence page lists them.
const Map<String, List<String>> kOcrLicencePackages = {
  kApacheLicenceAsset: [
    'Tesseract OCR 5.5.1',
    'Tesseract4Android 4.9.0',
    'tessdata_fast (Hebrew, Arabic and English models)',
  ],
  kLeptonicaLicenceAsset: ['Leptonica 1.85.0'],
  kLibjpegLicenceAsset: ['libjpeg (Independent JPEG Group) 9f'],
  kLibpngLicenceAsset: ['libpng 1.6.48'],
};

/// Adds the OCR notices to the app's licence registry. Call once at startup.
void registerOcrLicences({AssetBundle? bundle}) {
  LicenseRegistry.addLicense(() async* {
    final assets = bundle ?? rootBundle;
    for (final entry in kOcrLicencePackages.entries) {
      final text = await assets.loadString(entry.key);
      yield LicenseEntryWithLineBreaks(
        entry.value,
        entry.key == kLibjpegLicenceAsset
            ? '$kIjgAcknowledgement\n\n$text'
            : text,
      );
    }
  });
}
