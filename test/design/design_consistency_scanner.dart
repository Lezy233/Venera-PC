import 'dart:io';

/// Static design-consistency scanner used by
/// `test/design/design_consistency_scan_test.dart`.
///
/// The scanner only understands *decidable* patterns:
///
/// * [DesignLineRule] — a regular expression over source whose comments and
///   string literals have been blanked out, so documentation and user-facing
///   copy never trip the gate.
/// * [DesignCallRule] — a whole constructor call: the balanced argument list
///   of an invocation is inspected for arguments that MUST or MUST NOT appear
///   (a `ReorderableListView` without `proxyDecorator`, a `ThemeData` without
///   `tooltipTheme`, a `BoxDecoration` that paints its own rounded corners).
///
/// Every existing match has to be registered in an explicit [DesignAllowance]
/// with a written reason; anything else is a violation. See
/// `test/design/design_consistency_rules.dart` for the rules and the
/// allowlist, and `doc/design-audit-2026-12-27.md` for the defect log the
/// allowlist refers to.

/// A rule that matches a single stretch of code.
class DesignLineRule {
  const DesignLineRule({
    required this.id,
    required this.description,
    required this.pattern,
    required this.hint,
  });

  /// Stable identifier reported by failing tests.
  final String id;

  /// What the rule forbids, in the words of `design-spec.md`.
  final String description;

  /// Pattern over comment/string-stripped source.
  final RegExp pattern;

  /// How to fix a match.
  final String hint;
}

/// A rule that inspects the balanced argument list of a constructor call.
class DesignCallRule {
  const DesignCallRule({
    required this.id,
    required this.description,
    required this.callPattern,
    this.requiredArguments = const <String>[],
    this.forbiddenArguments = const <String>[],
    required this.hint,
  }) : assert(
         requiredArguments.length + forbiddenArguments.length > 0,
         'a call rule needs at least one required or forbidden argument',
       );

  /// Stable identifier reported by failing tests.
  final String id;

  /// What the rule forbids, in the words of `design-spec.md`.
  final String description;

  /// Must end at the opening parenthesis of the inspected call.
  final RegExp callPattern;

  /// At least one of these argument names has to appear in the call.
  final List<String> requiredArguments;

  /// None of these argument names may appear in the call.
  final List<String> forbiddenArguments;

  /// How to fix a match.
  final String hint;
}

/// One match of a rule.
class DesignFinding {
  const DesignFinding({
    required this.ruleId,
    required this.path,
    required this.line,
    required this.snippet,
  });

  final String ruleId;

  /// Repository-relative path with forward slashes.
  final String path;

  final int line;

  final String snippet;

  @override
  String toString() => '$path:$line [$ruleId] $snippet';
}

/// An existing, deliberately tolerated match.
///
/// [maxMatches] is the recorded baseline: the gate fails as soon as a file
/// gains one more match than the baseline, so a new violation cannot hide
/// behind an already allowlisted file.
class DesignAllowance {
  const DesignAllowance({
    required this.ruleId,
    required this.path,
    required this.maxMatches,
    required this.reason,
  });

  final String ruleId;

  /// Repository-relative path with forward slashes.
  final String path;

  final int maxMatches;

  final String reason;

  String get key => '$ruleId|$path';
}

/// Result of a full `lib/` scan.
class DesignScanResult {
  DesignScanResult({
    required this.findings,
    required this.violations,
    required this.staleAllowances,
    required this.danglingAllowances,
  });

  /// Every match, whether allowlisted or not.
  final List<DesignFinding> findings;

  /// Matches that are not covered by an allowance.
  final List<DesignFinding> violations;

  /// Allowances whose file no longer holds `maxMatches` matches.
  final List<DesignAllowance> staleAllowances;

  /// Allowances that point at a file which no longer exists.
  final List<DesignAllowance> danglingAllowances;

  Iterable<DesignFinding> findingsOf(String ruleId) =>
      findings.where((finding) => finding.ruleId == ruleId);
}

/// Scans `<root>/lib` and reports every rule match.
///
/// [root] defaults to the package root (the closest ancestor of the working
/// directory that holds a `pubspec.yaml`), which is where `flutter test`
/// runs.
DesignScanResult scanDesignConsistency({
  required List<DesignLineRule> lineRules,
  required List<DesignCallRule> callRules,
  required List<DesignAllowance> allowances,
  String? root,
}) {
  final packageRoot = root ?? findPackageRoot();
  final libDirectory = Directory('$packageRoot/lib');
  final files =
      libDirectory
          .listSync(recursive: true)
          .whereType<File>()
          .where((file) => file.path.endsWith('.dart'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));

  final findings = <DesignFinding>[];
  for (final file in files) {
    final path = _relativePath(packageRoot, file.path);
    final source = file.readAsStringSync();
    final code = stripCommentsAndStrings(source);
    final lineStarts = _lineStarts(source);

    for (final rule in lineRules) {
      for (final match in rule.pattern.allMatches(code)) {
        findings.add(
          DesignFinding(
            ruleId: rule.id,
            path: path,
            line: _lineOf(lineStarts, match.start),
            snippet: _lineText(source, lineStarts, match.start).trim(),
          ),
        );
      }
    }

    for (final rule in callRules) {
      for (final match in rule.callPattern.allMatches(code)) {
        final arguments = _callArguments(code, match.end - 1);
        if (arguments == null) continue;
        final missingRequired =
            rule.requiredArguments.isNotEmpty &&
            !rule.requiredArguments.any(arguments.contains);
        final presentForbidden = rule.forbiddenArguments.any(
          arguments.contains,
        );
        if (!missingRequired && !presentForbidden) continue;
        findings.add(
          DesignFinding(
            ruleId: rule.id,
            path: path,
            line: _lineOf(lineStarts, match.start),
            snippet: _lineText(source, lineStarts, match.start).trim(),
          ),
        );
      }
    }
  }

  findings.sort((a, b) {
    final byPath = a.path.compareTo(b.path);
    if (byPath != 0) return byPath;
    final byLine = a.line.compareTo(b.line);
    if (byLine != 0) return byLine;
    return a.ruleId.compareTo(b.ruleId);
  });

  final byKey = <String, List<DesignFinding>>{};
  for (final finding in findings) {
    byKey
        .putIfAbsent('${finding.ruleId}|${finding.path}', () => [])
        .add(finding);
  }
  final allowanceByKey = <String, DesignAllowance>{
    for (final allowance in allowances) allowance.key: allowance,
  };

  final violations = <DesignFinding>[];
  for (final entry in byKey.entries) {
    final allowance = allowanceByKey[entry.key];
    if (allowance == null || entry.value.length > allowance.maxMatches) {
      violations.addAll(entry.value);
    }
  }

  final stale = <DesignAllowance>[];
  final dangling = <DesignAllowance>[];
  for (final allowance in allowances) {
    if (!File('$packageRoot/${allowance.path}').existsSync()) {
      dangling.add(allowance);
      continue;
    }
    final count = byKey[allowance.key]?.length ?? 0;
    if (count < allowance.maxMatches) stale.add(allowance);
  }

  return DesignScanResult(
    findings: findings,
    violations: violations,
    staleAllowances: stale,
    danglingAllowances: dangling,
  );
}

/// The package root: the closest ancestor of the working directory holding a
/// `pubspec.yaml`.
String findPackageRoot() {
  var directory = Directory.current.absolute.path;
  while (true) {
    if (File('$directory/pubspec.yaml').existsSync()) return directory;
    final parent = Directory(directory).parent.path;
    if (parent == directory) return Directory.current.absolute.path;
    directory = parent;
  }
}

/// Replaces comments and string literal contents with spaces, keeping the
/// length and every newline of [source] intact.
///
/// Rule patterns run over the result, so a doc comment that names
/// `RoundedRectangleBorder` or a user-facing string that happens to contain
/// `elevation:` never trips the gate. Interpolated expressions inside strings
/// are blanked too; no rule in this repository needs to see them.
String stripCommentsAndStrings(String source) {
  final buffer = StringBuffer();
  final length = source.length;
  var index = 0;
  while (index < length) {
    final char = source[index];
    if (char == '/' && index + 1 < length && source[index + 1] == '/') {
      while (index < length && source[index] != '\n') {
        buffer.write(' ');
        index++;
      }
      continue;
    }
    if (char == '/' && index + 1 < length && source[index + 1] == '*') {
      buffer.write('  ');
      index += 2;
      while (index < length) {
        if (source[index] == '*' &&
            index + 1 < length &&
            source[index + 1] == '/') {
          buffer.write('  ');
          index += 2;
          break;
        }
        buffer.write(source[index] == '\n' ? '\n' : ' ');
        index++;
      }
      continue;
    }
    if (char == "'" || char == '"') {
      final raw =
          index > 0 && source[index - 1] == 'r' && !_isWord(source, index - 2);
      final triple =
          index + 2 < length &&
          source[index + 1] == char &&
          source[index + 2] == char;
      final terminator = triple ? '$char$char$char' : char;
      buffer.write(_spaces(terminator.length));
      index += terminator.length;
      while (index < length) {
        if (!raw && source[index] == r'\') {
          buffer.write('  ');
          index += 2;
          continue;
        }
        if (source.startsWith(terminator, index)) {
          buffer.write(_spaces(terminator.length));
          index += terminator.length;
          break;
        }
        buffer.write(source[index] == '\n' ? '\n' : ' ');
        index++;
      }
      continue;
    }
    buffer.write(char);
    index++;
  }
  return buffer.toString();
}

bool _isWord(String source, int index) {
  if (index < 0 || index >= source.length) return false;
  final code = source.codeUnitAt(index);
  return _isIdentifierCodeUnit(code);
}

bool _isIdentifierCodeUnit(int code) =>
    (code >= 0x30 && code <= 0x39) ||
    (code >= 0x41 && code <= 0x5A) ||
    (code >= 0x61 && code <= 0x7A) ||
    code == 0x5F ||
    code == 0x24;

/// The argument text of the call whose opening parenthesis sits at
/// [openParenIndex], or `null` when the call never closes.
String? _callArguments(String code, int openParenIndex) {
  if (openParenIndex < 0 || openParenIndex >= code.length) return null;
  if (code[openParenIndex] != '(') return null;
  var depth = 0;
  for (var index = openParenIndex; index < code.length; index++) {
    final char = code[index];
    if (char == '(') depth++;
    if (char == ')') {
      depth--;
      if (depth == 0) {
        return code.substring(openParenIndex + 1, index);
      }
    }
  }
  return null;
}

List<int> _lineStarts(String source) {
  final starts = <int>[0];
  for (var index = 0; index < source.length; index++) {
    if (source[index] == '\n') starts.add(index + 1);
  }
  return starts;
}

int _lineOf(List<int> lineStarts, int offset) {
  var low = 0;
  var high = lineStarts.length - 1;
  while (low < high) {
    final middle = (low + high + 1) ~/ 2;
    if (lineStarts[middle] <= offset) {
      low = middle;
    } else {
      high = middle - 1;
    }
  }
  return low + 1;
}

String _lineText(String source, List<int> lineStarts, int offset) {
  final line = _lineOf(lineStarts, offset) - 1;
  final start = lineStarts[line];
  final end = line + 1 < lineStarts.length
      ? lineStarts[line + 1] - 1
      : source.length;
  return source.substring(start, end);
}

String _relativePath(String root, String path) {
  final prefix = root.endsWith('/') ? root : '$root/';
  final relative = path.startsWith(prefix)
      ? path.substring(prefix.length)
      : path;
  return relative.replaceAll(r'\', '/');
}

String _spaces(int count) => String.fromCharCodes(List.filled(count, 0x20));
