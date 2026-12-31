// Create Storage Record: the linked sales items shown as quick
// choices for the destination.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/classes/temp_product_class/temp_product_class.dart';
import 'package:stockall/components/alert_dialogues/dialog_template.dart';
import 'package:stockall/pages/products/storage_page/storage_records/components/linked_sales_items_chips.dart';
import 'package:stockall/providers/theme_provider.dart';

TempProductClass salesItem(
  String uuid, {
  String? name,
  String? department,
}) {
  return TempProductClass(
    uuid: uuid,
    name: name ?? 'Item $uuid',
    shopId: 1,
    unit: 'Unit',
    isRefundable: false,
    costPrice: 0,
    setCustomPrice: false,
    departmentName: department,
    departmentUuid: department,
    isManaged: true,
    groupUnit: null,
    qttyPerGroup: null,
    wholeSalePrice: null,
    storageUuid: 'storage-1',
    categories: [],
    useGroupUnit: false,
    unitsList: [],
    pricesList: [],
    quantity: 0,
    quantityType: 1,
    widthDimension: null,
    heightDimension: null,
    manageSalesWastage: false,
  );
}

/// Holds the selection, as the item entry step does.
class _Host extends StatefulWidget {
  final List<TempProductClass> items;
  const _Host(this.items);

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  TempProductClass? selected;

  @override
  Widget build(BuildContext context) {
    return LinkedSalesItemsChips(
      items: widget.items,
      selectedUuid: selected?.uuid,
      onSelected: (item) => setState(() => selected = item),
      theme: ThemeProvider(),
    );
  }
}

Future<void> _pump(
  WidgetTester tester,
  List<TempProductClass> items,
) {
  return tester.pumpWidget(
    MaterialApp(home: Scaffold(body: _Host(items))),
  );
}

String? _selectedUuid(WidgetTester tester) =>
    tester.state<_HostState>(find.byType(_Host)).selected?.uuid;

void main() {
  testWidgets('tap selects, another tap clears', (tester) async {
    await _pump(tester, [
      salesItem('a', department: 'Bar'),
      salesItem('b'),
    ]);
    expect(find.text('Linked Sales Items:'), findsOneWidget);
    expect(_selectedUuid(tester), isNull);

    await tester.tap(find.text('Item a · Bar'));
    await tester.pumpAndSettle();
    expect(_selectedUuid(tester), 'a');
    expect(
      tester
          .widget<ChoiceChip>(
            find.widgetWithText(ChoiceChip, 'Item a · Bar'),
          )
          .selected,
      isTrue,
    );

    await tester.tap(find.text('Item b'));
    await tester.pumpAndSettle();
    expect(_selectedUuid(tester), 'b');

    await tester.tap(find.text('Item b'));
    await tester.pumpAndSettle();
    expect(_selectedUuid(tester), isNull);
  });

  testWidgets('shows nothing without linked items', (tester) async {
    await _pump(tester, []);

    expect(find.text('Linked Sales Items:'), findsNothing);
    expect(find.byType(ChoiceChip), findsNothing);
  });

  testWidgets('shows six, then the rest', (tester) async {
    await _pump(tester, [for (var i = 1; i <= 8; i++) salesItem('$i')]);
    expect(find.byType(ChoiceChip), findsNWidgets(6));

    await tester.tap(find.text('+2 more'));
    await tester.pumpAndSettle();

    expect(find.byType(ChoiceChip), findsNWidgets(8));
    expect(find.byType(ActionChip), findsNothing);
  });

  testWidgets('fits a narrow phone dialog with the keyboard open', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    tester.view.viewInsets = const FakeViewPadding(bottom: 280);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DialogTemplate(
            theme: ThemeProvider(),
            title: 'Storage Item',
            message: 'In stock: 10',
            action: () {},
            widget: SingleChildScrollView(
              child: _Host([
                for (var i = 1; i <= 6; i++)
                  salesItem(
                    '$i',
                    name: 'A very long sales item name number $i',
                    department: 'Main Kitchen',
                  ),
              ]),
            ),
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    expect(find.byType(ChoiceChip), findsNWidgets(6));
  });
}
