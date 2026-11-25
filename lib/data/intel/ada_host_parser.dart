/// The ada WHATWG URL parser over dart:ffi (Feature 005, D11).
///
/// ada is the engine of the reference runtime (Node's bundled ada 3.4.4
/// generated the shared hostname vectors), so the device produces the
/// hostname the contract expects. The server re-validates it with its runtime
/// URL AND tr46, and refuses it if either disagrees (security review S30).
/// Vendored
/// from source in `third_party/ada/` and built by the NDK into
/// `libphishguard_url.so` (android/app/src/main/cpp/CMakeLists.txt).
///
/// Exactly five C functions are bound. Input crosses the boundary as a
/// length-delimited UTF-8 buffer; every `ada_url` is freed in a `finally`
/// (security review S27).
///
/// Available on Android only. Elsewhere — including host-side `flutter test`
/// — `AdaHostParser.tryLoad` returns null, and normalisation reports
/// "not processable" and sends nothing.
library;

import 'dart:convert';
import 'dart:ffi';
import 'dart:io' show Platform;

import 'package:ffi/ffi.dart';
import 'package:phishguard/domain/intel/hostname/whatwg_host_parser.dart';

final class _AdaString extends Struct {
  external Pointer<Uint8> data;

  @Size()
  external int length;
}

typedef _ParseNative = Pointer<Void> Function(Pointer<Uint8>, Size);
typedef _Parse = Pointer<Void> Function(Pointer<Uint8>, int);
typedef _IsValidNative = Bool Function(Pointer<Void>);
typedef _IsValid = bool Function(Pointer<Void>);
typedef _GetStringNative = _AdaString Function(Pointer<Void>);
typedef _GetString = _AdaString Function(Pointer<Void>);
typedef _HostTypeNative = Uint8 Function(Pointer<Void>);
typedef _HostType = int Function(Pointer<Void>);
typedef _FreeNative = Void Function(Pointer<Void>);
typedef _Free = void Function(Pointer<Void>);

/// The WHATWG host parser backed by the vendored ada library.
final class AdaHostParser implements WhatwgHostParser {
  AdaHostParser._(DynamicLibrary lib)
    : _parse = lib.lookupFunction<_ParseNative, _Parse>('ada_parse'),
      _isValid = lib.lookupFunction<_IsValidNative, _IsValid>('ada_is_valid'),
      _hostname = lib.lookupFunction<_GetStringNative, _GetString>(
        'ada_get_hostname',
      ),
      _hostType = lib.lookupFunction<_HostTypeNative, _HostType>(
        'ada_get_host_type',
      ),
      _free = lib.lookupFunction<_FreeNative, _Free>('ada_free');

  /// The shared library's file name, as built by CMake.
  static const String libraryName = 'libphishguard_url.so';

  final _Parse _parse;
  final _IsValid _isValid;
  final _GetString _hostname;
  final _HostType _hostType;
  final _Free _free;

  /// Loads the parser, or returns null if it is unavailable on this platform.
  static AdaHostParser? tryLoad() {
    if (!Platform.isAndroid) return null;
    try {
      return AdaHostParser._(DynamicLibrary.open(libraryName));
    } on Object {
      return null;
    }
  }

  @override
  WhatwgHost? parse(String absoluteUrl) {
    final bytes = utf8.encode(absoluteUrl);
    if (bytes.isEmpty) return null;
    final buffer = malloc<Uint8>(bytes.length);
    Pointer<Void>? url;
    try {
      buffer.asTypedList(bytes.length).setAll(0, bytes);
      url = _parse(buffer, bytes.length);
      if (url == nullptr || !_isValid(url)) return null;
      final host = _hostname(url);
      // For http(s) the WHATWG host is always ASCII (A-labels, IPv4, or a
      // bracketed IPv6). Anything else from the native side fails closed
      // rather than being decoded. The bytes are copied before ada_free,
      // because they point into ada's own buffer.
      final hostBytes = host.length == 0
          ? const <int>[]
          : List<int>.of(host.data.asTypedList(host.length));
      if (hostBytes.any((b) => b == 0 || b > 0x7f)) return null;
      final hostname = String.fromCharCodes(hostBytes);
      final type = switch (_hostType(url)) {
        1 => WhatwgHostType.ipv4,
        2 => WhatwgHostType.ipv6,
        _ => WhatwgHostType.domain,
      };
      return WhatwgHost(hostname: hostname, type: type);
    } finally {
      if (url != null && url != nullptr) _free(url);
      malloc.free(buffer);
    }
  }
}
