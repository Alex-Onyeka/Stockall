import 'package:flutter/foundation.dart';
import 'package:stockall/classes/document_templates/document_template.dart';
import 'package:stockall/main.dart';

// The editor's state: the saved template of the type and format being
// edited and the unsaved draft the settings change. The mobile and
// desktop editors share it.
class TemplateEditorController extends ChangeNotifier {
  final TemplateDocType type;
  TemplateFormat _format;
  late DocumentTemplate _saved;
  late DocumentTemplate _draft;
  bool _saving = false;

  TemplateEditorController({
    required this.type,
    required TemplateFormat format,
  }) : _format = format {
    _load();
  }

  TemplateFormat get format => _format;
  DocumentTemplate get draft => _draft;
  bool get saving => _saving;
  bool get isDirty => !_draft.sameSettingsAs(_saved);

  // templateFor gives a copy, never the object in the Hive box.
  void _load() {
    _saved = returnDocumentTemplateProvider().templateFor(type, _format);
    _draft = _saved.copyWith();
  }

  // Edits the draft. The logo and the name are never both off: turning
  // the logo off shows the name.
  void update(DocumentTemplate Function(DocumentTemplate draft) change) {
    var next = change(_draft);
    if (!next.showLogo && !next.showName) {
      next = next.copyWith(showName: true);
    }
    _draft = next;
    notifyListeners();
  }

  // Shows the other format's template; unsaved changes are dropped (the
  // editor asks first).
  void switchFormat(TemplateFormat format) {
    if (format == _format) return;
    _format = format;
    _load();
    notifyListeners();
  }

  void discard() {
    _draft = _saved.copyWith();
    notifyListeners();
  }

  Future<void> save() async {
    if (_saving) return;
    _saving = true;
    notifyListeners();
    try {
      await returnDocumentTemplateProvider().saveTemplate(_draft);
      _load();
    } finally {
      _saving = false;
      notifyListeners();
    }
  }
}
