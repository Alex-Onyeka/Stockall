import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/services/windows_proxy_http_overrides_io.dart';

void main() {
  test('loads Windows trusted certificates into SecurityContext', () {
    if (!Platform.isWindows) return;

    WindowsProxyHttpOverrides.installIfWindows();
    expect(
      WindowsProxyHttpOverrides.loadedWindowsCertCount,
      greaterThan(0),
      reason: 'Expected Windows ROOT/CA certificates to be loaded',
    );
  });

  test('rejects invalid DER bytes in Windows CryptoAPI verification', () {
    if (!Platform.isWindows) return;

    final ok = WindowsProxyHttpOverrides.verifyDerCertificateWithWindows(
      const [1, 2, 3, 4, 5],
      'example.com',
    );
    expect(ok, isFalse);
  });

  test('verifies a live TLS server certificate against Windows CryptoAPI',
      () async {
    if (!Platform.isWindows) return;

    SecureSocket? socket;
    try {
      socket = await SecureSocket.connect(
        'google.com',
        443,
        timeout: const Duration(seconds: 6),
      );
      final peerCert = socket.peerCertificate;
      expect(peerCert, isNotNull);

      final validHost =
          WindowsProxyHttpOverrides.verifyDerCertificateWithWindows(
        peerCert!.der,
        'google.com',
      );
      expect(validHost, isTrue);

      final wrongHost =
          WindowsProxyHttpOverrides.verifyDerCertificateWithWindows(
        peerCert.der,
        'definitely-not-google.example.invalid',
      );
      expect(wrongHost, isFalse);
    } on SocketException {
      // Skip live check if the test runner has no internet access.
    } finally {
      await socket?.close();
    }
  });
}
