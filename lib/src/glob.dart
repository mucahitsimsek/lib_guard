/// A small path pattern: `**` matches anything, `*` anything within one folder.
class PathPattern {
  PathPattern(this.pattern) : _regExp = RegExp('^${_toRegExp(pattern)}\$');

  final String pattern;
  final RegExp _regExp;

  bool matches(String path) => _regExp.hasMatch(path);

  static String _toRegExp(String pattern) =>
      pattern.split('**').map((part) => part.split('*').map(RegExp.escape).join('[^/]*')).join('.*');
}
