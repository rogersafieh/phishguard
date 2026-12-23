// Feature 014, FR-32 (PRD Amendment 009): opens the phone's dialler.
//
// The only file in the app that uses the `phishguard/dialer` channel. The
// Android side opens the dialler (ACTION_DIAL) with the number filled in. It
// never places a call, needs no phone permission, and refuses anything that is
// not a plain phone number.

import 'package:flutter/services.dart';

/// Opens the system dialler.
abstract interface class Dialer {
  /// Opens the dialler with [number] filled in. True when it opened.
  Future<bool> dial(String number);
}

/// The platform channel's name.
const String kDialerChannel = 'phishguard/dialer';

/// The dialler backed by the Android host.
final class PlatformDialer implements Dialer {
  /// Creates the dialler.
  const PlatformDialer();

  static const MethodChannel _channel = MethodChannel(kDialerChannel);

  @override
  Future<bool> dial(String number) async {
    try {
      final opened = await _channel.invokeMethod<bool>('dial', <String, Object>{
        'number': number,
      });
      return opened ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }
}
