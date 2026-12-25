import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

/// Supported Markdown file extensions (lowercase, including leading dot).
const Set<String> supportedMarkdownExtensions = {'.md', '.markdown'};

/// Returns `true` when [fileName] has a `.md` or `.markdown` extension
/// (case-insensitive).
bool isMarkdownFileName(String fileName) {
  final ext = p.extension(fileName.trim()).toLowerCase();
  return supportedMarkdownExtensions.contains(ext);
}

/// Decodes raw file [bytes] as UTF-8, replacing malformed byte sequences
/// instead of throwing [FormatException].
String decodeMarkdownBytes(List<int> bytes) {
  return utf8.decode(bytes, allowMalformed: true);
}

/// Returns `true` if [filePath] appears to live inside an application cache
/// directory (such as `file_picker`'s private Android cache copy).
bool isAppCachePath(String filePath) {
  final segments = p.split(p.normalize(filePath));
  return segments.any((segment) => segment.toLowerCase() == 'cache');
}

/// Builds a copy filename for [originalName].
///
/// Examples:
/// - `notes.md` (`copyIndex: null`) -> `notes_copy.md`
/// - `notes.md` (`copyIndex: 1`) -> `notes_copy_1.md`
/// - `README` (`copyIndex: null`) -> `README_copy.md`
String buildCopyFileName(String originalName, {int? copyIndex}) {
  final trimmed = originalName.trim();
  final rawExt = p.extension(trimmed);
  final ext = rawExt.isNotEmpty ? rawExt : '.md';
  final rawBase = p.basenameWithoutExtension(trimmed);
  final base = rawBase.isNotEmpty ? rawBase : 'document';
  final suffix = (copyIndex == null || copyIndex <= 0)
      ? '_copy'
      : '_copy_$copyIndex';
  return '$base$suffix$ext';
}

/// Finds an unused copy path inside [directoryPath] using a bounded attempt cap.
///
/// Returns `null` if all candidate filenames from `_copy` through
/// `_copy_$maxAttempts` already exist.
Future<String?> findUniqueCopyPath(
  String directoryPath,
  String originalName, {
  int maxAttempts = 1000,
  Future<bool> Function(String path)? fileExists,
}) async {
  final existsCheck = fileExists ?? (String path) => File(path).exists();

  final firstCandidate = p.join(directoryPath, buildCopyFileName(originalName));
  if (!await existsCheck(firstCandidate)) {
    return firstCandidate;
  }

  for (var count = 1; count <= maxAttempts; count++) {
    final candidate = p.join(
      directoryPath,
      buildCopyFileName(originalName, copyIndex: count),
    );
    if (!await existsCheck(candidate)) {
      return candidate;
    }
  }

  return null;
}
