import 'package:hive/hive.dart';
import 'package:stockall/classes/document_templates/document_template.dart';

part 'updated_document_template.g.dart';

// A template saved on this device and not yet sent to Supabase. Sync
// upserts it, so it covers both a first save and later changes;
// templates are never deleted.
@HiveType(typeId: 190)
class UpdatedDocumentTemplate extends HiveObject {
  @HiveField(0)
  final DocumentTemplate template;

  UpdatedDocumentTemplate({required this.template});
}
