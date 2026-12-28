import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:venera_next/foundation/app.dart';

import 'design_audit_harness.dart';
import 'design_audit_manifest.dart';
import 'design_consistency_scanner.dart' show findPackageRoot;

/// 状态矩阵审计入口（`design-system/design-consistency` 规格的
/// 「设计一致性审计工具与门禁」）。
///
/// * 默认运行：`light/dark × compact/wide × 状态` 逐格渲染
///   `test/design/design_audit_manifest.dart` 中的代表性页面/组件，做几何、
///   颜色与形状断言，并把测量值与已知缺陷现状打印出来。
/// * 设置 `DESIGN_AUDIT_OUT=build/design_audit` 时额外输出每格 PNG、
///   `report.md` 与 `manifest.json`，供人工或 agent 视觉复查：
///
/// ```sh
/// DESIGN_AUDIT_OUT=build/design_audit \
///   fvm flutter test --no-pub test/design/design_audit_matrix_test.dart
/// ```
void main() {
  // `App.dataPath` 是 late：先给基线，条目内部再切换到临时目录。
  App.dataPath = App.cachePath = Directory.systemTemp.path;

  final report = AuditReport();
  final output = designAuditOutputDirectory();

  test('审计清单条目唯一，且引用的缺陷编号登记在缺陷清单文档中', () {
    final ids = designAuditManifest.map((entry) => entry.id).toList();
    expect(ids.toSet().length, ids.length, reason: '审计条目 id 重复：$ids');

    final document = File(
      '${findPackageRoot()}/doc/design-audit-2026-12-27.md',
    );
    expect(document.existsSync(), isTrue, reason: '缺少缺陷清单文档');
    final content = document.readAsStringSync();

    for (final entry in designAuditManifest) {
      expect(entry.states, isNotEmpty, reason: '${entry.id} 未声明状态');
      expect(entry.viewports, isNotEmpty, reason: '${entry.id} 未声明视口');
      expect(entry.defectIds, isNotEmpty, reason: '${entry.id} 未声明缺陷编号');
      for (final defectId in entry.defectIds) {
        expect(
          content,
          contains(defectId),
          reason: '${entry.id} 引用的 $defectId 未登记在缺陷清单文档中',
        );
      }
    }
  });

  for (final entry in designAuditManifest) {
    for (final viewport in entry.viewports) {
      for (final brightness in Brightness.values) {
        testWidgets('${entry.id} · ${brightness.name} · ${viewport.id}', (
          tester,
        ) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = viewport.size;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          final context = AuditContext(
            tester: tester,
            entry: entry,
            brightness: brightness,
            viewport: viewport,
            outputDirectory: output,
          );
          await entry.run(context);

          expect(
            context.visitedStates,
            containsAll(entry.states.map((state) => state.id)),
            reason: '${entry.id} 未渲染声明的全部状态',
          );
          report.add(context.toRecord());
        });
      }
    }
  }

  tearDownAll(() {
    print(report.summary());
    final directory = output;
    if (directory != null) {
      report.writeTo(directory);
      print('[design-audit] 报告与截图已输出到 ${directory.path}');
    }
  });
}
