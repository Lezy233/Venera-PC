import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'design_consistency_rules.dart';
import 'design_consistency_scanner.dart';

/// 静态设计一致性门禁（design-spec v0.12 §1/§2/§2.4/§4 与
/// `design-system/design-consistency` 规格的「设计一致性审计工具与门禁」）。
///
/// 扫描 `lib/` 中可判定的违规模式；既有匹配必须登记在
/// `designAllowances` 并写明原因，新增违规一律失败并指出文件与规则名。
void main() {
  final result = scanDesignConsistency(
    lineRules: designLineRules,
    callRules: designCallRules,
    allowances: designAllowances,
  );

  final ruleDescriptions = <String, DesignLineRule>{
    for (final rule in designLineRules) rule.id: rule,
  };
  final callRuleDescriptions = <String, DesignCallRule>{
    for (final rule in designCallRules) rule.id: rule,
  };

  String describe(DesignFinding finding) {
    final lineRule = ruleDescriptions[finding.ruleId];
    final callRule = callRuleDescriptions[finding.ruleId];
    final hint = lineRule?.hint ?? callRule?.hint ?? '';
    final description =
        lineRule?.description ?? callRule?.description ?? finding.ruleId;
    return '  ${finding.path}:${finding.line} [${finding.ruleId}] '
        '$description\n    ${finding.snippet}\n    修复：$hint';
  }

  group('规则与白名单自身', () {
    test('规则 id 唯一且都带修复提示', () {
      final ids = <String>[
        ...designLineRules.map((rule) => rule.id),
        ...designCallRules.map((rule) => rule.id),
      ];
      expect(ids.toSet().length, ids.length, reason: '规则 id 重复：$ids');
      for (final rule in designLineRules) {
        expect(rule.hint, isNotEmpty, reason: '${rule.id} 缺少修复提示');
        expect(rule.description, isNotEmpty, reason: '${rule.id} 缺少说明');
      }
      for (final rule in designCallRules) {
        expect(rule.hint, isNotEmpty, reason: '${rule.id} 缺少修复提示');
        expect(rule.description, isNotEmpty, reason: '${rule.id} 缺少说明');
      }
    });

    test('白名单条目唯一、指向存在的文件并写明原因', () {
      final keys = designAllowances.map((allowance) => allowance.key).toList();
      expect(keys.toSet().length, keys.length, reason: '白名单条目重复：$keys');
      final root = findPackageRoot();
      for (final allowance in designAllowances) {
        expect(
          allowance.reason.trim(),
          isNotEmpty,
          reason: '${allowance.key} 缺少原因',
        );
        expect(
          allowance.maxMatches,
          greaterThan(0),
          reason: '${allowance.key} 基线必须为正数',
        );
        expect(
          File('$root/${allowance.path}').existsSync(),
          isTrue,
          reason: '${allowance.key} 指向不存在的文件',
        );
        expect(
          ruleDescriptions.containsKey(allowance.ruleId) ||
              callRuleDescriptions.containsKey(allowance.ruleId),
          isTrue,
          reason: '${allowance.key} 引用了未知规则',
        );
      }
    });
  });

  group('lib/ 设计一致性门禁', () {
    test('没有未登记的设计违规', () {
      expect(
        result.violations,
        isEmpty,
        reason:
            '发现 ${result.violations.length} 处未登记的设计违规'
            '（新增违规必须修复，或在 designAllowances 中登记并写明原因）：\n'
            '${result.violations.map(describe).join('\n')}',
      );
    });

    test('白名单没有过期条目（修复后必须同步删除）', () {
      expect(
        result.staleAllowances.map((allowance) => allowance.key),
        isEmpty,
        reason:
            '以下白名单条目的实际匹配数已低于基线，请连同修复一起更新：\n'
            '${result.staleAllowances.map((allowance) => '  ${allowance.key}').join('\n')}',
      );
    });

    test('白名单没有指向已删除的文件', () {
      expect(
        result.danglingAllowances.map((allowance) => allowance.key),
        isEmpty,
        reason:
            '以下白名单条目指向已不存在的文件：\n'
            '${result.danglingAllowances.map((allowance) => '  ${allowance.key}').join('\n')}',
      );
    });
  });

  group('门禁自检', () {
    late Directory root;

    setUp(() {
      root = Directory.systemTemp.createTempSync('design-scan-');
      Directory('${root.path}/lib').createSync(recursive: true);
    });

    tearDown(() => root.deleteSync(recursive: true));

    void write(String name, String source) =>
        File('${root.path}/lib/$name').writeAsStringSync(source);

    DesignScanResult scan({List<DesignAllowance> allowances = const []}) =>
        scanDesignConsistency(
          lineRules: designLineRules,
          callRules: designCallRules,
          allowances: allowances,
          root: root.path,
        );

    test('非白名单文件新增 BorderRadius.circular 会被拦截并指出文件与规则', () {
      write('fresh_panel.dart', '''
import 'package:flutter/material.dart';

Widget build() => Container(
  decoration: BoxDecoration(borderRadius: BorderRadius.circular(8)),
);
''');

      final scanResult = scan();
      expect(scanResult.violations, isNotEmpty);
      expect(
        scanResult.violations.map((finding) => finding.ruleId),
        containsAll(<String>[
          'raw_circular_radius',
          'box_decoration_border_radius',
        ]),
      );
      expect(
        scanResult.violations.every(
          (finding) => finding.path == 'lib/fresh_panel.dart',
        ),
        isTrue,
      );
    });

    test('默认矩形拖拽代理、elevation 与裸颜色都会被拦截', () {
      write('drag_list.dart', '''
import 'package:flutter/material.dart';

Widget build() => ReorderableListView.builder(
  itemCount: 1,
  itemBuilder: (context, index) => const SizedBox(),
  onReorder: (oldIndex, newIndex) {},
);

Widget surface() => const Material(elevation: 6);

Widget scrim() => const ColoredBox(color: Colors.black54);
''');

      final ruleIds = scan().violations.map((finding) => finding.ruleId);
      expect(
        ruleIds,
        containsAll(<String>[
          'reorderable_missing_proxy_decorator',
          'elevation_shadow_nonzero',
          'bare_black_white_color',
        ]),
      );
    });

    test('注释与文案里的同名字符串不会误报', () {
      write('documented.dart', '''
import 'package:flutter/material.dart';

/// 历史上用过 `BorderRadius.circular(8)` 与 RoundedRectangleBorder。
const label = 'elevation: 6 / Colors.black';

Widget build() => const SizedBox();
''');

      expect(scan().violations, isEmpty);
    });

    test('白名单基线内的既有匹配不报，超出基线即失败', () {
      write('legacy.dart', '''
import 'package:flutter/material.dart';

Widget build() => Container(
  decoration: BoxDecoration(borderRadius: BorderRadius.circular(8)),
);
''');
      const allowances = <DesignAllowance>[
        DesignAllowance(
          ruleId: 'raw_circular_radius',
          path: 'lib/legacy.dart',
          maxMatches: 1,
          reason: '自检用基线',
        ),
        DesignAllowance(
          ruleId: 'box_decoration_border_radius',
          path: 'lib/legacy.dart',
          maxMatches: 1,
          reason: '自检用基线',
        ),
      ];

      expect(scan(allowances: allowances).violations, isEmpty);

      write('legacy.dart', '''
import 'package:flutter/material.dart';

Widget build() => Column(
  children: [
    Container(decoration: BoxDecoration(borderRadius: BorderRadius.circular(8))),
    Container(decoration: BoxDecoration(borderRadius: BorderRadius.circular(4))),
  ],
);
''');

      final grown = scan(allowances: allowances);
      expect(grown.violations, isNotEmpty);
      expect(
        grown.violations.map((finding) => finding.ruleId),
        contains('raw_circular_radius'),
      );
    });
  });
}
