import 'dart:io';

import 'package:lib_guard/lib_guard.dart';
import 'package:path/path.dart' as p;

const _usage = '''
Checks the lib/ folder of a Dart or Flutter project.

Usage: dart run lib_guard [option]

  --create-baseline   Record today's violations, so only new ones fail.
  --shrink-baseline   Lower the baseline after you fixed something.
  --help              Show this text.''';

const _exitViolations = 1;
const _exitUsage = 64;

void main(List<String> arguments) {
  try {
    exitCode = _run(arguments);
  } on Exception catch (error) {
    stderr.writeln(error);
    exitCode = _exitUsage;
  }
}

int _run(List<String> arguments) {
  switch (arguments) {
    case []:
      return _check(Guard.load());
    case ['--create-baseline']:
      return _createBaseline(Guard.load());
    case ['--shrink-baseline']:
      return _shrinkBaseline(Guard.load());
    case ['--help']:
      stdout.writeln(_usage);
      return 0;
    default:
      stderr.writeln(_usage);
      return _exitUsage;
  }
}

int _check(Guard guard) {
  final report = guard.run();
  if (!report.isClean) {
    stdout.writeln(report.describe());
    stdout.writeln('\n${report.fresh.length} to fix, ${report.stale.length} baseline entries to lower.');
    return _exitViolations;
  }
  final known = guard.baseline.length;
  stdout.writeln(known == 0 ? 'All clear.' : 'Nothing new. The baseline still has $known entries.');
  return 0;
}

int _createBaseline(Guard guard) {
  final file = File(p.join(guard.root, Guard.baselineName));
  if (file.existsSync()) {
    stderr.writeln('${file.path} already exists. Fix the violations or use --shrink-baseline.');
    return _exitUsage;
  }
  return _write(file, guard.run().all);
}

int _shrinkBaseline(Guard guard) {
  final report = guard.run();
  if (report.fresh.isNotEmpty) {
    stdout.writeln(report.describe());
    stderr.writeln('\nFix the new violations first. The baseline can only shrink.');
    return _exitViolations;
  }
  return _write(File(p.join(guard.root, Guard.baselineName)), report.all);
}

int _write(File file, List<Violation> violations) {
  final baseline = Baseline.of(violations);
  file.writeAsStringSync(baseline.toJson());
  stdout.writeln('Wrote ${file.path} with ${baseline.length} entries.');
  return 0;
}
