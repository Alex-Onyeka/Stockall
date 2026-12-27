import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/classes/temp_storage_records/storage_record.dart';

void main() {
  group('StorageRecord model', () {
    test('serializes and deserializes items and metadata accurately', () {
      final createdAt = DateTime(2026, 12, 27, 14, 30);
      final record = StorageRecord(
        uuid: 'abcdef12-3456-7890-abcd-ef1234567890',
        shopId: 42,
        recordType: StorageRecordType.stockOut,
        items: [
          StorageRecordItem(
            storageProductUuid: 'sp-1',
            storageProductName: 'Bottled Water',
            quantity: 5,
            actualQuantity: 60,
            unitName: 'Pack',
            primaryUnit: 'Bottle',
            unitUuid: 'u-pack',
            oldQuantity: 100,
            newQuantity: 40,
            destinationProductUuid: 'p-1',
            destinationProductName: 'Water (Bar)',
            destinationOldQuantity: 10,
            destinationNewQuantity: 70,
            destinationUnit: 'Pack',
            destinationDepartmentUuid: 'dept-bar',
            destinationDepartmentName: 'Bar',
          ),
          StorageRecordItem(
            storageProductUuid: 'sp-2',
            storageProductName: 'Napkins',
            quantity: 2,
            actualQuantity: 2,
            unitName: 'Box',
            primaryUnit: 'Box',
            oldQuantity: 10,
            newQuantity: 8,
          ),
        ],
        createdAt: createdAt,
        staffId: 'staff-1',
        staffName: 'John Storekeeper',
        collectorUuid: 'sub-1',
        collectorName: 'Jane Waiter',
        isCollectorSubStaff: true,
        departmentUuid: 'dept-bar',
        departmentName: 'Bar',
        comment: 'Weekend restock',
        sessionUuid: 'sess-1',
      );

      expect(record.shortRef, 'ABCDEF');
      expect(record.totalQuantity, 7.0);
      expect(StorageRecordType.label(record.recordType), 'Stock-Out');
      expect(StorageRecordType.verb(record.recordType), 'Issued');

      final json = record.toJson();
      final decoded = StorageRecord.fromJson(json);

      expect(decoded.uuid, record.uuid);
      expect(decoded.shopId, 42);
      expect(decoded.recordType, StorageRecordType.stockOut);
      expect(decoded.staffName, 'John Storekeeper');
      expect(decoded.collectorName, 'Jane Waiter');
      expect(decoded.isCollectorSubStaff, true);
      expect(decoded.departmentName, 'Bar');
      expect(decoded.comment, 'Weekend restock');
      expect(decoded.items.length, 2);
      expect(decoded.items[0].storageProductName, 'Bottled Water');
      expect(decoded.items[0].destinationProductName, 'Water (Bar)');
      expect(decoded.items[0].oldQuantity, 100);
      expect(decoded.items[0].newQuantity, 40);
      expect(decoded.items[1].storageProductName, 'Napkins');
    });

    test('labels and verbs cover Stock-Out, Stock-In, and Return', () {
      expect(StorageRecordType.label(StorageRecordType.stockOut), 'Stock-Out');
      expect(StorageRecordType.label(StorageRecordType.stockIn), 'Stock-In');
      expect(StorageRecordType.label(StorageRecordType.returnItem), 'Return');

      expect(StorageRecordType.verb(StorageRecordType.stockOut), 'Issued');
      expect(StorageRecordType.verb(StorageRecordType.stockIn), 'Restocked');
      expect(StorageRecordType.verb(StorageRecordType.returnItem), 'Returned');
    });
  });
}
