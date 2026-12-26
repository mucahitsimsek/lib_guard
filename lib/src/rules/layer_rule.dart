import 'package:analyzer/dart/ast/ast.dart';
import 'package:path/path.dart' as p;

import '../config.dart';
import '../source_file.dart';
import '../violation.dart';
import 'rule.dart';

/// Checks imports and exports against the layers. The first layer that matches a path owns it.
class LayerRule implements Rule {
  const LayerRule(this.layers, this.packageName);

  final List<Layer> layers;
  final String packageName;

  @override
  Iterable<Violation> check(SourceFile file) sync* {
    final layer = _layerOf(file.path);
    if (layer == null) return;
    for (final directive in file.unit.directives.whereType<NamespaceDirective>()) {
      final uri = directive.uri.stringValue;
      final problem = uri == null ? null : _problem(layer, file.path, uri);
      if (problem == null) continue;
      yield Violation(rule: 'layers', path: file.path, line: file.lineAt(directive.offset), message: problem);
    }
  }

  String? _problem(Layer layer, String from, String uri) {
    if (layer.forbid.any((pattern) => pattern.matches(uri))) return '${layer.name} must not import $uri';
    final target = _projectPath(from, uri);
    final other = target == null ? null : _layerOf(target);
    if (other == null || other == layer || layer.mayImport.contains(other.name)) return null;
    return '${layer.name} must not import ${other.name} ($target)';
  }

  Layer? _layerOf(String path) {
    for (final layer in layers) {
      if (layer.path.matches(path)) return layer;
    }
    return null;
  }

  /// The imported file as a path in this project, or null when it lives elsewhere.
  String? _projectPath(String from, String uri) {
    final own = 'package:$packageName/';
    if (uri.startsWith(own)) return 'lib/${uri.substring(own.length)}';
    if (Uri.parse(uri).hasScheme) return null;
    return p.posix.normalize(p.posix.join(p.posix.dirname(from), uri));
  }
}
