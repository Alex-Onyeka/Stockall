import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';

// Rules for pulling receipts from the server while some created receipts
// are still queued. Pure functions, tested in
// test/receipt_queue_rules_test.dart.

// Receipts are normally pulled only when nothing is waiting to upload.
// Receipts the server rejected with a CHECK constraint (23514) may wait
// for a long time (until the database is fixed), so they alone don't
// block the pull; anything else queued still does.
bool canPullReceipts({
  required Iterable<String?> queuedCreatedUuids,
  required int queuedUpdatedCount,
  required int queuedDeletedCount,
  required bool isSyncing,
  required Set<String> rejectedUuids,
}) {
  if (isSyncing || queuedUpdatedCount > 0 || queuedDeletedCount > 0) {
    return false;
  }
  return queuedCreatedUuids.every(
    (uuid) => uuid != null && rejectedUuids.contains(uuid),
  );
}

// The receipts to save after a pull. The pull replaces what is on the
// device, so every receipt still waiting to upload is put back: this
// device's copy when it has one, otherwise the queued copy. A server row
// with the same uuid never replaces a queued receipt. Newest first.
// Only [shopId]'s queued receipts: rejected ones of another shop stay
// queued after a store switch, but never show in this shop.
List<TempMainReceipt> keepQueuedReceipts({
  required List<TempMainReceipt> pulled,
  required List<TempMainReceipt> local,
  required List<TempMainReceipt> queued,
  required int shopId,
}) {
  queued = queued.where((r) => r.shopId == shopId).toList();
  final queuedUuids = queued.map((r) => r.uuid).whereType<String>().toSet();
  if (queuedUuids.isEmpty) return pulled;
  final localByUuid = {
    for (final r in local)
      if (r.uuid != null && queuedUuids.contains(r.uuid)) r.uuid!: r,
  };
  final kept = <TempMainReceipt>[
    for (final r in queued)
      if (r.uuid != null) localByUuid[r.uuid] ?? r,
  ];
  final seen = <String>{};
  return [
    ...pulled.where((r) => !queuedUuids.contains(r.uuid)),
    ...kept.where((r) => seen.add(r.uuid!)),
  ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
}

// True when every created receipt still waiting to upload is one the
// server rejected (23514). Such receipts can wait a long time, so they
// alone don't block switching stores; the user is warned instead.
bool onlyRejectedReceiptsQueued({
  required Iterable<String?> queuedCreatedUuids,
  required Set<String> rejectedUuids,
}) {
  final queued = queuedCreatedUuids.toList();
  return queued.isNotEmpty &&
      queued.every((uuid) => uuid != null && rejectedUuids.contains(uuid));
}
