import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_product_class/group_product/group_product_logic.dart';
import 'package:stockall/classes/temp_product_class/temp_product_class.dart';
import 'package:stockall/components/text_fields/general_textfield.dart';
import 'package:stockall/main.dart';

// The items that can be offered for a Group Product: the items
// visible in the current department, without groups and without
// the group being edited. 2D items stay in the list but cannot
// be picked (see canBeGroupProductItem).
List<TempProductClass> groupProductPickerItems({
  required Iterable<TempProductClass> products,
  required String? groupUuid,
  required String search,
}) {
  final text = search.trim().toLowerCase();
  final items =
      products
          .where(
            (product) =>
                product.isGroupProduct != true &&
                product.uuid != null &&
                product.uuid != groupUuid &&
                (text.isEmpty ||
                    product.name.toLowerCase().contains(text) ||
                    product.barcode?.toLowerCase() == text),
          )
          .toList();
  items.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  return items;
}

// Opens the list of items to add to a Group Product. [onPick]
// is called for each item tapped; the sheet stays open so
// several can be added.
void groupProductItemPickerSheet({
  required BuildContext context,
  required String? groupUuid,
  required Set<String> Function() pickedUuids,
  required Function(TempProductClass product) onPick,
}) async {
  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    backgroundColor: Colors.white,
    builder: (BuildContext context) {
      return DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.9,
        maxChildSize: 0.9,
        minChildSize: 0.3,
        builder: (context, scrollController) {
          return GroupProductItemPicker(
            groupUuid: groupUuid,
            pickedUuids: pickedUuids,
            onPick: onPick,
            scrollController: scrollController,
          );
        },
      );
    },
  );
}

class GroupProductItemPicker extends StatefulWidget {
  final String? groupUuid;
  final Set<String> Function() pickedUuids;
  final Function(TempProductClass product) onPick;
  final ScrollController scrollController;

  const GroupProductItemPicker({
    super.key,
    required this.groupUuid,
    required this.pickedUuids,
    required this.onPick,
    required this.scrollController,
  });

  @override
  State<GroupProductItemPicker> createState() => _GroupProductItemPickerState();
}

class _GroupProductItemPickerState extends State<GroupProductItemPicker> {
  final searchController = TextEditingController();

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final groupUuid = widget.groupUuid;
    final pickedUuids = widget.pickedUuids;
    final onPick = widget.onPick;
    final scrollController = widget.scrollController;
    void setSheetState(void Function() change) {
      setState(change);
    }

    final theme = returnTheme(context);
    final items = groupProductPickerItems(
      products: returnData().productList(),
      groupUuid: groupUuid,
      search: searchController.text,
    );
    final picked = pickedUuids();
    return Container(
      padding: const EdgeInsets.fromLTRB(30, 15, 30, 20),
      child: Material(
        color: Colors.white,
        child: Column(
          children: [
            Center(
              child: Container(
                height: 4,
                width: 80,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(5),
                  color: Colors.grey.shade400,
                ),
              ),
            ),
            SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Add Items',
                        style: TextStyle(
                          fontSize: theme.mobileTexts.b1.fontSize,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        'Tap the items that go in one group.',
                        style: TextStyle(
                          fontSize: theme.mobileTexts.b2.fontSize,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  mouseCursor: SystemMouseCursors.click,
                  onPressed: () {
                    Navigator.of(context).pop();
                  },
                  icon: Icon(picked.isEmpty ? Icons.clear : Icons.check),
                ),
              ],
            ),
            SizedBox(height: 10),
            GeneralTextField(
              theme: theme,
              title: 'Search',
              hint: 'Search Item Name',
              lines: 1,
              controller: searchController,
              onChanged: (value) {
                setSheetState(() {});
              },
            ),
            SizedBox(height: 10),
            Expanded(
              child:
                  items.isEmpty
                      ? Center(
                        child: Text(
                          searchController.text.trim().isEmpty
                              ? 'There are no items to add yet. Create the items first, then put them in a group.'
                              : 'No item matches "${searchController.text.trim()}".',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: theme.mobileTexts.b2.fontSize,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      )
                      : ListView.builder(
                        controller: scrollController,
                        itemCount: items.length,
                        itemBuilder: (context, index) {
                          final product = items[index];
                          final isPicked = picked.contains(product.uuid);
                          final canPick = canBeGroupProductItem(product);
                          return ListTile(
                            key: ValueKey('group-picker-${product.uuid}'),
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            enabled: canPick && !isPicked,
                            mouseCursor: SystemMouseCursors.click,
                            title: Text(
                              product.name,
                              style: TextStyle(
                                fontSize: theme.mobileTexts.b2.fontSize,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            subtitle: Text(
                              !canPick
                                  ? 'Items sold by size (2D) cannot be added to a group yet.'
                                  : product.isManaged
                                  ? 'Stock is taken when the group is sold'
                                  : 'Stock not managed: adds to cost only',
                              style: TextStyle(
                                fontSize: theme.mobileTexts.b4.fontSize,
                              ),
                            ),
                            trailing: Icon(
                              isPicked
                                  ? Icons.check_circle
                                  : Icons.add_circle_outline,
                              color:
                                  isPicked
                                      ? theme.lightModeColor.prColor300
                                      : null,
                            ),
                            onTap: () {
                              onPick(product);
                              setSheetState(() {});
                            },
                          );
                        },
                      ),
            ),
          ],
        ),
      ),
    );
  }
}
