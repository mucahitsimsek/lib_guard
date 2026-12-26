import 'dart:convert';

import 'violation.dart';

typedef _Debt = ({int count, int worst});

/// Known problems in an existing codebase. They are tolerated, but may only get smaller.
class Baseline {
  const Baseline._(this._debts);

  factory Baseline.of(Iterable<Violation> violations) {
    final debts = <String, _Debt>{};
    for (final violation in violations) {
      final before = debts[_keyOf(violation)];
      final worst = before == null || violation.size > before.worst ? violation.size : before.worst;
      debts[_keyOf(violation)] = (count: (before?.count ?? 0) + 1, worst: worst);
    }
    return Baseline._(debts);
  }

  factory Baseline.fromJson(String source) {
    final Object? json = jsonDecode(source);
    if (json is! Map<String, Object?>) throw const FormatException('The baseline must be a JSON object');
    return Baseline._({for (final MapEntry(:key, :value) in json.entries) key: _readDebt(key, value)});
  }

  static _Debt _readDebt(String key, Object? value) => switch (value) {
    {'count': final int count, 'worst': final int worst} => (count: count, worst: worst),
    _ => throw FormatException('Unreadable baseline entry "$key"'),
  };

  static const empty = Baseline._({});

  final Map<String, _Debt> _debts;

  static String _keyOf(Violation violation) => '${violation.rule} ${violation.path}';

  int get length => _debts.length;

  /// Violations that are not covered: new ones, and old ones that grew.
  List<Violation> newIn(List<Violation> violations) {
    final now = Baseline.of(violations)._debts;
    return [
      for (final violation in violations)
        if (!_covers(_keyOf(violation), now)) violation,
    ];
  }

  bool _covers(String key, Map<String, _Debt> now) {
    final allowed = _debts[key];
    final current = now[key]!;
    return allowed != null && current.count <= allowed.count && current.worst <= allowed.worst;
  }

  /// Entries that are better than recorded, so the baseline must be lowered.
  List<String> staleFor(List<Violation> violations) {
    final now = Baseline.of(violations)._debts;
    return [
      for (final MapEntry(:key, value: allowed) in _debts.entries)
        if (_improved(allowed, now[key])) key,
    ];
  }

  static bool _improved(_Debt allowed, _Debt? current) =>
      current == null || current.count < allowed.count || current.worst < allowed.worst;

  String toJson() {
    final keys = _debts.keys.toList()..sort();
    final json = {
      for (final key in keys) key: {'count': _debts[key]!.count, 'worst': _debts[key]!.worst},
    };
    return '${const JsonEncoder.withIndent('  ').convert(json)}\n';
  }
}
