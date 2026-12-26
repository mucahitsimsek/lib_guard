import 'package:analyzer/dart/analysis/features.dart';
import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/source/line_info.dart';

/// A parsed Dart file. Only its own text is read, so no build or pub get is needed.
class SourceFile {
  factory SourceFile.parse(String path, String content) {
    final result = parseString(
      content: content,
      featureSet: FeatureSet.latestLanguageVersion(),
      throwIfDiagnostics: false,
    );
    return SourceFile._(path, content, result.unit, result.lineInfo);
  }

  SourceFile._(this.path, String content, this.unit, this._lines)
    : lineCount = content.isEmpty ? 0 : '\n'.allMatches(content).length + (content.endsWith('\n') ? 0 : 1);

  final String path;
  final CompilationUnit unit;
  final int lineCount;
  final LineInfo _lines;

  int lineAt(int offset) => _lines.getLocation(offset).lineNumber;

  /// How many lines the text between two offsets covers.
  int linesBetween(int start, int end) => lineAt(end) - lineAt(start) + 1;
}
