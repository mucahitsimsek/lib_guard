import 'package:analyzer/dart/ast/ast.dart';

import '../glob.dart';
import '../source_file.dart';
import '../violation.dart';
import 'rule.dart';

const _widgetBases = {
  'StatelessWidget',
  'StatefulWidget',
  'ConsumerWidget',
  'ConsumerStatefulWidget',
  'HookWidget',
  'HookConsumerWidget',
};

Iterable<(String, int)> _widgetsIn(SourceFile file) sync* {
  for (final node in file.unit.declarations.whereType<ClassDeclaration>()) {
    if (!_widgetBases.contains(node.extendsClause?.superclass.name.lexeme)) continue;
    // The class name is the token after `class`; it reads the same in every analyzer version.
    final name = node.classKeyword.next!;
    yield (name.lexeme, file.lineAt(name.offset));
  }
}

class OnePublicWidgetRule implements Rule {
  const OnePublicWidgetRule();

  @override
  Iterable<Violation> check(SourceFile file) => [
    for (final (name, line) in _widgetsIn(file).where((widget) => !widget.$1.startsWith('_')).skip(1))
      Violation(
        rule: 'one_public_widget_per_file',
        path: file.path,
        line: line,
        message: '$name is another public widget, move it to its own file',
      ),
  ];
}

class PrivateWidgetRule implements Rule {
  const PrivateWidgetRule(this.paths);

  final List<PathPattern> paths;

  @override
  Iterable<Violation> check(SourceFile file) => [
    if (paths.any((pattern) => pattern.matches(file.path)))
      for (final (name, line) in _widgetsIn(file).where((widget) => widget.$1.startsWith('_')))
        Violation(
          rule: 'no_private_widgets_in',
          path: file.path,
          line: line,
          message: '$name is a private widget in a page, move it to its own file',
        ),
  ];
}
