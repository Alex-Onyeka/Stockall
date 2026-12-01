import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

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

// Win32 BLUETOOTH_DEVICE_SEARCH_PARAMS (bthprops.cpl)
final class _BluetoothDeviceSearchParams extends Struct {
  @Uint32()
  external int dwSize;

  @Int32()
  external int fReturnAuthenticated;

  @Int32()
  external int fReturnRemembered;

  @Int32()
  external int fReturnUnknown;

  @Int32()
  external int fReturnConnected;

  @Int32()
  external int fIssueInquiry;

  @Uint8()
  external int cTimeoutMultiplier;

  external Pointer<Void> hRadio;
}

// Win32 SYSTEMTIME
final class _SystemTime extends Struct {
  @Uint16()
  external int wYear;
  @Uint16()
  external int wMonth;
  @Uint16()
  external int wDayOfWeek;
  @Uint16()
  external int wDay;
  @Uint16()
  external int wHour;
  @Uint16()
  external int wMinute;
  @Uint16()
  external int wSecond;
  @Uint16()
  external int wMilliseconds;
}

// Win32 BLUETOOTH_DEVICE_INFO (560 bytes)
final class _BluetoothDeviceInfo extends Struct {
  @Uint32()
  external int dwSize;

  @Uint64()
  external int address;

  @Uint32()
  external int ulClassofDevice;

  @Int32()
  external int fConnected;

  @Int32()
  external int fRemembered;

  @Int32()
  external int fAuthenticated;

  external _SystemTime stLastSeen;
  external _SystemTime stLastUsed;

  @Array(248)
  external Array<Uint16> szName;
}

// Packed SOCKADDR_BTH (30 bytes per ws2bth.h)
@Packed(1)
final class _SockAddrBth extends Struct {
  @Uint16()
  external int addressFamily;

  @Uint64()
  external int btAddr;

  // SerialPortServiceClass_UUID {00001101-0000-1000-8000-00805F9B34FB}
  @Uint32()
  external int data1;
  @Uint16()
  external int data2;
  @Uint16()
  external int data3;
  @Array(8)
  external Array<Uint8> data4;

  @Uint32()
  external int port;
}

typedef _BtFindFirstNative =
    Pointer<Void> Function(
      Pointer<_BluetoothDeviceSearchParams> pbtsp,
      Pointer<_BluetoothDeviceInfo> pbtdi,
    );
typedef _BtFindFirstDart =
    Pointer<Void> Function(
      Pointer<_BluetoothDeviceSearchParams> pbtsp,
      Pointer<_BluetoothDeviceInfo> pbtdi,
    );

typedef _BtFindNextNative =
    Int32 Function(
      Pointer<Void> hFind,
      Pointer<_BluetoothDeviceInfo> pbtdi,
    );
typedef _BtFindNextDart =
    int Function(
      Pointer<Void> hFind,
      Pointer<_BluetoothDeviceInfo> pbtdi,
    );

typedef _BtFindCloseNative = Int32 Function(Pointer<Void> hFind);
typedef _BtFindCloseDart = int Function(Pointer<Void> hFind);

typedef _WsaStartupNative = Int32 Function(Uint16 wVersionRequested, Pointer<Uint8> lpWSAData);
typedef _WsaStartupDart = int Function(int wVersionRequested, Pointer<Uint8> lpWSAData);

typedef _SocketNative = IntPtr Function(Int32 af, Int32 type, Int32 protocol);
typedef _SocketDart = int Function(int af, int type, int protocol);

typedef _ConnectNative = Int32 Function(IntPtr s, Pointer<Void> name, Int32 namelen);
typedef _ConnectDart = int Function(int s, Pointer<Void> name, int namelen);

typedef _SendNative = Int32 Function(IntPtr s, Pointer<Uint8> buf, Int32 len, Int32 flags);
typedef _SendDart = int Function(int s, Pointer<Uint8> buf, int len, int flags);

typedef _CloseSocketNative = Int32 Function(IntPtr s);
typedef _CloseSocketDart = int Function(int s);

typedef _WsaCleanupNative = Int32 Function();
typedef _WsaCleanupDart = int Function();

typedef _WsaGetLastErrorNative = Int32 Function();
typedef _WsaGetLastErrorDart = int Function();

const int _afBth = 32;
const int _sockStream = 1;
const int _bthProtoRfcomm = 3;
const int _invalidSocket = -1;
const int _socketError = -1;

String _formatBtAddress(int addr) {
  final bytes = <String>[];
  for (var i = 5; i >= 0; i--) {
    final byteVal = (addr >> (i * 8)) & 0xFF;
    bytes.add(byteVal.toRadixString(16).padLeft(2, '0').toUpperCase());
  }
  return bytes.join(':');
}

int? _parseBtAddress(String address) {
  final clean = address.replaceAll(RegExp(r'[^0-9A-Fa-f]'), '');
  if (clean.length != 12) return null;
  return int.tryParse(clean, radix: 16);
}

String _readUtf16Array(Array<Uint16> arr, int maxLen) {
  final codeUnits = <int>[];
  for (var i = 0; i < maxLen; i++) {
    final ch = arr[i];
    if (ch == 0) break;
    codeUnits.add(ch);
  }
  return String.fromCharCodes(codeUnits).trim();
}

/// Lists paired/remembered (and optionally nearby) Bluetooth devices on Windows.
Future<List<DesktopBluetoothDevice>> listWindowsBluetoothPrinters({
  bool issueInquiry = false,
}) async {
  if (!Platform.isWindows) return const [];

  DynamicLibrary? bthProps;
  try {
    bthProps = DynamicLibrary.open('bthprops.cpl');
  } catch (_) {
    return const [];
  }

  final findFirst = bthProps
      .lookupFunction<_BtFindFirstNative, _BtFindFirstDart>(
        'BluetoothFindFirstDevice',
      );
  final findNext = bthProps
      .lookupFunction<_BtFindNextNative, _BtFindNextDart>(
        'BluetoothFindNextDevice',
      );
  final findClose = bthProps
      .lookupFunction<_BtFindCloseNative, _BtFindCloseDart>(
        'BluetoothFindDeviceClose',
      );

  final params = calloc<_BluetoothDeviceSearchParams>();
  final info = calloc<_BluetoothDeviceInfo>();
  final devices = <DesktopBluetoothDevice>[];
  final seen = <String>{};

  try {
    params.ref.dwSize = sizeOf<_BluetoothDeviceSearchParams>();
    params.ref.fReturnAuthenticated = 1;
    params.ref.fReturnRemembered = 1;
    params.ref.fReturnUnknown = issueInquiry ? 1 : 0;
    params.ref.fReturnConnected = 1;
    params.ref.fIssueInquiry = issueInquiry ? 1 : 0;
    params.ref.cTimeoutMultiplier = issueInquiry ? 2 : 0;
    params.ref.hRadio = nullptr;

    info.ref.dwSize = sizeOf<_BluetoothDeviceInfo>();

    final handle = findFirst(params, info);
    if (handle.address != 0) {
      try {
        while (true) {
          final addr = _formatBtAddress(info.ref.address);
          if (seen.add(addr)) {
            final rawName = _readUtf16Array(info.ref.szName, 248);
            devices.add(
              DesktopBluetoothDevice(
                name: rawName.isEmpty ? addr : rawName,
                address: addr,
                connected: info.ref.fConnected != 0,
              ),
            );
          }
          info.ref.dwSize = sizeOf<_BluetoothDeviceInfo>();
          if (findNext(handle, info) == 0) break;
        }
      } finally {
        findClose(handle);
      }
    }
  } finally {
    calloc.free(params);
    calloc.free(info);
  }

  return devices;
}

/// Sends raw ESC/POS [chunks] to a paired Windows Bluetooth printer via RFCOMM.
Future<void> sendWindowsBluetoothBytes(
  String address,
  List<Uint8List> chunks,
) async {
  if (!Platform.isWindows) {
    throw UnsupportedError('Windows Bluetooth printing requires Windows.');
  }
  final btAddr = _parseBtAddress(address);
  if (btAddr == null) {
    throw ArgumentError('Invalid Bluetooth address: $address');
  }

  final ws2 = DynamicLibrary.open('ws2_32.dll');
  final wsaStartup = ws2.lookupFunction<_WsaStartupNative, _WsaStartupDart>('WSAStartup');
  final wsaSocket = ws2.lookupFunction<_SocketNative, _SocketDart>('socket');
  final wsaConnect = ws2.lookupFunction<_ConnectNative, _ConnectDart>('connect');
  final wsaSend = ws2.lookupFunction<_SendNative, _SendDart>('send');
  final wsaCloseSocket = ws2.lookupFunction<_CloseSocketNative, _CloseSocketDart>('closesocket');
  final wsaCleanup = ws2.lookupFunction<_WsaCleanupNative, _WsaCleanupDart>('WSACleanup');
  final wsaGetLastError = ws2.lookupFunction<_WsaGetLastErrorNative, _WsaGetLastErrorDart>('WSAGetLastError');

  // WSADATA is at most 408 bytes on x64 Windows.
  final wsaData = calloc<Uint8>(408);
  final startErr = wsaStartup(0x0202, wsaData);
  if (startErr != 0) {
    calloc.free(wsaData);
    throw StateError('Winsock initialization failed (error $startErr).');
  }

  int sock = _invalidSocket;
  final sockAddr = calloc<_SockAddrBth>();
  try {
    sock = wsaSocket(_afBth, _sockStream, _bthProtoRfcomm);
    if (sock == _invalidSocket) {
      throw StateError(
        'Could not open Bluetooth RFCOMM socket (WSA ${wsaGetLastError()}).',
      );
    }

    sockAddr.ref.addressFamily = _afBth;
    sockAddr.ref.btAddr = btAddr;
    // SerialPortServiceClass_UUID {00001101-0000-1000-8000-00805F9B34FB}
    sockAddr.ref.data1 = 0x00001101;
    sockAddr.ref.data2 = 0x0000;
    sockAddr.ref.data3 = 0x1000;
    const tail = [0x80, 0x00, 0x00, 0x80, 0x5F, 0x9B, 0x34, 0xFB];
    for (var i = 0; i < 8; i++) {
      sockAddr.ref.data4[i] = tail[i];
    }
    sockAddr.ref.port = 0; // BT_PORT_ANY -> resolve SPP channel via SDP

    var rc = wsaConnect(
      sock,
      sockAddr.cast<Void>(),
      sizeOf<_SockAddrBth>(),
    );
    if (rc == _socketError) {
      // Fallback to RFCOMM channel 1 if SDP lookup fails on some printers.
      sockAddr.ref.port = 1;
      rc = wsaConnect(
        sock,
        sockAddr.cast<Void>(),
        sizeOf<_SockAddrBth>(),
      );
    }
    if (rc == _socketError) {
      throw StateError(
        'Could not connect to Bluetooth printer $address (WSA ${wsaGetLastError()}). Ensure it is paired and powered on.',
      );
    }

    for (final chunk in chunks) {
      if (chunk.isEmpty) continue;
      final buf = calloc<Uint8>(chunk.length);
      try {
        buf.asTypedList(chunk.length).setAll(0, chunk);
        var sentTotal = 0;
        while (sentTotal < chunk.length) {
          final sent = wsaSend(
            sock,
            buf + sentTotal,
            chunk.length - sentTotal,
            0,
          );
          if (sent == _socketError || sent <= 0) {
            throw StateError(
              'Failed writing to Bluetooth printer (WSA ${wsaGetLastError()}).',
            );
          }
          sentTotal += sent;
        }
      } finally {
        calloc.free(buf);
      }
    }
  } finally {
    if (sock != _invalidSocket) {
      wsaCloseSocket(sock);
    }
    calloc.free(sockAddr);
    wsaCleanup();
    calloc.free(wsaData);
  }
}
