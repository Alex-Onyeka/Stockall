import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/classes/temp_rooms/room_form_logic.dart';
import 'package:stockall/classes/temp_rooms/room_price_class.dart';

RoomPriceClass price(String uuid, int unit, double value, {String? name}) {
  return RoomPriceClass(
    uuid: uuid,
    roomUuid: 'room-1',
    unit: unit,
    name: name,
    priceValue: value,
    createdAt: DateTime(2026),
  );
}

void main() {
  group('price list', () {
    test('a unit has one price: adding the same unit replaces it', () {
      var prices = upsertRoomPrice([], price('d1', RoomPriceUnit.daily, 10000));
      prices = upsertRoomPrice(prices, price('d2', RoomPriceUnit.daily, 12000));
      expect(prices.map((p) => p.uuid), ['d2']);
      expect(prices.single.priceValue, 12000);
    });

    test('editing an entry keeps one copy of it', () {
      var prices = [price('d1', RoomPriceUnit.daily, 10000)];
      prices = upsertRoomPrice(
        prices,
        price('d1', RoomPriceUnit.daily, 11000),
      );
      expect(prices.single.priceValue, 11000);
    });

    test('editing an entry to another unit moves it', () {
      var prices = [
        price('d1', RoomPriceUnit.daily, 10000),
        price('w1', RoomPriceUnit.weekly, 65000),
      ];
      prices = upsertRoomPrice(
        prices,
        price('d1', RoomPriceUnit.weekly, 60000),
      );
      expect(prices.map((p) => p.uuid), ['d1']);
      expect(prices.single.unit, RoomPriceUnit.weekly);
    });

    test('several custom prices can exist', () {
      var prices = upsertRoomPrice(
        [],
        price('c1', RoomPriceUnit.custom, 50000, name: 'Weekend promo'),
      );
      prices = upsertRoomPrice(
        prices,
        price('c2', RoomPriceUnit.custom, 40000, name: 'Corporate'),
      );
      expect(prices.map((p) => p.uuid), ['c1', 'c2']);
    });

    test('order: units small to large, then custom prices', () {
      final prices = sortRoomPrices([
        price('c1', RoomPriceUnit.custom, 1, name: 'Promo'),
        price('m', RoomPriceUnit.monthly, 1),
        price('h', RoomPriceUnit.hourly, 1),
        price('w', RoomPriceUnit.weekly, 1),
        price('d', RoomPriceUnit.daily, 1),
      ]);
      expect(prices.map((p) => p.uuid), ['h', 'd', 'w', 'm', 'c1']);
    });

    test('remove', () {
      final prices = removeRoomPrice([
        price('d', RoomPriceUnit.daily, 1),
        price('w', RoomPriceUnit.weekly, 1),
      ], 'd');
      expect(prices.map((p) => p.uuid), ['w']);
    });

    test('units without a price, smallest first', () {
      expect(
        unitsWithoutPrice([
          price('d', RoomPriceUnit.daily, 1),
          price('c', RoomPriceUnit.custom, 1, name: 'Promo'),
        ]),
        [RoomPriceUnit.hourly, RoomPriceUnit.weekly, RoomPriceUnit.monthly],
      );
    });
  });

  group('validation', () {
    test('a custom price needs a name', () {
      expect(
        validateRoomPrice(
          unit: RoomPriceUnit.custom,
          name: ' ',
          amountText: '5000',
        ),
        'Enter a name for the custom price (e.g. Weekend promo).',
      );
      expect(
        validateRoomPrice(
          unit: RoomPriceUnit.custom,
          name: 'Promo',
          amountText: '5000',
        ),
        isNull,
      );
    });

    test('a unit price needs no name', () {
      expect(
        validateRoomPrice(
          unit: RoomPriceUnit.daily,
          name: '',
          amountText: '10,000',
        ),
        isNull,
      );
    });

    test('price must be above zero', () {
      for (final text in ['', '0', '-5', 'abc']) {
        expect(
          validateRoomPrice(
            unit: RoomPriceUnit.daily,
            name: '',
            amountText: text,
          ),
          'Enter a price above zero.',
          reason: text,
        );
      }
    });

    test('room name is required', () {
      expect(
        validateRoomForm(name: '  ', discountText: ''),
        'Room name cannot be empty. Please enter a name and try again.',
      );
      expect(validateRoomForm(name: 'Room 101', discountText: ''), isNull);
    });

    test('discount is optional and between 0 and 100', () {
      expect(validateRoomForm(name: 'R', discountText: '10'), isNull);
      expect(validateRoomForm(name: 'R', discountText: '0'), isNull);
      expect(validateRoomForm(name: 'R', discountText: '100'), isNull);
      for (final text in ['101', '-1', 'x']) {
        expect(
          validateRoomForm(name: 'R', discountText: text),
          'Discount must be a percentage between 0 and 100.',
          reason: text,
        );
      }
    });

    test('amounts with thousands separators', () {
      expect(parseRoomAmount('65,000'), 65000);
      expect(parseRoomAmount(' 10.5 '), 10.5);
      expect(parseRoomAmount(''), isNull);
      expect(parseRoomAmount('ten'), isNull);
    });
  });

  group('add multiple rooms', () {
    RoomBatchEntry entry(String name, {bool hasPrices = false}) =>
        RoomBatchEntry(name: name, hasPrices: hasPrices);

    String? check(List<RoomBatchEntry> entries, [List<String>? existing]) =>
        validateRoomBatch(entries: entries, existingNames: existing ?? []);

    test('valid batch', () {
      expect(check([entry('101'), entry('102', hasPrices: true)]), isNull);
    });

    test('blank cards are skipped, but at least one room is needed', () {
      expect(check([entry('101'), entry('  '), entry('')]), isNull);
      expect(check([entry(''), entry(' ')]), contains('at least one room'));
      expect(check([]), contains('at least one room'));
    });

    test('a card with prices needs a name, numbered as on screen', () {
      final error = check([
        entry('101'),
        entry(''),
        entry(' ', hasPrices: true),
      ]);
      expect(error, contains('Room 3 has no name'));
    });

    test('duplicates within the batch: trimmed, case ignored', () {
      expect(
        check([entry('Suite A'), entry('102'), entry(' suite a ')]),
        contains('Rooms 1 and 3 are both named "Suite A"'),
      );
      expect(
        check([entry('x'), entry('X'), entry('y'), entry('x ')]),
        contains('Rooms 1, 2 and 4 are all named "x"'),
      );
    });

    test('blank cards never count as duplicates', () {
      expect(check([entry(''), entry('101'), entry('')]), isNull);
    });

    test('names already used by existing rooms', () {
      expect(
        check([entry('101'), entry(' room 7 ')], ['Room 7', 'Room 8']),
        contains('Room 2: a room named "room 7" already exists'),
      );
      expect(check([entry('101')], ['Room 7']), isNull);
    });

    test('isBlank: an empty name and no prices', () {
      expect(entry('').isBlank, isTrue);
      expect(entry('  ').isBlank, isTrue);
      expect(entry('', hasPrices: true).isBlank, isFalse);
      expect(entry('101').isBlank, isFalse);
    });
  });
}
