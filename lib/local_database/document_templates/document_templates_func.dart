import 'package:hive/hive.dart';
import 'package:stockall/classes/document_templates/document_template.dart';
import 'package:stockall/classes/document_templates/unsynced/updated_document_template.dart';
import 'package:stockall/local_database/hive_box_helper.dart';
import 'package:stockall/main.dart';

// The shop's saved document templates and the queue of templates not yet
// sent to Supabase. Both boxes are keyed by DocumentTemplate.keyOf
// (shop, document type, format).
class DocumentTemplatesFunc {
  static final DocumentTemplatesFunc instance =
      DocumentTemplatesFunc._internal();
  factory DocumentTemplatesFunc() => instance;
  DocumentTemplatesFunc._internal();

  Box<DocumentTemplate>? _templatesBox;
  Box<UpdatedDocumentTemplate>? _updatedBox;

  static const String templatesBoxName = 'documentTemplatesBoxStockall';
  static const String updatedBoxName =
      'updatedDocumentTemplatesBoxStockall';

  Future<void> init() async {
    try {
      safeRegisterAdapter(DocumentTemplateAdapter());
      safeRegisterAdapter(UpdatedDocumentTemplateAdapter());

      _templatesBox = await openBoxSafely<DocumentTemplate>(
        templatesBoxName,
      );
      _updatedBox = await openBoxSafely<UpdatedDocumentTemplate>(
        updatedBoxName,
      );
      await mainLocalLog('Document Templates Boxes Initialized');
    } catch (e, s) {
      await mainLocalLog(
        'Error Initializing Document Templates Boxes: $e',
        error: e,
        stackTrace: s,
      );
    }
  }

  List<DocumentTemplate> getTemplates({int? shopId}) {
    if (_templatesBox == null) return [];
    final all = _templatesBox!.values.toList();
    return shopId == null
        ? all
        : all.where((t) => t.shopId == shopId).toList();
  }

  DocumentTemplate? getTemplate(String key) => _templatesBox?.get(key);

  // Replaces one shop's templates with [templates]; other shops' rows
  // stay.
  Future<void> replaceShopTemplates(
    int shopId,
    List<DocumentTemplate> templates,
  ) async {
    if (_templatesBox == null) return;
    final stale = [
      for (final t in _templatesBox!.values)
        if (t.shopId == shopId) t.templateKey,
    ];
    await _templatesBox!.deleteAll(stale);
    for (final template in templates) {
      await _templatesBox!.put(template.templateKey, template);
    }
  }

  Future<void> upsertTemplate(DocumentTemplate template) async {
    if (_templatesBox == null) return;
    await _templatesBox!.put(template.templateKey, template);
  }

  // Unsynced queue
  List<UpdatedDocumentTemplate> getUpdatedQueue() =>
      _updatedBox?.values.toList() ?? [];

  // A copy goes in the queue: a HiveObject can only live in one box.
  Future<void> queueUpdated(DocumentTemplate template) async {
    await _updatedBox?.put(
      template.templateKey,
      UpdatedDocumentTemplate(template: template.copyWith()),
    );
  }

  Future<void> removeUpdated(String key) async {
    await _updatedBox?.delete(key);
  }

  Future<void> clearAllQueues() async {
    await _updatedBox?.clear();
  }

  Future<void> clearAllTemplates() async {
    await _templatesBox?.clear();
    await clearAllQueues();
  }

  bool isSynced() {
    return getUpdatedQueue().isEmpty && returnData().isSyncing == false;
  }
}
