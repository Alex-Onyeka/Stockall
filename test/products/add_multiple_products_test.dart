import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/pages/products/add_product_one/add_product.dart';
import 'package:stockall/pages/products/add_product_one/platforms/components/product_draft.dart';

void main() {
  group('validateProductBatch', () {
    test('rejects when all entries are blank', () {
      final error = validateProductBatch(
        entries: const [
          ProductBatchEntry(name: ''),
          ProductBatchEntry(name: '   '),
        ],
      );
      expect(error, isNotNull);
      expect(error, contains('Add at least one item'));
    });

    test('rejects filled entry missing a name', () {
      final error = validateProductBatch(
        entries: const [
          ProductBatchEntry(name: 'Soap', sellingText: '500'),
          ProductBatchEntry(name: '  ', sellingText: '1000'),
        ],
      );
      expect(error, isNotNull);
      expect(error, contains('Item 2 has no name'));
    });

    test('rejects duplicate names within the batch (case-insensitive)', () {
      final error = validateProductBatch(
        entries: const [
          ProductBatchEntry(name: 'Milk'),
          ProductBatchEntry(name: 'Bread'),
          ProductBatchEntry(name: '  milk  '),
        ],
      );
      expect(error, isNotNull);
      expect(error, contains('Items 1 and 3'));
    });

    test('rejects negative or non-numeric quantity', () {
      final error = validateProductBatch(
        entries: const [
          ProductBatchEntry(name: 'Sugar', quantityText: '-5'),
        ],
      );
      expect(error, isNotNull);
      expect(error, contains('Item 1 has an invalid quantity'));
    });

    test('accepts valid batch and skips blank cards', () {
      final error = validateProductBatch(
        entries: const [
          ProductBatchEntry(
            name: 'Milk',
            costText: '800',
            sellingText: '1,200',
            quantityText: '20',
          ),
          ProductBatchEntry(name: ''),
          ProductBatchEntry(name: 'Bread', sellingText: '1500'),
        ],
      );
      expect(error, isNull);
    });
  });

  group('findDuplicateExistingProductNames', () {
    test('finds case-insensitive matches against existing inventory', () {
      final duplicates = findDuplicateExistingProductNames(
        entries: const [
          ProductBatchEntry(name: 'Coke'),
          ProductBatchEntry(name: 'fanta'),
          ProductBatchEntry(name: ''),
        ],
        existingNames: const ['Fanta', 'Sprite'],
      );
      expect(duplicates, ['fanta']);
    });
  });

  group('splitFailedProductDrafts', () {
    test('keeps only failed drafts and drops succeeded and blank ones', () {
      final d1 = ProductDraft()..nameController.text = 'A';
      final d2 = ProductDraft()..nameController.text = 'B';
      final d3 = ProductDraft();

      final split = splitFailedProductDrafts([d1, d2, d3], [d2.uuid]);
      expect(split.keep, [d2]);
      expect(split.drop, [d1, d3]);

      d1.dispose();
      d2.dispose();
      d3.dispose();
    });
  });

  test('AddProduct widget can be constructed', () {
    const widget = AddProduct();
    expect(widget.product, isNull);
  });
}
