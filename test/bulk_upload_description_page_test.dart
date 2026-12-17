import 'dart:convert';

import 'package:file_picker/file_picker.dart';
// The chooser's platform side isn't exported by the package.
// ignore: implementation_imports
import 'package:file_picker/src/platform/file_picker_platform_interface.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/bulk_upload/bulk_product_validator.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/local_database/products/products_func.dart';
import 'package:stockall/local_database/products/unsync_funcs/created_products/created_product_func.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/products/bulk_upload/bulk_upload_products_page.dart';
import 'package:stockall/providers/connectivity_provider.dart';

import 'hotel_screen_harness.dart';
import 'services/service_sale_fixtures.dart';

// The description column through the Bulk Upload page, at a mobile and a
// desktop width: choose a file, review it, upload it. Only the system's
// file chooser is replaced. The file's reading and checks are in
// bulk_upload_test.dart.

class _Chooser extends FilePickerPlatform {
  String csv = '';

  @override
  Future<FilePickerResult?> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    int compressionQuality = 0,
    bool allowMultiple = false,
    bool withData = false,
    bool withReadStream = false,
    bool lockParentWindow = false,
    bool readSequential = false,
    bool cancelUploadOnWindowBlur = true,
  }) async {
    final bytes = Uint8List.fromList(utf8.encode(csv));
    return FilePickerResult([
      PlatformFile(name: 'items.csv', size: bytes.length, bytes: bytes),
    ]);
  }
}

// Waits for the log queue: a log started between two real-clock steps
// needs a pump to finish, and left half done blocks every later save.
Future<void> finishLogs(WidgetTester tester) async {
  var done = false;
  await tester.runAsync(() async {
    mainLocalLog('Test: logs done').whenComplete(() => done = true);
  });
  for (var i = 0; i < 200 && !done; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump();
  }
  expect(done, isTrue, reason: 'the log queue is stuck');
}

Future<void> tapReal(WidgetTester tester, Finder finder, {int ms = 100}) async {
  await tester.ensureVisible(finder);
  await tester.runAsync(() async {
    await tester.tap(finder);
    await Future<void>.delayed(Duration(milliseconds: ms));
  });
  await settle(tester);
  await finishLogs(tester);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final chooser = _Chooser();

  setUpAll(() async {
    await setUpServiceSales();
    FilePickerPlatform.instance = chooser;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('dev.fluttercommunity.plus/connectivity'),
          (call) async => throw PlatformException(code: 'offline'),
        );
    ConnectivityProvider().isConnected = false;
  });
  tearDownAll(tearDownHotelHarness);

  final full = BulkProductValidator.fullHeaders;

  // A csv with [headers] and one row per entry, cells by column name.
  String file(List<String> headers, List<Map<String, String>> rows) => [
    headers.join(','),
    for (final row in rows)
      headers.map((h) => '"${row[h] ?? ''}"').join(','),
  ].join('\n');

  Future<void> choose(WidgetTester tester, String csv, Size size) async {
    chooser.csv = csv;
    await pumpSales(tester, const BulkUploadProductsPage(), size: size);
    await tapReal(tester, find.text('Choose .xlsx or .csv file'));
    expect(tester.takeException(), isNull);
    expect(find.text('items.csv'), findsOneWidget);
  }

  // What the server is sent for the product called [name]; the same
  // description must be in Hive.
  Map<String, dynamic> uploaded(String name) {
    final json = CreatedProductFunc()
        .getProducts()
        .singleWhere((p) => p.product.name == name)
        .product
        .toJson(isIncludeQuantity: true);
    final stored = ProductsFunc().getProducts().singleWhere(
      (p) => p.name == name,
    );
    expect(json.containsKey('description'), isTrue);
    expect(stored.description, json['description']);
    return json;
  }

  for (final MapEntry(key: where, value: size)
      in {'mobile': narrow, 'desktop': desktop}.entries) {
    group(where, () {
      testWidgets('the review shows them on listed rows and counts them', (
        tester,
      ) async {
        await choose(
          tester,
          file(full, [
            // Negative stock is an error, so this row is listed.
            {
              'name': 'Coke $where',
              'quantity': '-5',
              'description': '  Chilled\n50cl bottle ',
            },
            {'name': 'Rice $where', 'description': 'Long grain'},
            {'name': 'Beans $where'},
            {'name': 'Oil $where', 'description': '   '},
          ]),
          size,
        );
        expect(
          find.textContaining('4 products found  •  0 2-D  •  '
              '2 with descriptions  •  '),
          findsOneWidget,
        );
        expect(
          find.text('Description: Chilled\n50cl bottle'),
          findsOneWidget,
        );
        // Rows without problems aren't listed.
        expect(find.textContaining('Description: '), findsOneWidget);
      });

      testWidgets('the upload saves them, empty cells as none', (
        tester,
      ) async {
        await choose(
          tester,
          file(full, [
            // The same name twice: a warning, so the rows are listed.
            {
              'name': 'Twin $where',
              'barcode': '1',
              'description': 'First twin',
            },
            {'name': 'Twin $where', 'barcode': '2'},
            {
              'name': 'Coke $where',
              'description': '  Chilled\n50cl bottle ',
            },
            {'name': 'Beans $where'},
            {'name': 'Oil $where', 'description': '   '},
          ]),
          size,
        );
        expect(find.text('Description: First twin'), findsOneWidget);
        expect(find.textContaining('2 with descriptions'), findsOneWidget);

        await tapReal(tester, find.text('Upload 5 Products'));
        await tapReal(
          tester,
          find.descendant(
            of: find.byType(ConfirmationAlert),
            matching: find.text('Upload Anyway'),
          ),
          ms: 600,
        );
        expect(tester.takeException(), isNull);
        expect(
          find.textContaining('5 products added successfully'),
          findsOneWidget,
        );
        expect(
          uploaded('Coke $where')['description'],
          'Chilled\n50cl bottle',
        );
        expect(uploaded('Beans $where')['description'], isNull);
        expect(uploaded('Oil $where')['description'], isNull);
      });

      testWidgets('a file from the old Full template', (tester) async {
        await choose(
          tester,
          file(
            [
              for (final h in full)
                if (h != 'description') h,
            ],
            [
              {'name': 'Old $where', 'quantity': '5', 'discount_percent': '10'},
            ],
          ),
          size,
        );
        // The review is as it was: no mention of descriptions.
        expect(
          find.text('1 products found  •  0 2-D  •  '
              '0 with errors  •  0 with warnings'),
          findsOneWidget,
        );
        expect(find.textContaining('Description: '), findsNothing);

        await tapReal(tester, find.text('Upload 1 Products'), ms: 600);
        expect(
          find.textContaining('1 products added successfully'),
          findsOneWidget,
        );
        final json = uploaded('Old $where');
        expect(json['description'], isNull);
        expect(json['quantity'], 5);
        expect(json['discount'], 10);
      });

      testWidgets('a long description takes two lines at most', (
        tester,
      ) async {
        await choose(
          tester,
          file(full, [
            {
              'name': 'Long $where',
              'quantity': 'abc',
              'description': 'Very long text. ' * 500,
            },
          ]),
          size,
        );
        // Listed for its error, with the description above it.
        expect(find.text('quantity must be a number.'), findsOneWidget);
        final text = tester.widget<Text>(find.textContaining('Description: '));
        expect(text.maxLines, 2);
        expect(text.overflow, TextOverflow.ellipsis);
        expect(tester.takeException(), isNull);
      });
    });
  }
}
