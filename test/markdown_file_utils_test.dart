import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:md_editor/core/markdown_file_utils.dart';

void main() {
  group('isMarkdownFileName', () {
    test('accepts .md, .MD, .markdown, and .MARKDOWN case-insensitively', () {
      expect(isMarkdownFileName('notes.md'), isTrue);
      expect(isMarkdownFileName('README.MD'), isTrue);
      expect(isMarkdownFileName('guide.markdown'), isTrue);
      expect(isMarkdownFileName('Guide.MARKDOWN'), isTrue);
      expect(isMarkdownFileName('  draft.Md  '), isTrue);
    });

    test('rejects non-markdown and extensionless filenames', () {
      expect(isMarkdownFileName('notes.txt'), isFalse);
      expect(isMarkdownFileName('report.pdf'), isFalse);
      expect(isMarkdownFileName('README'), isFalse);
      expect(isMarkdownFileName(''), isFalse);
      expect(isMarkdownFileName('.md'), isFalse);
    });
  });

  group('buildCopyFileName & findUniqueCopyPath', () {
    test('generates _copy and _copy_N filenames cleanly', () {
      expect(buildCopyFileName('notes.md'), 'notes_copy.md');
      expect(buildCopyFileName('notes.md', copyIndex: 1), 'notes_copy_1.md');
      expect(buildCopyFileName('notes.md', copyIndex: 2), 'notes_copy_2.md');
      expect(buildCopyFileName('README'), 'README_copy.md');
      expect(buildCopyFileName('doc.txt'), 'doc_copy.txt');
    });

    test('finds first available copy path in real temp directory', () async {
      final tempDir = await Directory.systemTemp.createTemp('md_copy_test_');
      try {
        final first = await findUniqueCopyPath(tempDir.path, 'notes.md');
        expect(first, endsWith('notes_copy.md'));
        await File(first!).writeAsString('v1');

        final second = await findUniqueCopyPath(tempDir.path, 'notes.md');
        expect(second, endsWith('notes_copy_1.md'));
        await File(second!).writeAsString('v2');

        final third = await findUniqueCopyPath(tempDir.path, 'notes.md');
        expect(third, endsWith('notes_copy_2.md'));
      } finally {
        await tempDir.delete(recursive: true);
      }
    });

    test('respects bounded maxAttempts cap and returns null when exhausted', () async {
      var checks = 0;
      final result = await findUniqueCopyPath(
        '/tmp/fake',
        'notes.md',
        maxAttempts: 5,
        fileExists: (_) async {
          checks++;
          return true;
        },
      );
      expect(result, isNull);
      expect(checks, 6); // _copy + _copy_1 .. _copy_5
    });
  });

  group('isAppCachePath', () {
    test('detects cache directories and leaves user storage paths alone', () {
      expect(
        isAppCachePath('/data/user/0/com.tomeshmandle.md_editor/cache/file_picker/notes.md'),
        isTrue,
      );
      expect(
        isAppCachePath('/storage/emulated/0/Documents/notes.md'),
        isFalse,
      );
    });
  });

  group('decodeMarkdownBytes', () {
    test('decodes valid UTF-8, empty bytes, and malformed byte sequences without throwing', () {
      expect(decodeMarkdownBytes([]), '');
      expect(decodeMarkdownBytes('# Hello'.codeUnits), '# Hello');

      // Malformed UTF-8 / Windows-1252 bytes should not throw FormatException.
      final malformed = [0x48, 0x69, 0x20, 0xFF, 0xFE, 0x93, 0x80];
      final decoded = decodeMarkdownBytes(malformed);
      expect(decoded, startsWith('Hi '));
      expect(decoded, contains('\uFFFD'));
    });
  });
}
