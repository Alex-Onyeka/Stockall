import 'dart:typed_data';

class DesktopBluetoothDevice {
  final String name;
  final String address;
  final bool connected;

  const DesktopBluetoothDevice({
    required this.name,
    required this.address,
    this.connected = false,
  });
}

Future<List<DesktopBluetoothDevice>> listWindowsBluetoothPrinters({
  bool issueInquiry = false,
}) async => const [];

Future<void> sendWindowsBluetoothBytes(
  String address,
  List<Uint8List> chunks,
) async {
  throw UnsupportedError('Windows Bluetooth printing is not supported here.');
}
