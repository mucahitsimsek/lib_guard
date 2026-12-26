import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:yaml/yaml.dart';

import 'baseline.dart';
import 'config.dart';
import 'rules/layer_rule.dart';
import 'rules/rule.dart';
import 'rules/size_rules.dart';
import 'rules/widget_rules.dart';
import 'source_file.dart';
import 'violation.dart';

/// The result of one run.
class GuardReport {
  const GuardReport({required this.all, required this.fresh, required this.stale});

  /// Everything found, including what the baseline tolerates.
  final List<Violation> all;

  /// Violations that must be fixed now.
  final List<Violation> fresh;

  /// Baseline entries that improved and must be lowered.
  final List<String> stale;

  bool get isClean => fresh.isEmpty && stale.isEmpty;

  /// Readable text for a failing test or the terminal.
  String describe() => [
    ...fresh.map((violation) => '$violation'),
    for (final entry in stale) '$entry improved, run: dart run lib_guard --shrink-baseline',
  ].join('\n');
}

/// Checks the `lib/` folder of one project.
class Guard {
  Guard({required this.root, required this.config, this.baseline = Baseline.empty});

  /// Reads `lib_guard.yaml` and the baseline from [root]; both are optional.
  factory Guard.load([String root = '.']) {
    final configFile = File(p.join(root, configName));
    final baselineFile = File(p.join(root, baselineName));
    return Guard(
      root: root,
      config: configFile.existsSync() ? GuardConfig.parse(configFile.readAsStringSync()) : GuardConfig(),
      baseline: baselineFile.existsSync() ? Baseline.fromJson(baselineFile.readAsStringSync()) : Baseline.empty,
    );
  }

  static const configName = 'lib_guard.yaml';
  static const baselineName = 'lib_guard_baseline.json';

  final String root;
  final GuardConfig config;
  final Baseline baseline;

  GuardReport run() {
    final rules = _rules();
    final all = [for (final file in _files()) ...rules.expand((rule) => rule.check(file))];
    return GuardReport(all: all, fresh: baseline.newIn(all), stale: baseline.staleFor(all));
  }

  List<Rule> _rules() => [
    if (config.limits.fileLines case final limit?) FileLengthRule(limit),
    if (config.limits.functionLines case final limit?) FunctionLengthRule(limit),
    if (config.limits.parameters case final limit?) ParameterCountRule(limit),
    if (config.onePublicWidgetPerFile) const OnePublicWidgetRule(),
    PrivateWidgetRule(config.noPrivateWidgetsIn),
    if (config.layers.isNotEmpty) LayerRule(config.layers, _packageName()),
  ];

  Iterable<SourceFile> _files() sync* {
    final lib = Directory(p.join(root, 'lib'));
    if (!lib.existsSync()) throw FileSystemException('No lib folder here', lib.path);
    final paths = [
      for (final entity in lib.listSync(recursive: true))
        if (entity is File && entity.path.endsWith('.dart'))
          p.posix.joinAll(p.split(p.relative(entity.path, from: root))),
    ]..sort();
    for (final path in paths) {
      if (config.exclude.any((pattern) => pattern.matches(path))) continue;
      yield SourceFile.parse(path, File(p.join(root, path)).readAsStringSync());
    }
  }

  String _packageName() {
    final Object? pubspec = loadYaml(File(p.join(root, 'pubspec.yaml')).readAsStringSync());
    if (pubspec case {'name': final String name}) return name;
    throw const FormatException('pubspec.yaml has no name');
  }
}
