/// One broken rule in one place.
class Violation {
  const Violation({required this.rule, required this.path, required this.line, required this.message, this.size = 1});

  /// The rule's key in `lib_guard.yaml`, for example `max_file_lines`.
  final String rule;

  /// Path from the project root, always with forward slashes.
  final String path;
  final int line;
  final String message;

  /// How bad it is (lines, parameters). Rules without a size use 1.
  final int size;

  @override
  String toString() => '$path:$line  $message  [$rule]';
}
