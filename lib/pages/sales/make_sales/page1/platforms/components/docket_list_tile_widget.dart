import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:stockall/classes/temp_cart_items/temp_cart_item.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/providers/theme_provider.dart';

class DocketListTileWidget extends StatefulWidget {
  const DocketListTileWidget({
    super.key,
    required this.list,
    required this.theme,
    required this.item,
    this.selectAllVersion = 0,
    this.onSelectionChanged,
  });

  final List<TempCartItem> list;
  final ThemeProvider theme;
  final TempCartItem item;
  final int selectAllVersion;
  final VoidCallback? onSelectionChanged;

  @override
  State<DocketListTileWidget> createState() =>
      _DocketListTileWidgetState();
}

class _DocketListTileWidgetState
    extends State<DocketListTileWidget> {
  late TempCartItem newItem;
  final TextEditingController controller =
      TextEditingController();

  int _findSelectedIndex() {
    return widget.list.indexWhere(
      (e) =>
          e.uuid == widget.item.uuid &&
          e.itemUuid == widget.item.itemUuid,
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
      (e) =>
          e.uuid == widget.item.uuid &&
          e.itemUuid == widget.item.itemUuid,
    );
  }

  String _formatQty(double q) {
    return q == q.roundToDouble()
        ? q.toInt().toString()
        : formatLargeNumberDouble(q);
  }

  @override
  void initState() {
    super.initState();
    newItem = widget.item.copyWith();
    controller.text = _formatQty(widget.item.quantity);
  }

  @override
  void didUpdateWidget(
    covariant DocketListTileWidget oldWidget,
  ) {
    super.didUpdateWidget(oldWidget);
    if (widget.selectAllVersion !=
        oldWidget.selectAllVersion) {
      newItem = widget.item.copyWith();
      controller.text = _formatQty(widget.item.quantity);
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
    final prColor = widget.theme.lightModeColor.prColor300;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      decoration: BoxDecoration(
        color:
            selected
                ? prColor.withValues(alpha: 0.06)
                : Colors.grey.shade50,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color:
              selected
                  ? prColor.withValues(alpha: 0.45)
                  : Colors.grey.shade200,
          width: selected ? 1.2 : 1,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          mouseCursor: SystemMouseCursors.click,
          borderRadius: BorderRadius.circular(10),
          onTap: () {
            setState(() {
              if (selected) {
                _removeSelectedItem();
              } else {
                if (newItem.quantity <= 0) {
                  newItem.quantity = widget.item.quantity;
                  controller.text = _formatQty(
                    newItem.quantity,
                  );
                }
                _syncSelectedItem();
              }
            });
            widget.onSelectionChanged?.call();
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(
              vertical: 10.0,
              horizontal: 12,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              spacing: 10,
              children: [
                Icon(
                  selected
                      ? Icons.check_circle_rounded
                      : Icons
                          .radio_button_unchecked_rounded,
                  size: 20,
                  color:
                      selected
                          ? prColor
                          : Colors.grey.shade400,
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment:
                        CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    spacing: 2,
                    children: [
                      Text(
                        newItem.getItem()?.name ?? 'Name',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize:
                              widget
                                  .theme
                                  .mobileTexts
                                  .b3
                                  .fontSize,
                          fontWeight: FontWeight.bold,
                          color: Colors.grey.shade900,
                        ),
                      ),
                      Text(
                        'In cart: ${_formatQty(widget.item.quantity)}',
                        style: TextStyle(
                          fontSize:
                              widget
                                  .theme
                                  .mobileTexts
                                  .b4
                                  .fontSize,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: Colors.grey.shade200,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 4,
                    children: [
                      InkWell(
                        mouseCursor:
                            SystemMouseCursors.click,
                        borderRadius: BorderRadius.circular(
                          6,
                        ),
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
                            controller.text = _formatQty(
                              newItem.quantity,
                            );
                          });
                          widget.onSelectionChanged?.call();
                        },
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: Colors.grey.shade100,
                            borderRadius:
                                BorderRadius.circular(6),
                          ),
                          child: Icon(
                            Icons.remove_rounded,
                            size: 14,
                            color: Colors.grey.shade700,
                          ),
                        ),
                      ),
                      SizedBox(
                        // height: 34,
                        width: 68,
                        child: TextField(
                          controller: controller,
                          textAlign: TextAlign.center,
                          keyboardType:
                              const TextInputType.numberWithOptions(
                                decimal: true,
                              ),
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(
                              RegExp(r'^\d*\.?\d*'),
                            ),
                          ],
                          style: TextStyle(
                            fontSize:
                                widget
                                    .theme
                                    .mobileTexts
                                    .b3
                                    .fontSize,
                            fontWeight: FontWeight.bold,
                            color: Colors.grey.shade900,
                          ),
                          decoration: InputDecoration(
                            hintText: '0',
                            isDense: true,
                            contentPadding:
                                const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 8,
                                ),
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder:
                                OutlineInputBorder(
                                  borderRadius:
                                      BorderRadius.circular(
                                        6,
                                      ),
                                  borderSide: BorderSide(
                                    color: prColor,
                                    width: 1,
                                  ),
                                ),
                          ),
                          onChanged: (value) {
                            final parsed =
                                double.tryParse(
                                  value.replaceAll(',', ''),
                                ) ??
                                0;
                            setState(() {
                              if (parsed <= 0) {
                                newItem.quantity = 0;
                                _removeSelectedItem();
                              } else if (widget
                                      .item
                                      .quantity >
                                  parsed) {
                                newItem.quantity = parsed;
                                _syncSelectedItem();
                              } else {
                                newItem.quantity =
                                    widget.item.quantity;
                                controller
                                    .text = _formatQty(
                                  newItem.quantity,
                                );
                                controller.selection =
                                    TextSelection.fromPosition(
                                      TextPosition(
                                        offset:
                                            controller
                                                .text
                                                .length,
                                      ),
                                    );
                                _syncSelectedItem();
                              }
                            });
                            widget.onSelectionChanged
                                ?.call();
                          },
                        ),
                      ),
                      InkWell(
                        mouseCursor:
                            SystemMouseCursors.click,
                        borderRadius: BorderRadius.circular(
                          6,
                        ),
                        onTap: () {
                          setState(() {
                            if (widget.item.quantity >
                                newItem.quantity) {
                              newItem.quantity++;
                              _syncSelectedItem();
                              controller.text = _formatQty(
                                newItem.quantity,
                              );
                            }
                          });
                          widget.onSelectionChanged?.call();
                        },
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: Colors.grey.shade100,
                            borderRadius:
                                BorderRadius.circular(6),
                          ),
                          child: Icon(
                            Icons.add_rounded,
                            size: 14,
                            color: Colors.grey.shade700,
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
      ),
    );
  }
}
