import 'package:hive/hive.dart';

part 'document_template.g.dart';

// The kinds of document a shop has a template for. The names are the
// document_type values in Supabase.
enum TemplateDocType {
  invoice,
  purchase,
  order,
  receipt,
  expense,
  docket,
  report,

  // Booking payment and refund receipts and the booking summary
  // (Manage Hotel).
  booking,

  // Service record payment and refund receipts and the service record
  // summary (Manage Services).
  service,
}

// A4 page or receipt roll. The names are the format values in Supabase.
enum TemplateFormat { a4, roll }

// Fixed header arrangements. A4 offers standard, centred and compact;
// the roll offers centred and left (a thermal printer can't put text
// beside a raster image).
enum TemplateLayout { standard, centred, compact, left }

enum TemplateLogoSize { small, medium, large }

// How one kind of document looks in one format: which parts of the
// header show, the logo size, the layout and the closing remark. One row
// per shop, document type and format; the logo itself is the shop's.
@HiveType(typeId: 189)
class DocumentTemplate extends HiveObject {
  @HiveField(0)
  int shopId;

  // TemplateDocType.name
  @HiveField(1)
  String documentType;

  // TemplateFormat.name
  @HiveField(2)
  String format;

  // TemplateLayout.name
  @HiveField(3)
  String layout;

  @HiveField(4)
  bool showLogo;

  @HiveField(5)
  bool showName;

  // TemplateLogoSize.name
  @HiveField(6)
  String logoSize;

  @HiveField(7)
  bool showAddress;

  @HiveField(8)
  bool showPhone;

  @HiveField(9)
  bool showEmail;

  @HiveField(10)
  bool showFacebook;

  @HiveField(11)
  bool showInstagram;

  @HiveField(12)
  String? closingRemark;

  @HiveField(13)
  DateTime? createdAt;

  @HiveField(14)
  DateTime? updatedAt;

  DocumentTemplate({
    required this.shopId,
    required this.documentType,
    required this.format,
    required this.layout,
    required this.showLogo,
    required this.showName,
    required this.logoSize,
    required this.showAddress,
    required this.showPhone,
    required this.showEmail,
    required this.showFacebook,
    required this.showInstagram,
    this.closingRemark,
    this.createdAt,
    this.updatedAt,
  });

  // The Hive key, one per shop, document type and format.
  static String keyOf(
    int shopId,
    TemplateDocType type,
    TemplateFormat format,
  ) => '$shopId:${type.name}:${format.name}';

  String get templateKey => '$shopId:$documentType:$format';

  TemplateDocType get type => TemplateDocType.values.firstWhere(
    (v) => v.name == documentType,
    orElse: () => TemplateDocType.receipt,
  );

  TemplateFormat get templateFormat => TemplateFormat.values.firstWhere(
    (v) => v.name == format,
    orElse: () => TemplateFormat.a4,
  );

  TemplateLayout get templateLayout => TemplateLayout.values.firstWhere(
    (v) => v.name == layout,
    orElse:
        () =>
            templateFormat == TemplateFormat.roll
                ? TemplateLayout.centred
                : TemplateLayout.standard,
  );

  TemplateLogoSize get templateLogoSize =>
      TemplateLogoSize.values.firstWhere(
        (v) => v.name == logoSize,
        orElse: () => TemplateLogoSize.medium,
      );

  DocumentTemplate copyWith({
    String? layout,
    bool? showLogo,
    bool? showName,
    String? logoSize,
    bool? showAddress,
    bool? showPhone,
    bool? showEmail,
    bool? showFacebook,
    bool? showInstagram,
    String? closingRemark,
    bool clearClosingRemark = false,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return DocumentTemplate(
      shopId: shopId,
      documentType: documentType,
      format: format,
      layout: layout ?? this.layout,
      showLogo: showLogo ?? this.showLogo,
      showName: showName ?? this.showName,
      logoSize: logoSize ?? this.logoSize,
      showAddress: showAddress ?? this.showAddress,
      showPhone: showPhone ?? this.showPhone,
      showEmail: showEmail ?? this.showEmail,
      showFacebook: showFacebook ?? this.showFacebook,
      showInstagram: showInstagram ?? this.showInstagram,
      closingRemark:
          clearClosingRemark ? null : (closingRemark ?? this.closingRemark),
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  // True when the two print the same (dates aside).
  bool sameSettingsAs(DocumentTemplate other) =>
      shopId == other.shopId &&
      documentType == other.documentType &&
      format == other.format &&
      layout == other.layout &&
      showLogo == other.showLogo &&
      showName == other.showName &&
      logoSize == other.logoSize &&
      showAddress == other.showAddress &&
      showPhone == other.showPhone &&
      showEmail == other.showEmail &&
      showFacebook == other.showFacebook &&
      showInstagram == other.showInstagram &&
      (closingRemark ?? '') == (other.closingRemark ?? '');

  factory DocumentTemplate.fromJson(Map<String, dynamic> json) {
    return DocumentTemplate(
      shopId: (json['shop_id'] as num).toInt(),
      documentType: json['document_type'] as String,
      format: json['format'] as String,
      layout: (json['layout'] ?? '') as String,
      showLogo: (json['show_logo'] ?? true) as bool,
      showName: (json['show_name'] ?? true) as bool,
      logoSize: (json['logo_size'] ?? 'medium') as String,
      showAddress: (json['show_address'] ?? false) as bool,
      showPhone: (json['show_phone'] ?? false) as bool,
      showEmail: (json['show_email'] ?? true) as bool,
      showFacebook: (json['show_facebook'] ?? false) as bool,
      showInstagram: (json['show_instagram'] ?? false) as bool,
      closingRemark: json['closing_remark'] as String?,
      createdAt:
          json['created_at'] != null
              ? DateTime.parse(json['created_at'].toString()).toLocal()
              : null,
      updatedAt:
          json['updated_at'] != null
              ? DateTime.parse(json['updated_at'].toString()).toLocal()
              : null,
    );
  }

  // Dates are left out when unset, so the table's defaults apply.
  Map<String, dynamic> toJson() {
    return {
      'shop_id': shopId,
      'document_type': documentType,
      'format': format,
      'layout': layout,
      'show_logo': showLogo,
      'show_name': showName,
      'logo_size': logoSize,
      'show_address': showAddress,
      'show_phone': showPhone,
      'show_email': showEmail,
      'show_facebook': showFacebook,
      'show_instagram': showInstagram,
      'closing_remark': closingRemark,
      if (createdAt != null)
        'created_at': createdAt!.toUtc().toIso8601String(),
      if (updatedAt != null)
        'updated_at': updatedAt!.toUtc().toIso8601String(),
    };
  }
}
