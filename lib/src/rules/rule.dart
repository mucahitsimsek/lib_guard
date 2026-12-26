import '../source_file.dart';
import '../violation.dart';

/// Looks at one file at a time and reports what is wrong with it.
abstract interface class Rule {
  Iterable<Violation> check(SourceFile file);
}
