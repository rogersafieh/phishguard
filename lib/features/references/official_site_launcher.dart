// Feature 009, T916: the official-site handoff (FR-30-16; research R6).
//
// The only file in the app that uses the `phishguard/official_site` channel.
// It passes a destination's **id**, never an address: the Android side
// resolves the id against its own list, refuses any other id, and refuses
// in a non-debuggable build. So no address from a message can be opened from
// here, even by mistake, and nothing is appended to the official address.

import 'package:flutter/services.dart';
import 'package:phishguard/domain/references/destinations.dart';

/// Opens an official destination in the user's browser.
abstract interface class OfficialSiteLauncher {
  /// Opens [destination]. True when the platform opened it.
  Future<bool> open(OfficialDestination destination);
}

/// The platform channel's name.
const String kOfficialSiteChannel = 'phishguard/official_site';

/// The launcher backed by the Android host.
final class PlatformOfficialSiteLauncher implements OfficialSiteLauncher {
  /// Creates the launcher.
  const PlatformOfficialSiteLauncher();

  static const MethodChannel _channel = MethodChannel(kOfficialSiteChannel);

  @override
  Future<bool> open(OfficialDestination destination) async {
    try {
      final opened = await _channel.invokeMethod<bool>(
        'open',
        <String, Object>{'id': destination.id},
      );
      return opened ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }
}
