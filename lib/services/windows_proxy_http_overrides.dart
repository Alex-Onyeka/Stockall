import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:win32/win32.dart';

/// Reads the Windows system HTTP/HTTPS proxy from the current user's registry
/// (`HKCU\Software\Microsoft\Windows\CurrentVersion\Internet Settings`) and
/// configures Dart's global [HttpClient] to respect it (falling back to
/// `DIRECT`).
///
/// Chrome and Edge use the Windows system proxy automatically, whereas Dart's
/// default [HttpClient] ignores it — causing Stockall to fail network calls on
/// Windows machines that route traffic through a system proxy, ISP tool, or
/// antivirus web shield.
class WindowsProxyHttpOverrides extends HttpOverrides {
  static void installIfWindows() {
    if (kIsWeb || !Platform.isWindows) return;
    HttpOverrides.global = WindowsProxyHttpOverrides();
  }

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    final client = super.createHttpClient(context);
    client.findProxy = _findProxy;
    return client;
  }

  static String _findProxy(Uri uri) {
    // 1. Respect standard environment proxy variables if set.
    final envProxy = HttpClient.findProxyFromEnvironment(uri);
    if (envProxy != 'DIRECT') {
      return envProxy;
    }

    // 2. Fall back to Windows Internet Settings registry proxy.
    final winProxy = _readWindowsRegistryProxy(uri.scheme);
    if (winProxy != null && winProxy.isNotEmpty) {
      return 'PROXY $winProxy; DIRECT';
    }
    return 'DIRECT';
  }

  static String? _readWindowsRegistryProxy(String scheme) {
    if (!Platform.isWindows) return null;
    final subKey =
        'Software\\Microsoft\\Windows\\CurrentVersion\\Internet Settings'
            .toNativeUtf16();
    final hKeyPtr = calloc<IntPtr>();
    try {
      final openRes = RegOpenKeyEx(
        HKEY_CURRENT_USER,
        subKey,
        0,
        KEY_READ,
        hKeyPtr,
      );
      if (openRes != ERROR_SUCCESS) return null;
      final hKey = hKeyPtr.value;
      try {
        final enabled = _readDword(hKey, 'ProxyEnable');
        if (enabled != 1) return null;

        final rawServer = _readString(hKey, 'ProxyServer')?.trim();
        if (rawServer == null || rawServer.isEmpty) return null;

        // Format can be either "host:port" or
        // "http=host:port;https=host:port;ftp=host:port".
        if (!rawServer.contains('=')) {
          return rawServer;
        }
        final parts = rawServer.split(';');
        String? fallback;
        for (final part in parts) {
          final eq = part.indexOf('=');
          if (eq <= 0) continue;
          final key = part.substring(0, eq).trim().toLowerCase();
          final val = part.substring(eq + 1).trim();
          if (val.isEmpty) continue;
          fallback ??= val;
          if (key == scheme.toLowerCase()) {
            return val;
          }
        }
        return fallback;
      } finally {
        RegCloseKey(hKey);
      }
    } catch (_) {
      return null;
    } finally {
      calloc.free(subKey);
      calloc.free(hKeyPtr);
    }
  }

  static int? _readDword(int hKey, String name) {
    final valueName = name.toNativeUtf16();
    final data = calloc<Uint32>();
    final dataSize = calloc<Uint32>()..value = sizeOf<Uint32>();
    try {
      final res = RegQueryValueEx(
        hKey,
        valueName,
        nullptr,
        nullptr,
        data.cast<Uint8>(),
        dataSize,
      );
      if (res != ERROR_SUCCESS) return null;
      return data.value;
    } finally {
      calloc.free(valueName);
      calloc.free(data);
      calloc.free(dataSize);
    }
  }

  static String? _readString(int hKey, String name) {
    final valueName = name.toNativeUtf16();
    final dataSize = calloc<Uint32>();
    try {
      final probe = RegQueryValueEx(
        hKey,
        valueName,
        nullptr,
        nullptr,
        nullptr,
        dataSize,
      );
      if (probe != ERROR_SUCCESS || dataSize.value <= 2) return null;
      final buffer = calloc<Uint8>(dataSize.value);
      try {
        final read = RegQueryValueEx(
          hKey,
          valueName,
          nullptr,
          nullptr,
          buffer,
          dataSize,
        );
        if (read != ERROR_SUCCESS) return null;
        return buffer.cast<Utf16>().toDartString();
      } finally {
        calloc.free(buffer);
      }
    } finally {
      calloc.free(valueName);
      calloc.free(dataSize);
    }
  }
}
