import 'package:stockall/classes/services/service_line_details.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// Loading orders, invoices and receipts by their appointments' dates,
// whenever they were made. The three providers fetch with
// fetchAppointmentDocuments and put the result on the device with
// mergeAppointmentDocuments; the usual loads go by the date a document
// was made.

// Rows from the server, and the uuids of documents on this device that
// the server no longer has.
typedef AppointmentDocuments =
    ({List<Map<String, dynamic>> rows, Set<String> gone});

const int appointmentPageSize = 500;

// The [table] rows of [shopId] with an appointment on the local days
// [from] to [to], both included; no [to] means from then on. [known]
// are the uuids of those already on this device: any the server didn't
// return are fetched by uuid, since one that moved to another day
// isn't deleted.
Future<AppointmentDocuments> fetchAppointmentDocuments({
  required SupabaseClient supabase,
  required String table,
  required int shopId,
  required DateTime from,
  DateTime? to,
  Iterable<String> known = const [],
  int pageSize = appointmentPageSize,
}) async {
  final rows = <Map<String, dynamic>>[];
  final start = DateTime(from.year, from.month, from.day);
  for (var offset = 0; ; offset += pageSize) {
    var query = supabase
        .from(table)
        .select()
        .eq('shop_id', shopId)
        .gte('appointment_to', start.toUtc().toIso8601String());
    if (to != null) {
      final end = DateTime(to.year, to.month, to.day + 1);
      query = query.lt('appointment_from', end.toUtc().toIso8601String());
    }
    final page = await query
        .order('appointment_from', ascending: true)
        .order('uuid', ascending: true)
        .range(offset, offset + pageSize - 1);
    rows.addAll(page);
    if (page.length < pageSize) break;
  }

  final found = {for (final row in rows) row['uuid']};
  final missing = known.where((uuid) => !found.contains(uuid)).toList();
  final gone = {...missing};
  for (final row in await fetchDocumentsBy(
    supabase: supabase,
    table: table,
    shopId: shopId,
    column: 'uuid',
    values: missing,
  )) {
    rows.add(row);
    gone.remove(row['uuid']);
  }
  return (rows: rows, gone: gone);
}

// The [table] rows of [shopId] whose [column] is one of [values].
Future<List<Map<String, dynamic>>> fetchDocumentsBy({
  required SupabaseClient supabase,
  required String table,
  required int shopId,
  required String column,
  required List<String> values,
}) async {
  const chunkSize = 50;
  final rows = <Map<String, dynamic>>[];
  for (var i = 0; i < values.length; i += chunkSize) {
    rows.addAll(
      await supabase
          .from(table)
          .select()
          .eq('shop_id', shopId)
          .inFilter(column, values.skip(i).take(chunkSize).toList()),
    );
  }
  return rows;
}

// Whether a document with these [lines] has an appointment on the
// local days [from] to [to] (from then on without [to]), judged the
// way the server does: by its earliest and latest appointment.
bool hasAppointmentInDays(
  Iterable<ServiceLineDetails> lines, {
  required DateTime from,
  DateTime? to,
}) {
  final starts = [
    for (final line in lines)
      if (line.isAppointment) line.scheduledStart!,
  ];
  if (starts.isEmpty) return false;
  final start = DateTime(from.year, from.month, from.day);
  final end = to == null ? null : DateTime(to.year, to.month, to.day + 1);
  return starts.any((time) => !time.isBefore(start)) &&
      (end == null || starts.any((time) => time.isBefore(end)));
}

// [local] with [fetched] put in and [gone] taken out, newest first. A
// document in [changed] (saved on this device while the server was
// answering) keeps this device's copy. [saved] and [removed] are what
// the device's box has to follow.
({List<T> all, List<T> saved, Set<String> removed})
mergeAppointmentDocuments<T>({
  required List<T> local,
  required List<T> fetched,
  required Set<String> gone,
  required String? Function(T document) uuidOf,
  required DateTime Function(T document) createdAtOf,
  Set<String> changed = const {},
}) {
  final saved = {
    for (final document in fetched)
      if (uuidOf(document) != null && !changed.contains(uuidOf(document)))
        uuidOf(document)!: document,
  };
  final removed = gone.difference(changed);
  return (
    all: [
      ...saved.values,
      for (final document in local)
        if (!saved.containsKey(uuidOf(document)) &&
            !removed.contains(uuidOf(document)))
          document,
    ]..sort((a, b) => createdAtOf(b).compareTo(createdAtOf(a))),
    saved: saved.values.toList(),
    removed: removed,
  );
}
