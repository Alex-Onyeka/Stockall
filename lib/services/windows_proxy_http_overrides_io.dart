import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:win32/win32.dart';

// ---------------------------------------------------------------------------
// Minimal Win32 CryptoAPI (crypt32.dll) FFI structs & bindings
// ---------------------------------------------------------------------------

const int _x509AsnEncoding = 0x00000001;
const int _pkcs7AsnEncoding = 0x00010000;
const int _certEncoding = _x509AsnEncoding | _pkcs7AsnEncoding;
const int _authTypeServer = 2;
const int _certChainPolicySsl = 4;

final class _CertContext extends Struct {
  @Uint32()
  external int dwCertEncodingType;

  external Pointer<Uint8> pbCertEncoded;

  @Uint32()
  external int cbCertEncoded;

  external Pointer<Void> pCertInfo;

  external Pointer<Void> hCertStore;
}

final class _CtlUsage extends Struct {
  @Uint32()
  external int cUsageIdentifier;

  external Pointer<Pointer<Utf8>> rgpszUsageIdentifier;
}

final class _CertUsageMatch extends Struct {
  @Uint32()
  external int dwType;

  external _CtlUsage usage;
}

final class _CertChainPara extends Struct {
  @Uint32()
  external int cbSize;

  external _CertUsageMatch requestedUsage;
}

final class _SslExtraCertChainPolicyPara extends Struct {
  @Uint32()
  external int cbSize;

  @Uint32()
  external int dwAuthType;

  @Uint32()
  external int fdwChecks;

  external Pointer<Utf16> pwszServerName;
}

final class _CertChainPolicyPara extends Struct {
  @Uint32()
  external int cbSize;

  @Uint32()
  external int dwFlags;

  external Pointer<Void> pvExtraPolicyPara;
}

final class _CertChainPolicyStatus extends Struct {
  @Uint32()
  external int cbSize;

  @Uint32()
  external int dwError;

  @Int32()
  external int lChainIndex;

  @Int32()
  external int lElementIndex;

  external Pointer<Void> pvExtraPolicyStatus;
}

typedef _CertOpenSystemStoreWNative = Pointer<Void> Function(
  IntPtr hProv,
  Pointer<Utf16> szSubsystemProtocol,
);
typedef _CertOpenSystemStoreWDart = Pointer<Void> Function(
  int hProv,
  Pointer<Utf16> szSubsystemProtocol,
);

typedef _CertEnumCertificatesInStoreNative = Pointer<_CertContext> Function(
  Pointer<Void> hCertStore,
  Pointer<_CertContext> pPrevCertContext,
);
typedef _CertEnumCertificatesInStoreDart = Pointer<_CertContext> Function(
  Pointer<Void> hCertStore,
  Pointer<_CertContext> pPrevCertContext,
);

typedef _CertCloseStoreNative = Int32 Function(
  Pointer<Void> hCertStore,
  Uint32 dwFlags,
);
typedef _CertCloseStoreDart = int Function(
  Pointer<Void> hCertStore,
  int dwFlags,
);

typedef _CertCreateCertificateContextNative = Pointer<_CertContext> Function(
  Uint32 dwCertEncodingType,
  Pointer<Uint8> pbCertEncoded,
  Uint32 cbCertEncoded,
);
typedef _CertCreateCertificateContextDart = Pointer<_CertContext> Function(
  int dwCertEncodingType,
  Pointer<Uint8> pbCertEncoded,
  int cbCertEncoded,
);

typedef _CertFreeCertificateContextNative = Int32 Function(
  Pointer<_CertContext> pCertContext,
);
typedef _CertFreeCertificateContextDart = int Function(
  Pointer<_CertContext> pCertContext,
);

typedef _CertGetCertificateChainNative = Int32 Function(
  Pointer<Void> hChainEngine,
  Pointer<_CertContext> pCertContext,
  Pointer<Void> pTime,
  Pointer<Void> hAdditionalStore,
  Pointer<_CertChainPara> pChainPara,
  Uint32 dwFlags,
  Pointer<Void> pvReserved,
  Pointer<Pointer<Void>> ppChainContext,
);
typedef _CertGetCertificateChainDart = int Function(
  Pointer<Void> hChainEngine,
  Pointer<_CertContext> pCertContext,
  Pointer<Void> pTime,
  Pointer<Void> hAdditionalStore,
  Pointer<_CertChainPara> pChainPara,
  int dwFlags,
  Pointer<Void> pvReserved,
  Pointer<Pointer<Void>> ppChainContext,
);

typedef _CertFreeCertificateChainNative = Void Function(
  Pointer<Void> pChainContext,
);
typedef _CertFreeCertificateChainDart = void Function(
  Pointer<Void> pChainContext,
);

typedef _CertVerifyCertificateChainPolicyNative = Int32 Function(
  Pointer<Void> pszPolicyOID,
  Pointer<Void> pChainContext,
  Pointer<_CertChainPolicyPara> pPolicyPara,
  Pointer<_CertChainPolicyStatus> pPolicyStatus,
);
typedef _CertVerifyCertificateChainPolicyDart = int Function(
  Pointer<Void> pszPolicyOID,
  Pointer<Void> pChainContext,
  Pointer<_CertChainPolicyPara> pPolicyPara,
  Pointer<_CertChainPolicyStatus> pPolicyStatus,
);

class _Crypt32 {
  static _Crypt32? _instance;
  static _Crypt32? get instance {
    if (_instance != null) return _instance;
    try {
      final lib = DynamicLibrary.open('crypt32.dll');
      _instance = _Crypt32._(lib);
      return _instance;
    } catch (_) {
      return null;
    }
  }

  final _CertOpenSystemStoreWDart certOpenSystemStoreW;
  final _CertEnumCertificatesInStoreDart certEnumCertificatesInStore;
  final _CertCloseStoreDart certCloseStore;
  final _CertCreateCertificateContextDart certCreateCertificateContext;
  final _CertFreeCertificateContextDart certFreeCertificateContext;
  final _CertGetCertificateChainDart certGetCertificateChain;
  final _CertFreeCertificateChainDart certFreeCertificateChain;
  final _CertVerifyCertificateChainPolicyDart certVerifyCertificateChainPolicy;

  _Crypt32._(DynamicLibrary lib)
      : certOpenSystemStoreW = lib.lookupFunction<_CertOpenSystemStoreWNative,
            _CertOpenSystemStoreWDart>('CertOpenSystemStoreW'),
        certEnumCertificatesInStore = lib.lookupFunction<
            _CertEnumCertificatesInStoreNative,
            _CertEnumCertificatesInStoreDart>('CertEnumCertificatesInStore'),
        certCloseStore =
            lib.lookupFunction<_CertCloseStoreNative, _CertCloseStoreDart>(
                'CertCloseStore'),
        certCreateCertificateContext = lib.lookupFunction<
            _CertCreateCertificateContextNative,
            _CertCreateCertificateContextDart>('CertCreateCertificateContext'),
        certFreeCertificateContext = lib.lookupFunction<
            _CertFreeCertificateContextNative,
            _CertFreeCertificateContextDart>('CertFreeCertificateContext'),
        certGetCertificateChain = lib.lookupFunction<
            _CertGetCertificateChainNative,
            _CertGetCertificateChainDart>('CertGetCertificateChain'),
        certFreeCertificateChain = lib.lookupFunction<
            _CertFreeCertificateChainNative,
            _CertFreeCertificateChainDart>('CertFreeCertificateChain'),
        certVerifyCertificateChainPolicy = lib.lookupFunction<
                _CertVerifyCertificateChainPolicyNative,
                _CertVerifyCertificateChainPolicyDart>(
            'CertVerifyCertificateChainPolicy');
}

/// Configures Dart's global [HttpClient] on Windows to:
/// 1. Respect the Windows system HTTP/HTTPS proxy from the registry
///    (`HKCU\Software\Microsoft\Windows\CurrentVersion\Internet Settings`),
///    falling back to `DIRECT`.
/// 2. Trust certificates from the Windows Certificate Store (`ROOT` and `CA`)
///    by loading them into [SecurityContext.defaultContext] at startup.
/// 3. Fall back to real-time Windows CryptoAPI SSL chain verification
///    (`CertGetCertificateChain` + `CertVerifyCertificateChainPolicy`) when
///    BoringSSL rejects a certificate that Windows itself trusts (for example,
///    antivirus HTTPS scanning root CAs, corporate proxies, or AIA-fetched
///    intermediate certificates).
class WindowsProxyHttpOverrides extends HttpOverrides {
  static bool _installed = false;
  static int loadedWindowsCertCount = 0;

  static void installIfWindows() {
    if (kIsWeb || !Platform.isWindows) return;
    if (!_installed) {
      _installed = true;
      loadedWindowsCertCount = _loadWindowsTrustedCertificates();
    }
    HttpOverrides.global = WindowsProxyHttpOverrides();
  }

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    final client = super.createHttpClient(context);
    client.findProxy = _findProxy;
    client.badCertificateCallback = _verifyWithWindowsStore;
    return client;
  }

  // -------------------------------------------------------------------------
  // Windows Certificate Store integration
  // -------------------------------------------------------------------------

  static int _loadWindowsTrustedCertificates() {
    final crypt32 = _Crypt32.instance;
    if (crypt32 == null) return 0;

    final ctx = SecurityContext.defaultContext;
    var loaded = 0;
    for (final storeName in const ['ROOT', 'CA']) {
      final storeNamePtr = storeName.toNativeUtf16();
      Pointer<Void> hStore = nullptr;
      try {
        hStore = crypt32.certOpenSystemStoreW(0, storeNamePtr);
        if (hStore == nullptr) continue;

        Pointer<_CertContext> certPtr = nullptr;
        while (true) {
          certPtr = crypt32.certEnumCertificatesInStore(hStore, certPtr);
          if (certPtr == nullptr) break;
          try {
            final cert = certPtr.ref;
            if ((cert.dwCertEncodingType & _x509AsnEncoding) == 0) continue;
            if (cert.pbCertEncoded == nullptr || cert.cbCertEncoded <= 0) {
              continue;
            }
            final derBytes = cert.pbCertEncoded.asTypedList(cert.cbCertEncoded);
            final pemBytes = _derToPemBytes(derBytes);
            ctx.setTrustedCertificatesBytes(pemBytes);
            loaded++;
          } catch (_) {
            // Skip duplicate or non-importable certificates.
          }
        }
      } catch (_) {
        // Ignore store access failures and continue with remaining stores.
      } finally {
        if (hStore != nullptr) {
          crypt32.certCloseStore(hStore, 0);
        }
        calloc.free(storeNamePtr);
      }
    }
    return loaded;
  }

  static List<int> _derToPemBytes(List<int> derBytes) {
    final b64 = base64.encode(derBytes);
    final buffer = StringBuffer('-----BEGIN CERTIFICATE-----\n');
    for (var i = 0; i < b64.length; i += 64) {
      final end = (i + 64 < b64.length) ? i + 64 : b64.length;
      buffer.writeln(b64.substring(i, end));
    }
    buffer.writeln('-----END CERTIFICATE-----');
    return ascii.encode(buffer.toString());
  }

  static bool _verifyWithWindowsStore(
    X509Certificate cert,
    String host,
    int port,
  ) {
    return verifyDerCertificateWithWindows(cert.der, host);
  }

  /// Verifies a DER-encoded X.509 server certificate against the Windows
  /// CryptoAPI trust store for [host] using `CERT_CHAIN_POLICY_SSL`.
  static bool verifyDerCertificateWithWindows(
    List<int> derBytes,
    String host,
  ) {
    if (!Platform.isWindows || derBytes.isEmpty) return false;
    final crypt32 = _Crypt32.instance;
    if (crypt32 == null) return false;

    final derPtr = calloc<Uint8>(derBytes.length);
    derPtr.asTypedList(derBytes.length).setAll(0, derBytes);

    final chainPara = calloc<_CertChainPara>();
    final ppChainContext = calloc<Pointer<Void>>();
    final sslExtra = calloc<_SslExtraCertChainPolicyPara>();
    final policyPara = calloc<_CertChainPolicyPara>();
    final policyStatus = calloc<_CertChainPolicyStatus>();
    final hostPtr = host.isNotEmpty ? host.toNativeUtf16() : nullptr;

    Pointer<_CertContext> certContext = nullptr;
    Pointer<Void> chainContext = nullptr;

    try {
      certContext = crypt32.certCreateCertificateContext(
        _certEncoding,
        derPtr,
        derBytes.length,
      );
      if (certContext == nullptr) return false;

      chainPara.ref.cbSize = sizeOf<_CertChainPara>();

      final gotChain = crypt32.certGetCertificateChain(
        nullptr,
        certContext,
        nullptr,
        nullptr,
        chainPara,
        0,
        nullptr,
        ppChainContext,
      );
      if (gotChain == 0) return false;

      chainContext = ppChainContext.value;
      if (chainContext == nullptr) return false;

      sslExtra.ref
        ..cbSize = sizeOf<_SslExtraCertChainPolicyPara>()
        ..dwAuthType = _authTypeServer
        ..fdwChecks = 0
        ..pwszServerName = hostPtr;

      policyPara.ref
        ..cbSize = sizeOf<_CertChainPolicyPara>()
        ..dwFlags = 0
        ..pvExtraPolicyPara = sslExtra.cast<Void>();

      policyStatus.ref.cbSize = sizeOf<_CertChainPolicyStatus>();

      final verified = crypt32.certVerifyCertificateChainPolicy(
        Pointer<Void>.fromAddress(_certChainPolicySsl),
        chainContext,
        policyPara,
        policyStatus,
      );

      return verified != 0 && policyStatus.ref.dwError == 0;
    } catch (_) {
      return false;
    } finally {
      if (chainContext != nullptr) {
        crypt32.certFreeCertificateChain(chainContext);
      }
      if (certContext != nullptr) {
        crypt32.certFreeCertificateContext(certContext);
      }
      if (hostPtr != nullptr) {
        calloc.free(hostPtr);
      }
      calloc.free(policyStatus);
      calloc.free(policyPara);
      calloc.free(sslExtra);
      calloc.free(ppChainContext);
      calloc.free(chainPara);
      calloc.free(derPtr);
    }
  }

  // -------------------------------------------------------------------------
  // Windows Registry Proxy integration
  // -------------------------------------------------------------------------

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
