import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import '../source_file.dart';
import '../violation.dart';
import 'rule.dart';

class FileLengthRule implements Rule {
  const FileLengthRule(this.limit);

  final int limit;

  @override
  Iterable<Violation> check(SourceFile file) => [
    if (file.lineCount > limit)
      Violation(
        rule: 'max_file_lines',
        path: file.path,
        line: 1,
        message: '${file.lineCount} lines, the limit is $limit',
        size: file.lineCount,
      ),
  ];
}

class FunctionLengthRule implements Rule {
  const FunctionLengthRule(this.limit);

  final int limit;

  @override
  Iterable<Violation> check(SourceFile file) {
    final found = <Violation>[];
    file.unit.accept(
      _DeclarationVisitor((name, node, _) {
        final start = node.firstTokenAfterCommentAndMetadata.offset;
        final length = file.linesBetween(start, node.end);
        if (length <= limit) return;
        found.add(
          Violation(
            rule: 'max_function_lines',
            path: file.path,
            line: file.lineAt(start),
            message: '$name is $length lines, the limit is $limit',
            size: length,
          ),
        );
      }),
    );
    return found;
  }
}

class ParameterCountRule implements Rule {
  const ParameterCountRule(this.limit);

  final int limit;

  @override
  Iterable<Violation> check(SourceFile file) {
    final found = <Violation>[];
    file.unit.accept(
      _DeclarationVisitor((name, node, parameters) {
        final count = parameters?.parameters.length ?? 0;
        if (count <= limit) return;
        found.add(
          Violation(
            rule: 'max_parameters',
            path: file.path,
            line: file.lineAt(node.firstTokenAfterCommentAndMetadata.offset),
            message: '$name takes $count parameters, the limit is $limit',
            size: count,
          ),
        );
      }),
    );
    return found;
  }
}

typedef _OnDeclaration = void Function(String name, AnnotatedNode node, FormalParameterList? parameters);

/// Visits every named function, method and constructor, local functions included.
class _DeclarationVisitor extends RecursiveAstVisitor<void> {
  _DeclarationVisitor(this._onDeclaration);

  final _OnDeclaration _onDeclaration;

  @override
  void visitFunctionDeclaration(FunctionDeclaration node) {
    _onDeclaration(node.name.lexeme, node, node.functionExpression.parameters);
    super.visitFunctionDeclaration(node);
  }

  @override
  void visitMethodDeclaration(MethodDeclaration node) {
    _onDeclaration(node.name.lexeme, node, node.parameters);
    super.visitMethodDeclaration(node);
  }

  @override
  void visitConstructorDeclaration(ConstructorDeclaration node) {
    _onDeclaration(node.name?.lexeme ?? 'The constructor', node, node.parameters);
    super.visitConstructorDeclaration(node);
  }
}
