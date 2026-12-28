import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flex_seed_scheme/flex_seed_scheme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:venera_next/design_system/theme.dart';

/// 设计一致性状态矩阵审计的运行骨架（`design-system/design-consistency`
/// 规格的「设计一致性审计工具与门禁」）。
///
/// 一个 [AuditEntry] 描述「渲染哪些代表性页面/组件、在哪些状态下量什么」，
/// 由 `test/design/design_audit_matrix_test.dart` 按
/// `light/dark × compact/wide × states` 逐格运行：
///
/// * 默认运行只做几何 / 颜色 / 形状断言，以及把测量值写进审计报告；
/// * 设置环境变量 `DESIGN_AUDIT_OUT` 时额外把每格渲染结果写成 PNG
///   （`build/design_audit/`），供人工或 agent 视觉复查。
///
/// 已知缺陷（例如深色侧栏缝隙、详情加载跳变）**不**用断言钉死当前错误值：
/// 条目只测量并登记 `violated` 状态，修复后报告自动翻转，测试仍然通过。
/// 断言只覆盖「现在与修复后都必须成立」的不变式。

/// Viewport an audit case is rendered at.
class AuditViewport {
  const AuditViewport(this.id, this.size);

  final String id;
  final Size size;

  /// `width < 720`（design-spec §3 compact）。
  static const compact = AuditViewport('compact', Size(700, 900));

  /// `width >= 1200`（design-spec §3 expanded）。
  static const wide = AuditViewport('wide', Size(1400, 900));

  static const all = <AuditViewport>[compact, wide];

  @override
  String toString() => '$id(${size.width.toInt()}x${size.height.toInt()})';
}

/// One rendered state inside an audit case.
class AuditState {
  const AuditState(this.id);

  final String id;

  static const loading = AuditState('loading');
  static const loaded = AuditState('loaded');
  static const pinned = AuditState('pinned');
  static const dragging = AuditState('dragging');
  static const hover = AuditState('hover');

  @override
  String toString() => id;
}

/// Signature of an audit runner.
typedef AuditRunner = Future<void> Function(AuditContext context);

/// One audited page or component.
class AuditEntry {
  const AuditEntry({
    required this.id,
    required this.title,
    required this.file,
    required this.defectIds,
    required this.states,
    required this.viewports,
    required this.run,
  });

  /// Stable id, used in test names and PNG file names.
  final String id;

  final String title;

  /// Primary `lib/` file the entry audits.
  final String file;

  /// Defect ids in `doc/design-audit-2026-12-27.md` this entry exercises.
  final List<String> defectIds;

  /// States rendered inside one run, in order.
  final List<AuditState> states;

  final List<AuditViewport> viewports;

  final AuditRunner run;
}

/// A recorded defect observation.
class AuditDefectRecord {
  AuditDefectRecord({
    required this.id,
    required this.evaluated,
    required this.violated,
    required this.detail,
  });

  final String id;

  /// `false` when the state does not exercise the defect at all.
  final bool evaluated;

  final bool violated;

  final String detail;

  Map<String, Object?> toJson() => <String, Object?>{
    'id': id,
    'evaluated': evaluated,
    'violated': violated,
    'detail': detail,
  };
}

/// Measurements of one rendered state.
class AuditStepRecord {
  AuditStepRecord(this.state);

  final String state;
  final Map<String, Object?> measurements = <String, Object?>{};
  final List<AuditDefectRecord> defects = <AuditDefectRecord>[];
  final List<String> images = <String>[];

  Map<String, Object?> toJson() => <String, Object?>{
    'state': state,
    'measurements': measurements,
    'defects': [for (final defect in defects) defect.toJson()],
    'images': images,
  };
}

/// One `entry × brightness × viewport` run.
class AuditCaseRecord {
  AuditCaseRecord({
    required this.entryId,
    required this.title,
    required this.file,
    required this.brightness,
    required this.viewport,
  });

  final String entryId;
  final String title;
  final String file;
  final String brightness;
  final String viewport;
  final List<AuditStepRecord> steps = <AuditStepRecord>[];

  Iterable<AuditDefectRecord> get defects => [
    for (final step in steps) ...step.defects,
  ];

  Map<String, Object?> toJson() => <String, Object?>{
    'entry': entryId,
    'title': title,
    'file': file,
    'brightness': brightness,
    'viewport': viewport,
    'steps': [for (final step in steps) step.toJson()],
  };
}

/// Everything the audit measured, written next to the PNGs.
class AuditReport {
  final List<AuditCaseRecord> cases = <AuditCaseRecord>[];

  void add(AuditCaseRecord record) => cases.add(record);

  Map<String, Object?> toJson() => <String, Object?>{
    'generatedAt': DateTime.now().toIso8601String(),
    'cases': [for (final record in cases) record.toJson()],
  };

  String toMarkdown() {
    final buffer = StringBuffer()
      ..writeln('# 设计一致性状态矩阵审计报告')
      ..writeln()
      ..writeln('- 生成时间：${DateTime.now().toIso8601String()}')
      ..writeln('- 条目数：${cases.length}')
      ..writeln()
      ..writeln('| 条目 | 主题 | 视口 | 状态 | 缺陷 | 结果 | 说明 |')
      ..writeln('|---|---|---|---|---|---|---|');
    for (final record in cases) {
      for (final step in record.steps) {
        if (step.defects.isEmpty) {
          buffer.writeln(
            '| ${record.entryId} | ${record.brightness} | ${record.viewport} '
            '| ${step.state} | — | — | — |',
          );
          continue;
        }
        for (final defect in step.defects) {
          final result = !defect.evaluated
              ? '未评估'
              : (defect.violated ? '**仍存在**' : '已满足');
          buffer.writeln(
            '| ${record.entryId} | ${record.brightness} | ${record.viewport} '
            '| ${step.state} | ${defect.id} | $result | ${defect.detail} |',
          );
        }
      }
    }
    buffer
      ..writeln()
      ..writeln('## 测量值')
      ..writeln();
    for (final record in cases) {
      buffer.writeln(
        '### ${record.entryId} · ${record.brightness} · ${record.viewport}',
      );
      buffer.writeln();
      for (final step in record.steps) {
        buffer.writeln('- `${step.state}`');
        step.measurements.forEach((key, value) {
          buffer.writeln('  - `$key` = $value');
        });
        for (final image in step.images) {
          buffer.writeln('  - 截图：`$image`');
        }
      }
      buffer.writeln();
    }
    return buffer.toString();
  }

  /// Writes `report.md` and `manifest.json` into [directory].
  void writeTo(Directory directory) {
    directory.createSync(recursive: true);
    File('${directory.path}/report.md').writeAsStringSync(toMarkdown());
    const encoder = JsonEncoder.withIndent('  ');
    File(
      '${directory.path}/manifest.json',
    ).writeAsStringSync(encoder.convert(toJson()));
  }

  /// One line per case, printed by the matrix test.
  String summary() {
    final buffer = StringBuffer();
    for (final record in cases) {
      final defects = record.defects
          .map(
            (defect) => !defect.evaluated
                ? '${defect.id}=n/a'
                : '${defect.id}=${defect.violated ? 'open' : 'ok'}',
          )
          .join(' ');
      buffer.writeln(
        '[design-audit] ${record.entryId} ${record.brightness} '
        '${record.viewport} :: $defects',
      );
    }
    return buffer.toString();
  }
}

/// Root of every audited frame; the PNG capture reads this boundary so the
/// whole app — including `Overlay` content such as tooltips and drag proxies —
/// ends up in the image.
final GlobalKey auditRootKey = GlobalKey(debugLabel: 'design audit root');

/// Output directory for PNG/report artifacts, or `null` when the audit runs
/// as a plain test.
///
/// `DESIGN_AUDIT_OUT=build/design_audit` (or `1` / `true` for that default)
/// turns the artifact output on.
Directory? designAuditOutputDirectory() {
  final raw = Platform.environment['DESIGN_AUDIT_OUT'];
  if (raw == null) return null;
  final value = raw.trim();
  if (value.isEmpty) return null;
  if (value == '1' || value.toLowerCase() == 'true') {
    return Directory('build/design_audit');
  }
  return Directory(value);
}

/// Per-run context handed to an [AuditEntry].
class AuditContext {
  AuditContext({
    required this.tester,
    required this.entry,
    required this.brightness,
    required this.viewport,
    required this.outputDirectory,
  });

  final WidgetTester tester;
  final AuditEntry entry;
  final Brightness brightness;
  final AuditViewport viewport;
  final Directory? outputDirectory;

  final List<String> visitedStates = <String>[];
  final List<AuditStepRecord> _steps = <AuditStepRecord>[];
  AuditStepRecord? _current;
  ui.Image? _image;

  /// The theme the audited frame is rendered with: the same seed/tones the
  /// app builds in `lib/main.dart`, minus window-specific font fallbacks.
  ThemeData get theme {
    final scheme = SeedColorScheme.fromSeeds(
      primaryKey: Colors.blue,
      brightness: brightness,
      tones: FlexTones.vividBackground(brightness),
    );
    return ThemeData(
      colorScheme: scheme,
      splashFactory: NoSplash.splashFactory,
      // The app's own tooltip surface (`lib/main.dart`), so a tooltip entry
      // audits what the shell actually renders rather than the framework's
      // default white dark-theme bubble.
      tooltipTheme: appTooltipTheme(scheme: scheme),
    );
  }

  ColorScheme get colorScheme => theme.colorScheme;

  /// A `MaterialApp` wired to the audited theme; entries wrap it in whatever
  /// scopes they need and hand it to [pumpApp].
  Widget app({required Widget home}) =>
      MaterialApp(debugShowCheckedModeBanner: false, theme: theme, home: home);

  /// Pumps [app] under the capture boundary.
  ///
  /// [settle] is `false` for states that must not advance to completion
  /// (an in-flight load) or that run an endless animation (shimmer).
  Future<void> pumpApp(Widget app, {bool settle = true}) async {
    await tester.pumpWidget(RepaintBoundary(key: auditRootKey, child: app));
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump();
    }
    _invalidateImage();
  }

  /// Runs [body] as the named state and captures it afterwards.
  Future<void> step(String state, Future<void> Function() body) async {
    final record = AuditStepRecord(state);
    _steps.add(record);
    _current = record;
    visitedStates.add(state);
    _invalidateImage();
    await body();
    await capture();
  }

  /// Records a measurement for the current state.
  void record(String key, Object? value) {
    final current = _current;
    if (current == null) {
      throw StateError('record() 必须在 step() 内调用');
    }
    current.measurements[key] = value;
  }

  /// Records the observed state of a defect from `doc/design-audit-2026-12-27.md`.
  ///
  /// The observation never fails the test: it only flips the report from
  /// `仍存在` to `已满足` once the owning task lands.
  void recordDefect(
    String id, {
    required bool violated,
    required String detail,
    bool evaluated = true,
  }) {
    final current = _current;
    if (current == null) {
      throw StateError('recordDefect() 必须在 step() 内调用');
    }
    current.defects.add(
      AuditDefectRecord(
        id: id,
        evaluated: evaluated,
        violated: violated,
        detail: detail,
      ),
    );
  }

  /// Rect of [finder] in global coordinates.
  Rect rectOf(Finder finder) => tester.getRect(finder);

  /// Renders the captured boundary; cached until the next pump.
  Future<ui.Image?> captureImage() async {
    final cached = _image;
    if (cached != null) return cached;
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(auditRootKey),
    );
    final image = await tester.runAsync(() => boundary.toImage(pixelRatio: 1));
    _image = image;
    return image;
  }

  /// Colour of the rendered pixel at [position] (global coordinates).
  Future<Color?> sampleColor(Offset position) async {
    final image = await captureImage();
    if (image == null) return null;
    final data = await tester.runAsync(
      () => image.toByteData(format: ui.ImageByteFormat.rawRgba),
    );
    if (data == null) return null;
    final bytes = data.buffer.asUint8List(
      data.offsetInBytes,
      data.lengthInBytes,
    );
    final x = position.dx.round().clamp(0, image.width - 1);
    final y = position.dy.round().clamp(0, image.height - 1);
    final index = (y * image.width + x) * 4;
    if (index + 3 >= bytes.length) return null;
    return Color.fromARGB(
      bytes[index + 3],
      bytes[index],
      bytes[index + 1],
      bytes[index + 2],
    );
  }

  /// Writes the current frame as PNG when artifact output is enabled.
  ///
  /// Returns the written file name, or `null` when the audit runs without
  /// `DESIGN_AUDIT_OUT`.
  Future<String?> capture([String suffix = '']) async {
    final directory = outputDirectory;
    final current = _current;
    if (directory == null || current == null) return null;
    final image = await captureImage();
    if (image == null) return null;
    final data = await tester.runAsync(
      () => image.toByteData(format: ui.ImageByteFormat.png),
    );
    if (data == null) return null;
    directory.createSync(recursive: true);
    final name = [
      entry.id,
      brightness.name,
      viewport.id,
      current.state,
      if (suffix.isNotEmpty) suffix,
    ].join('__');
    File('${directory.path}/$name.png').writeAsBytesSync(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
    );
    current.images.add('$name.png');
    return '$name.png';
  }

  void _invalidateImage() {
    _image?.dispose();
    _image = null;
  }

  AuditCaseRecord toRecord() {
    final record = AuditCaseRecord(
      entryId: entry.id,
      title: entry.title,
      file: entry.file,
      brightness: brightness.name,
      viewport: viewport.id,
    );
    record.steps.addAll(_steps);
    return record;
  }
}

/// Formats a colour for the audit report.
String describeColor(Color? color) {
  if (color == null) return 'null';
  final alpha = (color.a * 255).round().toRadixString(16).padLeft(2, '0');
  final red = (color.r * 255).round().toRadixString(16).padLeft(2, '0');
  final green = (color.g * 255).round().toRadixString(16).padLeft(2, '0');
  final blue = (color.b * 255).round().toRadixString(16).padLeft(2, '0');
  return '#$alpha$red$green$blue';
}

/// Formats a rect for the audit report.
String describeRect(Rect rect) =>
    'l=${rect.left.toStringAsFixed(1)} t=${rect.top.toStringAsFixed(1)} '
    'r=${rect.right.toStringAsFixed(1)} b=${rect.bottom.toStringAsFixed(1)}';
