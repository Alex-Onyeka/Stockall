import 'package:flutter/material.dart';
import 'package:stockall/classes/document_templates/document_template.dart';
import 'package:stockall/classes/temp_shop/temp_shop_class.dart';
import 'package:stockall/local_database/document_templates/document_templates_func.dart';
import 'package:stockall/main.dart';
import 'package:stockall/providers/connectivity_provider.dart';
import 'package:stockall/services/documents/document_template_rules.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// Document templates: how each kind of document looks on A4 and on the
// receipt roll. Saved to Hive first, queued, then upserted to the
// document_templates table by syncData().
class DocumentTemplateProvider extends ChangeNotifier {
  static final DocumentTemplateProvider _instance =
      DocumentTemplateProvider._internal();
  factory DocumentTemplateProvider() => _instance;
  DocumentTemplateProvider._internal();

  final supabase = Supabase.instance.client;
  final ConnectivityProvider connectivity = ConnectivityProvider();

  static const String table = 'document_templates';

  // The template a document of [type] prints with in [format]: the
  // shop's saved one, or the one its receipt settings give
  // (legacyDocumentTemplate) until it saves one.
  DocumentTemplate templateFor(
    TemplateDocType type,
    TemplateFormat format, {
    TempShopClass? shop,
  }) {
    final current = shop ?? returnShopProvider().userShop();
    final id = current?.shopId ?? 0;
    final saved = DocumentTemplatesFunc().getTemplate(
      DocumentTemplate.keyOf(id, type, format),
    );
    if (saved != null) return normalizedTemplate(saved);
    // Booking and Service receipts printed with the Receipt template until
    // they had their own: a shop with a saved Receipt template keeps it
    // until it saves a Booking or Service one.
    if (type == TemplateDocType.booking || type == TemplateDocType.service) {
      final receipt = DocumentTemplatesFunc().getTemplate(
        DocumentTemplate.keyOf(id, TemplateDocType.receipt, format),
      );
      if (receipt != null) {
        return normalizedTemplate(
          type == TemplateDocType.booking
              ? bookingTemplateFromReceipt(receipt)
              : serviceTemplateFromReceipt(receipt),
        );
      }
    }
    return legacyDocumentTemplate(
      shopId: id,
      shop: current,
      type: type,
      format: format,
    );
  }

  // Shows the saved templates, then (online, nothing queued) replaces
  // them with the shop's rows from Supabase.
  Future<void> getTemplates(int shopId) async {
    notifyListeners();
    final isOnline = await connectivity.isOnline();
    if (!isOnline || !DocumentTemplatesFunc().isSynced()) return;
    try {
      final response = await supabase
          .from(table)
          .select()
          .eq('shop_id', shopId);
      final fetched =
          (response as List)
              .map(
                (e) => DocumentTemplate.fromJson(
                  Map<String, dynamic>.from(e as Map),
                ),
              )
              .toList();
      await DocumentTemplatesFunc().replaceShopTemplates(shopId, fetched);
      notifyListeners();
    } catch (e, s) {
      await mainLocalLog(
        'Error Getting Document Templates: $e',
        error: e,
        stackTrace: s,
      );
    }
  }

  Future<void> saveTemplate(DocumentTemplate template) async {
    final now = DateTime.now();
    final saved = normalizedTemplate(template).copyWith(
      createdAt: template.createdAt ?? now,
      updatedAt: now,
    );
    await DocumentTemplatesFunc().upsertTemplate(saved);
    await DocumentTemplatesFunc().queueUpdated(saved);
    notifyListeners();
    syncData();
  }

  // Sends each queued template unless Supabase has a newer one (last
  // write wins, as updateShopSync does for the shop).
  Future<void> updateDocumentTemplatesSync() async {
    try {
      final isOnline = await connectivity.isOnline();
      final queue = DocumentTemplatesFunc().getUpdatedQueue();
      if (queue.isEmpty || !isOnline) return;
      for (final item in queue) {
        final template = item.template;
        try {
          final remote =
              await supabase
                  .from(table)
                  .select('updated_at')
                  .eq('shop_id', template.shopId)
                  .eq('document_type', template.documentType)
                  .eq('format', template.format)
                  .maybeSingle();
          final remoteAt =
              remote?['updated_at'] == null
                  ? null
                  : DateTime.parse(remote!['updated_at'].toString());
          final localAt = template.updatedAt ?? DateTime.now();
          if (remoteAt == null || !localAt.isBefore(remoteAt)) {
            await supabase
                .from(table)
                .upsert(
                  template.toJson(),
                  onConflict: 'shop_id,document_type,format',
                );
          } else {
            await mainLocalLog(
              'Skipped Document Template ${template.templateKey}: Supabase has a newer one',
            );
          }
          await DocumentTemplatesFunc().removeUpdated(template.templateKey);
        } catch (e) {
          await mainLocalLog(
            'Error Syncing Document Template ${template.templateKey}: $e',
          );
        }
      }
    } catch (e) {
      await mainLocalLog('Document Templates sync failed: $e');
    }
  }
}
