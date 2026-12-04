import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_rooms/room_form_logic.dart';
import 'package:stockall/classes/temp_rooms/room_price_class.dart';
import 'package:stockall/constants/calculations.dart';

// One card of Add Room's "Add Multiple" mode. Kept outside the card
// widget so the list can build cards lazily: a card scrolled away and
// back keeps what was typed.
class RoomDraft {
  // Also the new room's uuid (its prices point at it).
  final String uuid = uuidGen();
  final TextEditingController nameController = TextEditingController();
  final FocusNode nameFocus = FocusNode();
  List<RoomPriceClass> prices = [];
  bool manageAvailability = true;
  bool setCustomPrice = false;
  bool isExpanded = true;

  RoomBatchEntry toEntry() => RoomBatchEntry(
    name: nameController.text,
    hasPrices: prices.isNotEmpty,
  );

  // A name or a price. The checkboxes alone don't count.
  bool get hasContent => !toEntry().isBlank;

  void dispose() {
    nameController.dispose();
    nameFocus.dispose();
  }
}
