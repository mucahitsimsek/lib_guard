import 'package:yaml/yaml.dart';

import 'glob.dart';

/// Thrown when `lib_guard.yaml` contains something it should not.
class GuardConfigException implements Exception {
  const GuardConfigException(this.message);

  final String message;

  @override
  String toString() => 'lib_guard.yaml: $message';
}

/// A part of the codebase and what it may depend on.
class Layer {
  Layer({required this.name, required String path, this.mayImport = const {}, List<String> forbid = const []})
    : path = PathPattern(path),
      forbid = [for (final pattern in forbid) PathPattern(pattern)];

  final String name;
  final PathPattern path;

  /// Names of the other layers this one may import.
  final Set<String> mayImport;

  /// Import URIs this layer must not use, such as `package:flutter/**`.
  final List<PathPattern> forbid;
}

/// The size limits. One that is null is switched off.
class Limits {
  const Limits({this.fileLines = 400, this.functionLines = 60, this.parameters = 6});

  final int? fileLines;
  final int? functionLines;
  final int? parameters;
}

/// The rules to check.
class GuardConfig {
  GuardConfig({
    this.limits = const Limits(),
    this.onePublicWidgetPerFile = true,
    List<String> noPrivateWidgetsIn = const ['lib/**_page.dart', 'lib/**_screen.dart'],
    List<String> exclude = defaultExclude,
    this.layers = const [],
  }) : noPrivateWidgetsIn = [for (final p in noPrivateWidgetsIn) PathPattern(p)],
       exclude = [for (final p in exclude) PathPattern(p)];

  factory GuardConfig.parse(String source) {
    final Object? yaml;
    try {
      yaml = loadYaml(source);
    } on YamlException catch (error) {
      throw GuardConfigException(error.message);
    }
    if (yaml == null) return GuardConfig();
    if (yaml is! YamlMap) throw const GuardConfigException('expected a list of settings');
    return _ConfigReader(yaml).read();
  }

  /// Generated code is skipped unless `exclude` is set.
  static const defaultExclude = [
    'lib/**.g.dart',
    'lib/**.freezed.dart',
    'lib/**.gr.dart',
    'lib/**.mocks.dart',
    'lib/l10n/**',
    'lib/generated/**',
  ];

  final Limits limits;
  final bool onePublicWidgetPerFile;
  final List<PathPattern> noPrivateWidgetsIn;
  final List<PathPattern> exclude;
  final List<Layer> layers;
}

class _ConfigReader {
  _ConfigReader(this._yaml);

  static const _keys = {
    'max_file_lines',
    'max_function_lines',
    'max_parameters',
    'one_public_widget_per_file',
    'no_private_widgets_in',
    'exclude',
    'layers',
  };
  static const _layerKeys = {'path', 'may_import', 'forbid'};

  final YamlMap _yaml;

  GuardConfig read() {
    _rejectUnknown(_yaml, _keys, 'setting');
    final defaults = GuardConfig();
    return GuardConfig(
      limits: Limits(
        fileLines: _limit('max_file_lines', defaults.limits.fileLines),
        functionLines: _limit('max_function_lines', defaults.limits.functionLines),
        parameters: _limit('max_parameters', defaults.limits.parameters),
      ),
      onePublicWidgetPerFile: _flag('one_public_widget_per_file', defaults.onePublicWidgetPerFile),
      noPrivateWidgetsIn:
          _strings(_yaml, 'no_private_widgets_in') ?? [for (final p in defaults.noPrivateWidgetsIn) p.pattern],
      exclude: _strings(_yaml, 'exclude') ?? GuardConfig.defaultExclude,
      layers: _layers(),
    );
  }

  /// A number, `false` to switch the rule off, or [fallback] when the key is missing.
  int? _limit(String key, int? fallback) {
    if (!_yaml.containsKey(key)) return fallback;
    final value = _yaml[key];
    if (value == false) return null;
    if (value is int && value > 0) return value;
    throw GuardConfigException('$key must be a positive number or false');
  }

  bool _flag(String key, bool fallback) {
    final value = _yaml[key] ?? fallback;
    if (value is bool) return value;
    throw GuardConfigException('$key must be true or false');
  }

  List<String>? _strings(YamlMap map, String key) {
    final value = map[key];
    if (value == null) return null;
    if (value is YamlList && value.every((item) => item is String)) return value.cast<String>().toList();
    throw GuardConfigException('$key must be a list of texts');
  }

  List<Layer> _layers() {
    final value = _yaml['layers'];
    if (value == null) return const [];
    if (value is! YamlMap) throw const GuardConfigException('layers must map names to settings');
    final names = value.keys.cast<Object?>().map((key) => '$key').toSet();
    return [for (final MapEntry(:key, value: settings) in value.entries) _layer('$key', settings, names)];
  }

  Layer _layer(String name, Object? settings, Set<String> names) {
    if (settings is! YamlMap || settings['path'] is! String) {
      throw GuardConfigException('layer "$name" needs a path');
    }
    _rejectUnknown(settings, _layerKeys, 'setting in layer "$name"');
    final mayImport = (_strings(settings, 'may_import') ?? const []).toSet();
    for (final other in mayImport.difference(names)) {
      throw GuardConfigException('layer "$name" may import "$other", which is not a layer');
    }
    return Layer(
      name: name,
      path: settings['path'] as String,
      mayImport: mayImport,
      forbid: _strings(settings, 'forbid') ?? const [],
    );
  }

  static void _rejectUnknown(YamlMap map, Set<String> known, String what) {
    for (final key in map.keys) {
      if (!known.contains(key)) throw GuardConfigException('unknown $what "$key"');
    }
  }
}
