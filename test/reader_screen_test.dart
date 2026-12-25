import 'dart:convert';
import 'dart:io';

// Kept on material.dart for flutter_markdown_plus / ReaderScreen test coverage.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_highlight/flutter_highlight.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:md_editor/core/constants.dart';
import 'package:md_editor/screens/reader_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ReaderScreen Phase 5 UI & Markdown rendering', () {
    testWidgets('renders empty state when file content is empty', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: ReaderScreen(
            fileName: 'empty.md',
            initialBytes: Uint8List(0),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('This file is empty.'), findsOneWidget);
    });

    testWidgets(
      'switches Preview <-> Edit cleanly, dismisses focus on Preview, and updates preview text',
      (tester) async {
        final bytes = Uint8List.fromList(utf8.encode('# Initial Heading'));

        await tester.pumpWidget(
          MaterialApp(
            home: ReaderScreen(
              fileName: 'sample.md',
              initialBytes: bytes,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Initial Heading'), findsOneWidget);

        // Switch to Edit mode.
        await tester.tap(find.text('Edit'));
        await tester.pumpAndSettle();

        final textFieldFinder = find.byType(TextField);
        expect(textFieldFinder, findsOneWidget);
        final editable = tester.widget<TextField>(textFieldFinder);
        expect(editable.focusNode?.hasFocus, isTrue);

        await tester.enterText(textFieldFinder, '# Updated Heading');
        await tester.pump();

        // Switch back to Preview mode and verify focus is dismissed and text updates.
        await tester.tap(find.text('Preview'));
        await tester.pumpAndSettle();

        expect(editable.focusNode?.hasFocus, isFalse);
        expect(find.text('Updated Heading'), findsOneWidget);
      },
    );

    testWidgets(
      'renders inline code and fenced code blocks with and without language tags without throwing',
      (tester) async {
        const markdown = '''
# Code Sample

Here is a long paragraph containing `inline_code_snippet` that should wrap naturally across multiple lines without overflowing on narrow mobile viewports.

```dart
void main() {
  print('hello');
}
```

```python   
def greet():
    return "hi"
```

```
plain untagged block   
```

```
```
''';

        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(
              useMaterial3: true,
              brightness: Brightness.light,
              scaffoldBackgroundColor: AppColors.lightBg,
            ),
            home: ReaderScreen(
              fileName: 'code.md',
              initialBytes: Uint8List.fromList(utf8.encode(markdown)),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // First visible blocks render via HighlightView without throwing.
        final initialHighlightViews = tester
            .widgetList<HighlightView>(find.byType(HighlightView))
            .toList();
        expect(initialHighlightViews.length, greaterThanOrEqualTo(3));
        expect(initialHighlightViews[0].language, 'dart');
        expect(initialHighlightViews[1].language, 'python');
        expect(initialHighlightViews[2].language, 'plaintext');

        // HighlightView root background aligns with AppColors.lightCodeBg.
        expect(
          initialHighlightViews[0].theme['root']?.backgroundColor,
          AppColors.lightCodeBg,
        );

        // Scroll to the bottom to verify the 4th (empty) fenced code block renders cleanly too.
        await tester.drag(find.byType(ListView), const Offset(0, -400));
        await tester.pumpAndSettle();
        final scrolledHighlightViews = tester
            .widgetList<HighlightView>(find.byType(HighlightView))
            .toList();
        expect(scrolledHighlightViews.last.language, 'plaintext');
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'handles link tap offline by copying URL and showing SnackBar',
      (tester) async {
        String? clipboardText;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            final args = call.arguments as Map<dynamic, dynamic>;
            clipboardText = args['text'] as String?;
          }
          return null;
        });
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(SystemChannels.platform, null);
        });

        await tester.pumpWidget(
          MaterialApp(
            home: ReaderScreen(
              fileName: 'links.md',
              initialBytes: Uint8List.fromList(
                utf8.encode('[Open Docs](https://example.com/docs)'),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Open Docs'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(clipboardText, 'https://example.com/docs');
        expect(find.text('Copied link: https://example.com/docs'), findsOneWidget);
      },
    );

    testWidgets('saves copy to non-cache parent directory and increments name', (
      tester,
    ) async {
      late Directory tempDir;
      late File original;
      await tester.runAsync(() async {
        tempDir = await Directory.systemTemp.createTemp('reader_save_test_');
        original = File('${tempDir.path}/notes.md');
        await original.writeAsString('# Original');
      });

      try {
        await tester.pumpWidget(
          MaterialApp(
            home: ReaderScreen(
              filePath: original.path,
              fileName: 'notes.md',
            ),
          ),
        );
        await tester.pump();
        for (var i = 0;
            i < 40 &&
                find.byType(CircularProgressIndicator).evaluate().isNotEmpty;
            i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 25)),
          );
          await tester.pump();
        }
        await tester.pumpAndSettle();

        expect(find.text('Original'), findsOneWidget);

        await tester.tap(find.text('Save Edits as Copy'));
        await tester.pump();
        for (var i = 0;
            i < 40 && find.text('Saved as notes_copy.md').evaluate().isEmpty;
            i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 25)),
          );
          await tester.pump(const Duration(milliseconds: 50));
        }

        expect(find.text('Saved as notes_copy.md'), findsOneWidget);
        expect(File('${tempDir.path}/notes_copy.md').existsSync(), isTrue);

        await tester.tap(find.text('Save Edits as Copy'));
        await tester.pump();
        for (var i = 0;
            i < 40 && find.text('Saved as notes_copy_1.md').evaluate().isEmpty;
            i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 25)),
          );
          await tester.pump(const Duration(milliseconds: 50));
        }

        expect(find.text('Saved as notes_copy_1.md'), findsOneWidget);
        expect(File('${tempDir.path}/notes_copy_1.md').existsSync(), isTrue);
      } finally {
        await tester.runAsync(() => tempDir.delete(recursive: true));
      }
    });
  });
}
