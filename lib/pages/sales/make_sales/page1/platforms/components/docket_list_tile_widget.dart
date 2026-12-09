import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_cart_items/temp_cart_item.dart';
import 'package:stockall/components/text_fields/edit_cart_text_field.dart';
import 'package:stockall/main.dart';
import 'package:stockall/providers/theme_provider.dart';

class DocketListTileWidget extends StatefulWidget {
  const DocketListTileWidget({
    super.key,
    required this.list,
    required this.theme,
    required this.item,
    this.selectAllVersion = 0,
  });

  final List<TempCartItem> list;
  final ThemeProvider theme;
  final TempCartItem item;
  final int selectAllVersion;

  @override
  State<DocketListTileWidget> createState() => _DocketListTileWidgetState();
}

class _DocketListTileWidgetState extends State<DocketListTileWidget> {
  late TempCartItem newItem;
  final TextEditingController controller = TextEditingController();

  int _findSelectedIndex() {
    return widget.list.indexWhere(
      (e) => e.uuid == widget.item.uuid && e.itemUuid == widget.item.itemUuid,
    );
  }

  bool get _isSelected => _findSelectedIndex() != -1;

  void _syncSelectedItem() {
    final idx = _findSelectedIndex();
    if (idx != -1) {
      widget.list[idx] = newItem;
    } else {
      widget.list.add(newItem);
    }
  }

  void _removeSelectedItem() {
    widget.list.removeWhere(
      (e) => e.uuid == widget.item.uuid && e.itemUuid == widget.item.itemUuid,
    );
  }

  @override
  void initState() {
    super.initState();
    newItem = widget.item.copyWith();
    controller.text = widget.item.quantity.toString();
  }

  @override
  void didUpdateWidget(covariant DocketListTileWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selectAllVersion != oldWidget.selectAllVersion) {
      newItem = widget.item.copyWith();
      controller.text = widget.item.quantity.toString();
      if (_isSelected) {
        _syncSelectedItem();
      }
    }
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final selected = _isSelected;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        mouseCursor: SystemMouseCursors.click,
        onTap: () {
          setState(() {
            if (selected) {
              _removeSelectedItem();
            } else {
              if (newItem.quantity <= 0) {
                newItem.quantity = widget.item.quantity;
                controller.text = newItem.quantity.toString();
              }
              _syncSelectedItem();
            }
          });
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 7.0, horizontal: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  style: TextStyle(
                    fontSize: widget.theme.mobileTexts.b3.fontSize,
                    fontWeight: FontWeight.bold,
                  ),
                  newItem.getItem()?.name ?? 'Name',
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: 6,
                children: [
                  Ink(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(3),
                      color: Colors.grey.shade200,
                    ),
                    child: InkWell(
                      mouseCursor: SystemMouseCursors.click,
                      borderRadius: BorderRadius.circular(3),
                      onTap: () {
                        setState(() {
                          if (newItem.quantity > 0) {
                            newItem.quantity--;
                          }
                          if (newItem.quantity <= 0) {
                            newItem.quantity = 0;
                            _removeSelectedItem();
                          } else {
                            _syncSelectedItem();
                          }
                          controller.text = newItem.quantity.toString();
                        });
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          vertical: 7.0,
                          horizontal: 8,
                        ),
                        child: const Icon(
                          size: 14,
                          Icons.arrow_back_ios_new_rounded,
                        ),
                      ),
                    ),
                  ),
                  SizedBox(
                    height: 40,
                    width: 100,
                    child: EditCartTextField(
                      title: '',
                      hint: '0',
                      showTitle: false,
                      onChanged: (value) {
                        final parsed =
                            double.tryParse(value.replaceAll(',', '')) ?? 0;
                        setState(() {
                          if (parsed <= 0) {
                            newItem.quantity = 0;
                            _removeSelectedItem();
                          } else if (widget.item.quantity > parsed) {
                            newItem.quantity = parsed;
                            _syncSelectedItem();
                          } else {
                            newItem.quantity = widget.item.quantity;
                            controller.text = newItem.quantity.toString();
                            _syncSelectedItem();
                          }
                        });
                      },
                      controller: controller,
                      theme: returnTheme(context),
                    ),
                  ),
                  Ink(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(3),
                      color: Colors.grey.shade200,
                    ),
                    child: InkWell(
                      mouseCursor: SystemMouseCursors.click,
                      borderRadius: BorderRadius.circular(3),
                      onTap: () {
                        setState(() {
                          if (widget.item.quantity > newItem.quantity) {
                            newItem.quantity++;
                            _syncSelectedItem();
                            controller.text = newItem.quantity.toString();
                          }
                        });
                      },
                      child: const Padding(
                        padding: EdgeInsets.symmetric(
                          vertical: 7.0,
                          horizontal: 8,
                        ),
                        child: Icon(
                          size: 14,
                          Icons.arrow_forward_ios_rounded,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              Expanded(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.grey),
                      ),
                      child: Container(
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color:
                              selected
                                  ? widget.theme.lightModeColor.prColor250
                                  : Colors.transparent,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
