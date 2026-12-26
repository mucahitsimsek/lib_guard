# lib_guard

Keeps a Dart or Flutter codebase tidy. It fails your tests when a file grows too long, a function does too much, a page hides private widgets, or a layer imports something it shouldn't.

It reads source code only, so it needs no build step and no code generation.

```
$ dart run lib_guard
lib/home/home_page.dart:1  612 lines, the limit is 400  [max_file_lines]
lib/domain/cart.dart:3  domain must not import ui (lib/ui/cart_page.dart)  [layers]

2 to fix, 0 baseline entries to lower.
```

## Install

```yaml
dev_dependencies:
  lib_guard:
    git: https://github.com/mucahitsimsek/lib_guard
```

Then run `dart run lib_guard`. It exits with 1 when something is wrong, so it works in CI as it is.

You can also run it with your other tests:

```dart
import 'package:lib_guard/lib_guard.dart';
import 'package:test/test.dart';

void main() {
  test('structure', () {
    final report = Guard.load().run();
    expect(report.isClean, isTrue, reason: report.describe());
  });
}
```

In a Flutter project, import `package:flutter_test/flutter_test.dart` instead.

## Rules

Everything works without a config file. To change something, add `lib_guard.yaml` next to your `pubspec.yaml`:

```yaml
max_file_lines: 400        # a number, or false to switch it off
max_function_lines: 60     # functions, methods and constructors
max_parameters: 6

one_public_widget_per_file: true
no_private_widgets_in:
  - "lib/**_page.dart"
  - "lib/**_screen.dart"

exclude:                   # replaces the default list of generated files
  - "lib/**.g.dart"
  - "lib/data/song_table.dart"

layers:
  ui:
    path: "lib/ui/**"
    may_import: [state, domain]
  state:
    path: "lib/state/**"
    may_import: [domain]
  domain:
    path: "lib/domain/**"
    forbid: ["package:flutter/**"]
```

In patterns, `*` stays within one folder and `**` matches anything.

A layer can always import itself. Files that match no layer are not checked. If a file matches two layers, the first one counts.

## Existing projects

You don't have to fix everything on day one. Record what is there now:

```
dart run lib_guard --create-baseline
```

This writes `lib_guard_baseline.json`. From then on:

- a new violation fails,
- an old one that gets worse fails,
- an old one that gets better also fails, until you run `dart run lib_guard --shrink-baseline`.

So the list can only get shorter. The tool won't add new violations to it.

## Limits

- Only files under `lib/` are checked.
- Widgets are recognised by the class they extend directly: Flutter's own, plus the Riverpod and Hooks ones. A widget that extends your own base class is not counted.
- Conditional imports are checked by their main path only.

## License

MIT
