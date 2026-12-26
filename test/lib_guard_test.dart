import 'dart:io';

import 'package:lib_guard/lib_guard.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory root;

  setUp(() {
    root = Directory.systemTemp.createTempSync('lib_guard_test');
    File(p.join(root.path, 'pubspec.yaml')).writeAsStringSync('name: shop\n');
  });
  tearDown(() => root.deleteSync(recursive: true));

  void write(String path, String content) => File(p.join(root.path, path))
    ..createSync(recursive: true)
    ..writeAsStringSync(content);

  List<String> found(GuardConfig config) => [
    for (final v in Guard(root: root.path, config: config).run().all) '${v.rule} ${v.path}:${v.line}',
  ];

  group('sizes', () {
    test('a file over the limit is reported, one at the limit is not', () {
      write('lib/long.dart', '// a\n// b\n// c\n');
      write('lib/fits.dart', '// a\n// b');
      expect(found(GuardConfig(limits: const Limits(fileLines: 2))), ['max_file_lines lib/long.dart:1']);
    });

    test('doc comments do not count towards function length', () {
      write('lib/a.dart', '/// One.\n/// Two.\nvoid short() {\n}\n\nvoid long() {\n  print(1);\n}\n');
      expect(found(GuardConfig(limits: const Limits(functionLines: 2))), ['max_function_lines lib/a.dart:6']);
    });

    test('parameters are counted in constructors, methods and local functions', () {
      write('lib/a.dart', '''
class A {
  A(int a, {int? b, int? c});
  void m(int a, Map<String, int> b) {
    void inner(int a, int b, int c) {}
  }
}
''');
      expect(found(GuardConfig(limits: const Limits(parameters: 2))), [
        'max_parameters lib/a.dart:2',
        'max_parameters lib/a.dart:4',
      ]);
    });
  });

  group('widgets', () {
    const twoWidgets = 'class A extends StatelessWidget {}\nclass B extends StatefulWidget {}\nclass C {}\n';

    test('a second public widget is reported', () {
      write('lib/a.dart', twoWidgets);
      expect(found(GuardConfig()), ['one_public_widget_per_file lib/a.dart:2']);
    });

    test('private widgets are only reported in pages', () {
      const source = 'class A extends StatelessWidget {}\nclass _B extends StatelessWidget {}\n';
      write('lib/home_page.dart', source);
      write('lib/card.dart', source);
      expect(found(GuardConfig()), ['no_private_widgets_in lib/home_page.dart:2']);
    });
  });

  group('layers', () {
    final config = GuardConfig.parse('''
layers:
  ui: {path: lib/ui/**, may_import: [domain]}
  domain: {path: lib/domain/**, forbid: ['package:flutter/**']}
''');

    test('relative and package imports are followed', () {
      write('lib/ui/page.dart', "import '../domain/cart.dart';\n");
      write(
        'lib/domain/cart.dart',
        "import '../ui/page.dart';\nimport 'package:shop/ui/page.dart';\nimport 'dart:io';\n",
      );
      expect(found(config), ['layers lib/domain/cart.dart:1', 'layers lib/domain/cart.dart:2']);
    });

    test('forbidden packages are reported', () {
      write('lib/domain/cart.dart', "import 'package:flutter/material.dart';\n");
      expect(found(config), ['layers lib/domain/cart.dart:1']);
    });
  });

  test('generated files are skipped', () {
    write('lib/a.g.dart', '// a\n// b\n');
    expect(found(GuardConfig(limits: const Limits(fileLines: 1))), isEmpty);
  });

  group('baseline', () {
    GuardReport runWith(Baseline baseline) => Guard(
      root: root.path,
      config: GuardConfig(limits: const Limits(fileLines: 2)),
      baseline: baseline,
    ).run();

    test('tolerates known debt, fails when it grows, asks to lower it when it shrinks', () {
      write('lib/a.dart', '// 1\n// 2\n// 3\n// 4\n');
      final baseline = Baseline.fromJson(Baseline.of(runWith(Baseline.empty).all).toJson());
      expect(runWith(baseline).isClean, isTrue);

      write('lib/a.dart', '// 1\n// 2\n// 3\n// 4\n// 5\n');
      expect(runWith(baseline).fresh, hasLength(1));

      write('lib/a.dart', '// 1\n// 2\n// 3\n');
      expect(runWith(baseline).stale, ['max_file_lines lib/a.dart']);

      write('lib/a.dart', '// 1\n');
      expect(runWith(baseline).stale, ['max_file_lines lib/a.dart']);
    });
  });

  group('config', () {
    test('false switches a limit off', () {
      expect(GuardConfig.parse('max_file_lines: false').limits.fileLines, isNull);
    });

    test('mistakes are explained', () {
      for (final source in [
        'max_fil_lines: 3',
        'max_parameters: many',
        'layers: {ui: {path: a, may_import: [x]}}',
        '- a',
      ]) {
        expect(() => GuardConfig.parse(source), throwsA(isA<GuardConfigException>()), reason: source);
      }
    });
  });

  test('this package follows its own rules', () {
    final report = Guard.load().run();
    expect(report.isClean, isTrue, reason: report.describe());
  });
}
