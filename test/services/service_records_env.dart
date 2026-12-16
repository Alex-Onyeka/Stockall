import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:stockall/classes/payment_entry/payment_entry.dart';
import 'package:stockall/classes/services/service_record.dart';
import 'package:stockall/classes/services/temp_service.dart';
import 'package:stockall/classes/temp_current_shop/temp_current_shop.dart';
import 'package:stockall/classes/temp_logged_in_user/logged_in_user.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/classes/temp_shop/temp_shop_class.dart';
import 'package:stockall/classes/user_class/temp_user_class.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/local_database/logged_in_user/logged_in_user_func.dart';
import 'package:stockall/local_database/main_database.dart';
import 'package:stockall/local_database/main_receipt/unsync_funcs/created/created_receipts_func.dart';
import 'package:stockall/local_database/service_records/service_records_func.dart';
import 'package:stockall/local_database/service_records/unsync_funcs/created/created_service_records_func.dart';
import 'package:stockall/local_database/service_records/unsync_funcs/deleted/deleted_service_records_func.dart';
import 'package:stockall/local_database/service_records/unsync_funcs/updated/updated_service_records_func.dart';
import 'package:stockall/local_database/services/services_func.dart';
import 'package:stockall/local_database/shop_current/current_shop_func.dart';
import 'package:stockall/providers/connectivity_provider.dart';
import 'package:stockall/providers/service_records_provider.dart';
import 'package:stockall/providers/shop_provider.dart';
import 'package:stockall/providers/user_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// Shared set-up for the service booking tests that save and sync: real
// Hive boxes in a temp folder, shop 1 with an owner signed in, and an
// in-memory server standing in for Supabase. Not a test file itself.

class _MemoryAsyncStorage extends GotrueAsyncStorage {
  final _items = <String, String>{};

  @override
  Future<String?> getItem({required String key}) async => _items[key];

  @override
  Future<void> setItem({required String key, required String value}) async =>
      _items[key] = value;

  @override
  Future<void> removeItem({required String key}) async => _items.remove(key);
}

// The tables, as rows by uuid, with the parts of PostgREST the app uses:
// eq, in, gte and lt filters, ordering by uuid only, offset and limit, and the
// server's own limit of 1,000 rows a read.
class FakeServer {
  static const rowLimit = 1000;

  final tables = <String, Map<String, Map<String, dynamic>>>{};

  // Runs while a write is on its way, before it is applied.
  Future<void> Function(String method, String table)? onWrite;

  // Tables whose writes fail.
  final failing = <String>{};

  Map<String, Map<String, dynamic>> table(String name) =>
      tables.putIfAbsent(name, () => {});

  void reset() {
    tables.clear();
    failing.clear();
    onWrite = null;
  }

  bool _matches(Map<String, dynamic> row, Map<String, List<String>> query) {
    for (final (key, value) in [
      for (final entry in query.entries)
        for (final value in entry.value) (entry.key, value),
    ]) {
      final cell = row[key]?.toString();
      if (value.startsWith('eq.')) {
        if (cell != value.substring(3)) return false;
      } else if (value.startsWith('gte.')) {
        if (cell == null || cell.compareTo(value.substring(4)) < 0) return false;
      } else if (value.startsWith('lt.')) {
        if (cell == null || cell.compareTo(value.substring(3)) >= 0) {
          return false;
        }
      } else if (value.startsWith('in.(')) {
        final wanted =
            value
                .substring(4, value.length - 1)
                .split(',')
                .map((v) => v.replaceAll('"', ''))
                .toSet();
        if (!wanted.contains(cell)) return false;
      }
    }
    return true;
  }

  Future<http.Response> handle(http.Request request) async {
    final headers = {'content-type': 'application/json; charset=utf-8'};
    final segments = request.url.pathSegments;
    if (segments.length < 3 || segments[1] != 'v1') {
      return http.Response('{}', 200, headers: headers, request: request);
    }
    final name = segments[2];
    final rows = table(name);
    final query = {...request.url.queryParametersAll}
      ..removeWhere(
        (key, _) => {
          'select',
          'order',
          'offset',
          'limit',
          'on_conflict',
          'columns',
        }.contains(key),
      );
    if (request.method == 'GET') {
      final matching =
          rows.values.where((row) => _matches(row, query)).toList()..sort(
            (a, b) => a['uuid'].toString().compareTo(b['uuid'].toString()),
          );
      final params = request.url.queryParameters;
      final offset = int.tryParse(params['offset'] ?? '') ?? 0;
      var limit = int.tryParse(params['limit'] ?? '') ?? rowLimit;
      if (limit > rowLimit) limit = rowLimit;
      return http.Response(
        jsonEncode(matching.skip(offset).take(limit).toList()),
        200,
        headers: headers,
        request: request,
      );
    }
    // The body is read before anything else changes, as a sent request.
    final body = request.body.isEmpty ? null : jsonDecode(request.body);
    await onWrite?.call(request.method, name);
    if (failing.contains(name)) {
      return http.Response(
        '{"message":"failed","code":"500"}',
        500,
        headers: headers,
        request: request,
      );
    }
    if (request.method == 'POST') {
      for (final row in body is List ? body : [body]) {
        final map = Map<String, dynamic>.from(row as Map);
        final uuid = map['uuid']?.toString() ?? 'row-${rows.length}';
        rows[uuid] = {...?rows[uuid], ...map};
      }
    } else if (request.method == 'PATCH') {
      for (final row in rows.values.where((r) => _matches(r, query))) {
        row.addAll(Map<String, dynamic>.from(body as Map));
      }
    } else if (request.method == 'DELETE') {
      rows.removeWhere((_, row) => _matches(row, query));
    }
    return http.Response('[]', 200, headers: headers, request: request);
  }
}

final server = FakeServer();
final records = ServiceRecordsProvider();
var _online = false;

// Online, the app reaches [server]; offline, the connectivity check fails
// as it does without a network plugin.
void goOnline() {
  _online = true;
  ConnectivityProvider().checkConnection(true);
}

void goOffline() {
  _online = false;
  ConnectivityProvider().checkConnection(false);
}

Future<void> setUpServiceRecords() async {
  final dir = Directory.systemTemp.createTempSync('stockall_service_records');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(
    const MethodChannel('plugins.flutter.io/path_provider'),
    (MethodCall methodCall) async => dir.path,
  );
  messenger.setMockMethodCallHandler(
    const MethodChannel('dev.fluttercommunity.plus/connectivity'),
    (MethodCall methodCall) async {
      if (!_online) throw PlatformException(code: 'offline');
      return ['wifi'];
    },
  );
  await Supabase.initialize(
    url: 'http://localhost',
    anonKey: 'test-anon-key',
    httpClient: MockClient(server.handle),
    authOptions: FlutterAuthClientOptions(
      localStorage: const EmptyLocalStorage(),
      pkceAsyncStorage: _MemoryAsyncStorage(),
      detectSessionInUri: false,
      autoRefreshToken: false,
    ),
  );
  await MainDatabase().initHive();
  await CurrentShopFunc().currentShopBox.add(TempCurrentShop(currentShopId: 1));
  ShopProvider().userShops = [serviceShop()];
  await signIn(role: 'Owner', access: const []);
}

TempShopClass serviceShop() => TempShopClass(
  shopId: 1,
  createdAt: DateTime.utc(2026),
  userId: 'owner-1',
  name: 'Shop',
  currency: 'NGN',
  isVerified: true,
  applyVAT: false,
  manageInventoryStorage: false,
  wholeSale: false,
  manageDepartments: false,
  printSalesDocket: false,
  closeSaleTimeString: null,
  trackCart: false,
  accessPin: null,
  manageProductions: false,
  manageProductionsStorage: false,
  manageProductionItems: false,
  customerPercentageReward: 0,
  manageCustomerReward: false,
  manageCustomerAccount: false,
);

Future<void> signIn({
  required String role,
  required List<String> access,
}) async {
  await LoggedInUserFunc().insertLoggedInUser(
    LoggedInUser(
      loggedInUser: TempUserClass(
        userId: 'staff-a',
        password: '',
        name: 'Ada',
        email: '',
        role: role,
        departmentUuids: const [],
        access: [Authorizations().makeSale, ...access],
      ),
    ),
  );
  await UserProvider().fetchCurrentUserOffline();
}

// Empties the booking boxes, the services queue and the server, offline.
Future<void> resetServiceRecords() async {
  goOffline();
  server.reset();
  await ServiceRecordsFunc().clear();
  await CreatedServiceRecordsFunc().clear();
  await UpdatedServiceRecordsFunc().clear();
  await DeletedServiceRecordsFunc().clear();
  await ServicesFunc().clearAll();
  await records.loadOffline();
}

var _n = 0;

// A booking of Haircut, ₦5,000, starting in an hour for an hour. Each one
// is a new hour, so they never overlap.
ServiceRecord newRecord({
  String serviceUuid = 'svc-hair',
  String serviceName = 'Haircut',
  DateTime? start,
  DateTime? end,
  double amount = 5000,
}) {
  _n++;
  final from = start ?? DateTime.now().add(Duration(hours: _n * 2));
  return ServiceRecord(
    uuid: 'rec-$_n-0000-0000-0000-000000000000',
    shopId: 1,
    serviceUuid: serviceUuid,
    serviceName: serviceName,
    start: from,
    end: end ?? from.add(const Duration(hours: 1)),
    unitPrice: amount,
    subtotal: amount,
    amount: amount,
    amountPaid: 0,
    serviceStatus: 'booked',
    staffId: 'staff-a',
    staffName: 'Ada',
    createdAt: DateTime.now(),
  );
}

ServiceModel newService({
  String uuid = 'svc-hair',
  String name = 'Haircut',
  double price = 5000,
}) => ServiceModel(
  uuid: uuid,
  shopId: 1,
  name: name,
  price: price,
  createdAt: DateTime.utc(2026),
  updatedAt: DateTime.utc(2026),
);

List<PaymentEntry> cash(double amount) => [
  PaymentEntry(method: PaymentMethods.cash, amount: amount),
];

// This booking's payment and refund receipts made on this device.
List<TempMainReceipt> receiptsOf(String recordUuid) =>
    CreatedReceiptsFunc()
        .getReceipts()
        .map((c) => c.receipt)
        .where((r) => r.serviceRecordUuid == recordUuid)
        .toList();

ServiceRecord stored(String uuid) => ServiceRecordsFunc().getByUuid(uuid)!;
