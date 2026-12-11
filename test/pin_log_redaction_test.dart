import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Guards against PINs reaching the app log (`mainLocalLog` writes to the
/// AppLogs Hive box and, on desktop, to mainLog.log) or the console.
///
/// Scans every non-generated Dart file under lib/ for log calls and checks
/// what their messages interpolate.

final _logCallPattern = RegExp(
  r'(?<![\w.])(mainLocalLog|print|debugPrint|createErrorLog)\s*\(',
);
final _interpolationPattern = RegExp(
  r'\$\{([^}]*)\}|\$([A-Za-z_]\w*)',
);
final _stringLiteralPattern = RegExp(r"'[^']*'|" r'"[^"]*"');
final _identifierPattern = RegExp(r'[A-Za-z_]\w*');
final _wordSplitPattern = RegExp(
  r'_|(?<=[a-z0-9])(?=[A-Z])|(?<=[A-Z])(?=[A-Z][a-z])',
);

class LogCall {
  final String file;
  final int line;
  final String args;
  LogCall(this.file, this.line, this.args);

  /// The expressions interpolated into the message (`$x` / `${...}`).
  List<String> get interpolations => _interpolationPattern
      .allMatches(args)
      .map((m) => (m.group(1) ?? m.group(2)!).trim())
      .toList();

  @override
  String toString() =>
      '$file:$line: ${args.split(RegExp(r'\s+')).join(' ')}';
}

/// Index just past the matching `)` for a call whose `(` ends at [start].
/// Skips over string literals (and `${}` inside them).
int _endOfArgs(String s, int start) {
  var depth = 1;
  var i = start;
  while (i < s.length) {
    final c = s[i];
    if (c == "'" || c == '"') {
      final triple = s.startsWith(c * 3, i);
      final quote = triple ? c * 3 : c;
      i += quote.length;
      while (i < s.length && !s.startsWith(quote, i)) {
        if (s[i] == r'\') {
          i += 2;
          continue;
        }
        if (s.startsWith(r'${', i)) {
          var braces = 1;
          i += 2;
          while (i < s.length && braces > 0) {
            if (s[i] == '{') braces++;
            if (s[i] == '}') braces--;
            i++;
          }
          continue;
        }
        i++;
      }
      i += quote.length;
      continue;
    }
    if (c == '(') depth++;
    if (c == ')') {
      depth--;
      if (depth == 0) return i + 1;
    }
    i++;
  }
  return s.length;
}

List<LogCall> findLogCalls(String source, String file) {
  // Blank out line comments that start a line, keeping line numbers.
  final code = source
      .split('\n')
      .map((l) => l.trimLeft().startsWith('//') ? '' : l)
      .join('\n');
  final calls = <LogCall>[];
  for (final m in _logCallPattern.allMatches(code)) {
    final end = _endOfArgs(code, m.end);
    final line = '\n'.allMatches(code.substring(0, m.start)).length + 1;
    calls.add(LogCall(file, line, code.substring(m.end, end - 1)));
  }
  return calls;
}

/// True when an interpolated expression reads a PIN-named identifier
/// (`pin`, `enteredPin`, `pinController`, `accessPin`, `new_pin`, `PIN`, …).
bool interpolatesPin(String expression) {
  final withoutLiterals = expression.replaceAll(_stringLiteralPattern, '');
  return _identifierPattern.allMatches(withoutLiterals).any((m) {
    final words = m
        .group(0)!
        .split(_wordSplitPattern)
        .map((w) => w.toLowerCase());
    return words.contains('pin') || words.contains('pins');
  });
}

/// Names that hold a whole shop/user row (which carries `access_pin` / `pin`)
/// in the providers and services that load those rows.
const _rowNames = {'res', 'response', 'data', 'shop', 'user', 'tempUser'};
const _rowFiles = {
  'lib/providers/shop_provider.dart',
  'lib/providers/user_provider.dart',
  'lib/services/auth_service.dart',
};

bool interpolatesWholeRow(String expression) {
  final bare = expression.replaceFirst(RegExp(r'\.toString\(\)$'), '');
  return _rowNames.contains(bare);
}

List<LogCall> _allLibLogCalls() {
  final files = Directory('lib')
      .listSync(recursive: true)
      .whereType<File>()
      .where(
        (f) => f.path.endsWith('.dart') && !f.path.endsWith('.g.dart'),
      );
  return [
    for (final f in files)
      ...findLogCalls(
        utf8.decode(f.readAsBytesSync(), allowMalformed: true),
        f.path.replaceAll(r'\', '/'),
      ),
  ];
}

void main() {
  late List<LogCall> calls;

  setUpAll(() {
    calls = _allLibLogCalls();
  });

  test('scanner finds the app\'s log calls', () {
    expect(calls.length, greaterThan(100));
    expect(
      calls.where((c) => c.file.endsWith('my_pin_code_widget.dart')),
      isNotEmpty,
    );
    expect(
      calls.where((c) => c.file.endsWith('emp_auth.dart')),
      isNotEmpty,
    );
  });

  test('no logged message contains a PIN', () {
    final offenders = [
      for (final c in calls)
        if (c.interpolations.any(interpolatesPin)) c,
    ];
    expect(offenders, isEmpty, reason: offenders.join('\n'));
  });

  test('no whole shop/user row (with its PIN) is logged', () {
    final offenders = [
      for (final c in calls)
        if (_rowFiles.contains(c.file) &&
            c.interpolations.any(interpolatesWholeRow))
          c,
    ];
    expect(offenders, isEmpty, reason: offenders.join('\n'));
  });

  test('scanner flags the old PIN log messages and passes the new ones', () {
    const oldSource = '''
      await mainLocalLog(
        "Pin Code Now: \${pinController.text}",
      );
      await mainLocalLog("Expired Access Pin Entered: \$enteredPin");
      await mainLocalLog("✅ Updated response: \$response");
      // await mainLocalLog("commented out: \$enteredPin");
    ''';
    final old = findLogCalls(oldSource, 'lib/providers/shop_provider.dart');
    expect(old, hasLength(3));
    expect(old[0].interpolations.any(interpolatesPin), isTrue);
    expect(old[1].interpolations.any(interpolatesPin), isTrue);
    expect(old[2].interpolations.any(interpolatesWholeRow), isTrue);

    const newSource = '''
      await mainLocalLog("PIN check failed: incorrect PIN entered");
      await mainLocalLog("Expired Access PIN entered");
      await mainLocalLog("✅ Shop location updated");
      await mainLocalLog("Shipping \${shipping.total} (\${data['error']})");
    ''';
    final fixed = findLogCalls(newSource, 'lib/providers/shop_provider.dart');
    expect(fixed, hasLength(4));
    for (final c in fixed) {
      expect(c.interpolations.any(interpolatesPin), isFalse, reason: '$c');
      expect(
        c.interpolations.any(interpolatesWholeRow),
        isFalse,
        reason: '$c',
      );
    }
  });
}
