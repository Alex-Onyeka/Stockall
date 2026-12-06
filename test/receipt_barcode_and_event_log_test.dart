import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/constants/calculations.dart' show uuidGen;
import 'package:stockall/constants/generate_barcode.dart'
    show returnOnlyDigits, calculateEan13Checksum;
import 'package:stockall/providers/events_log_provider.dart';

/// 13 digits whose last digit is the EAN-13 checksum of the first 12.
void expectValidEan13(String code) {
  expect(code, matches(RegExp(r'^[0-9]{13}$')));
  expect(
    int.parse(code[12]),
    calculateEan13Checksum(code.substring(0, 12)),
  );
}

void main() {
  group('returnOnlyDigits', () {
    test('12+ digits: first 12 digits plus checksum, as before', () {
      const uuid = '1a2b3c4d-5e6f-4789-9012-abcdef345678';
      final code = returnOnlyDigits(uuid);
      expect(code.substring(0, 12), '123456478990');
      expectValidEan13(code);
    });

    test('11 digits: padded from the first other char', () {
      // 11 digits; 'a' (code unit 97) pads with 7.
      const uuid = 'ab12cd34ef56gh78ij90k1';
      final code = returnOnlyDigits(uuid);
      expect(code, '1234567890173');
      expectValidEan13(code);
    });

    for (final uuid in [
      'abcdefab-cdef-abcd-abcd-abcdefabcdef', // 0 digits
      'abcdefab-cdef-4bcd-abcd-abcdefabcdef', // 1 digit
      'a1b2c3d4-e5f6-4a7b-8c9d-eeeeeeeeeeee', // 10 digits
      'p-abcdefghijk1', // 1 digit, short
    ]) {
      test('few digits never throws and is stable: $uuid', () {
        final code = returnOnlyDigits(uuid);
        expectValidEan13(code);
        expect(returnOnlyDigits(uuid), code);
      });
    }

    test('random uuids always give a valid code', () {
      for (var i = 0; i < 20000; i++) {
        expectValidEan13(returnOnlyDigits(uuidGen()));
      }
    });
  });

  group('EventsLogProvider.itemsTitle', () {
    test('no items does not throw', () {
      expect(EventsLogProvider.itemsTitle([]), 'No items.');
    });

    test('one item', () {
      expect(
        EventsLogProvider.itemsTitle(['Rice']),
        'Rice and (0) others.',
      );
    });

    test('several items: last name and count of the rest', () {
      expect(
        EventsLogProvider.itemsTitle(['Rice', 'Beans', 'Oil']),
        'Oil and (2) others.',
      );
    });
  });
}
