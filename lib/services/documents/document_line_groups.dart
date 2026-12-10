// A document's lines in the groups it prints: items, then services,
// each with its heading, when it has both; one group with no heading
// otherwise. Every printed document (A4, roll PDF, ESC/POS, docket)
// uses this, so the headings follow one rule.

class DocLineGroup<T> {
  // "Items" or "Services"; null when the document has one kind.
  final String? heading;
  final List<T> lines;

  const DocLineGroup(this.heading, this.lines);
}

List<DocLineGroup<T>> docLineGroups<T>(
  List<T> lines,
  bool Function(T line) isService,
) {
  final items = <T>[];
  final services = <T>[];
  for (final line in lines) {
    (isService(line) ? services : items).add(line);
  }
  if (items.isEmpty || services.isEmpty) {
    return [DocLineGroup<T>(null, lines)];
  }
  return [
    DocLineGroup<T>('Items', items),
    DocLineGroup<T>('Services', services),
  ];
}
