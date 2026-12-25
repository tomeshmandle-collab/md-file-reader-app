import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
// Kept on material.dart for flutter_markdown_plus ThemeData compatibility.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_highlight/flutter_highlight.dart';
import 'package:flutter_highlight/themes/atom-one-light.dart';
import 'package:flutter_highlight/themes/atom-one-dark.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:md_editor/core/constants.dart';
import 'package:md_editor/core/markdown_file_utils.dart';
import 'package:md_editor/core/theme_manager.dart';

class ReaderScreen extends StatefulWidget {
  final String? filePath;
  final String fileName;
  final Uint8List? initialBytes;

  const ReaderScreen({
    super.key,
    this.filePath,
    required this.fileName,
    this.initialBytes,
  });

  @override
  State<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends State<ReaderScreen> {
  late TextEditingController _editController;
  late ScrollController _previewScrollController;
  late ScrollController _editScrollController;
  late FocusNode _editFocusNode;

  bool _isLoading = true;
  bool _isSaving = false;
  bool _isPreviewMode = true;

  @override
  void initState() {
    super.initState();
    _editController = TextEditingController();
    _previewScrollController = ScrollController();
    _editScrollController = ScrollController();
    _editFocusNode = FocusNode();
    _loadFile();
  }

  @override
  void dispose() {
    _editController.dispose();
    _previewScrollController.dispose();
    _editScrollController.dispose();
    _editFocusNode.dispose();
    super.dispose();
  }

  Future<void> _loadFile() async {
    setState(() {
      _isLoading = true;
    });
    try {
      if (widget.initialBytes != null) {
        final content = decodeMarkdownBytes(widget.initialBytes!);
        if (!mounted) return;
        setState(() {
          _editController.text = content;
        });
      } else if (widget.filePath != null && widget.filePath!.isNotEmpty) {
        final file = File(widget.filePath!);
        if (await file.exists()) {
          final bytes = await file.readAsBytes();
          final content = decodeMarkdownBytes(bytes);
          if (!mounted) return;
          setState(() {
            _editController.text = content;
          });
        } else if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('File not found.')),
          );
        }
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('File not found.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error reading file: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  String _extractDisplayName(Uri uri, String fallbackName) {
    if (uri.scheme == 'file') {
      final base = p.basename(uri.toFilePath());
      if (base.isNotEmpty) return base;
    }
    if (uri.pathSegments.isNotEmpty) {
      final raw = Uri.decodeComponent(uri.pathSegments.last);
      final slashPart = raw.contains('/') ? raw.split('/').last : raw;
      final colonPart = slashPart.contains(':') ? slashPart.split(':').last : slashPart;
      if (colonPart.isNotEmpty) return colonPart;
    }
    return fallbackName;
  }

  Future<void> _saveToFallbackDirectory(Uint8List bytes) async {
    Directory? directory;
    try {
      if (Platform.isAndroid) {
        directory = await getDownloadsDirectory();
      }
    } catch (e) {
      debugPrint('Error getting downloads directory: $e');
    }

    directory ??= await getApplicationDocumentsDirectory();

    final targetPath = await findUniqueCopyPath(directory.path, widget.fileName);
    if (targetPath == null) {
      throw FileSystemException(
        'Could not generate an available copy filename.',
        directory.path,
      );
    }

    await File(targetPath).writeAsBytes(bytes, flush: true);

    final savedFileName = p.basename(targetPath);
    if (mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('Saved to app folder: $savedFileName'),
            duration: const Duration(seconds: 4),
          ),
        );
    }
  }

  Future<void> _saveAsCopy() async {
    if (_isSaving) return;
    setState(() {
      _isSaving = true;
    });

    try {
      final bytes = Uint8List.fromList(utf8.encode(_editController.text));
      final suggestedName = buildCopyFileName(widget.fileName);
      final originalPath = widget.filePath;

      // Primary save path: write directly only when original lives in a real non-cache directory.
      if (originalPath != null &&
          originalPath.isNotEmpty &&
          !isAppCachePath(originalPath)) {
        try {
          final parentDir = p.dirname(originalPath);
          final targetPath = await findUniqueCopyPath(parentDir, widget.fileName);
          if (targetPath != null) {
            await File(targetPath).writeAsBytes(bytes, flush: true);
            final savedFileName = p.basename(targetPath);
            if (mounted) {
              ScaffoldMessenger.of(context)
                ..hideCurrentSnackBar()
                ..showSnackBar(
                  SnackBar(content: Text('Saved as $savedFileName')),
                );
            }
            return;
          }
        } catch (e) {
          debugPrint('Direct save failed ($e); opening SAF save dialog...');
        }
      }

      // SAF Save dialog so the user can choose a visible storage location.
      try {
        final savedUri = await FilePicker.saveFile(
          dialogTitle: 'Save Markdown Copy',
          fileName: suggestedName,
          mimeType: 'text/markdown',
          bytes: bytes,
        );

        if (!mounted) return;
        if (savedUri == null) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              const SnackBar(content: Text('Save canceled.')),
            );
          return;
        }

        final displayName = _extractDisplayName(savedUri, suggestedName);
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(content: Text('Saved as $displayName')),
          );
        return;
      } catch (e) {
        debugPrint('SAF saveFile failed ($e); attempting fallback directory...');
      }

      try {
        await _saveToFallbackDirectory(bytes);
      } catch (fallbackError) {
        if (mounted) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(
                content: Text('Failed to save file: $fallbackError'),
              ),
            );
        }
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  Widget _buildTabToggle() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.darkPrimary : AppColors.lightPrimary;
    final backgroundColor = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final textColor = isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
      height: 40,
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(AppStyles.borderRadiusPill),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                _editFocusNode.unfocus();
                FocusScope.of(context).unfocus();
                setState(() {
                  _isPreviewMode = true;
                });
              },
              child: Container(
                decoration: BoxDecoration(
                  color: _isPreviewMode ? primaryColor : Colors.transparent,
                  borderRadius: BorderRadius.circular(AppStyles.borderRadiusPill),
                ),
                alignment: Alignment.center,
                child: Text(
                  'Preview',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: _isPreviewMode
                        ? Colors.white
                        : textColor.withValues(alpha: 0.6),
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                setState(() {
                  _isPreviewMode = false;
                });
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted && !_isPreviewMode) {
                    _editFocusNode.requestFocus();
                  }
                });
              },
              child: Container(
                decoration: BoxDecoration(
                  color: !_isPreviewMode ? primaryColor : Colors.transparent,
                  borderRadius: BorderRadius.circular(AppStyles.borderRadiusPill),
                ),
                alignment: Alignment.center,
                child: Text(
                  'Edit',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: !_isPreviewMode
                        ? Colors.white
                        : textColor.withValues(alpha: 0.6),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _handleLinkTap(String text, String? href, String title) {
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    if (href == null || href.trim().isEmpty) {
      messenger.showSnackBar(
        SnackBar(content: Text('Link "$text" has no target URL.')),
      );
      return;
    }
    Clipboard.setData(ClipboardData(text: href));
    messenger.showSnackBar(
      SnackBar(
        content: Text('Copied link: $href'),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  Widget _buildPreviewTab() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final markdownData = _editController.text;

    if (markdownData.trim().isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Text(
            'This file is empty.',
            style: TextStyle(
              fontSize: 16,
              color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
            ),
          ),
        ),
      );
    }

    final primaryText = isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final secondaryText = isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final codeBg = isDark ? AppColors.darkCodeBg : AppColors.lightCodeBg;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final primaryColor = isDark ? AppColors.darkPrimary : AppColors.lightPrimary;

    return Markdown(
      controller: _previewScrollController,
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
      data: markdownData,
      onTapLink: _handleLinkTap,
      styleSheet: MarkdownStyleSheet.fromTheme(Theme.of(context)).copyWith(
        p: TextStyle(
          fontSize: 15,
          color: primaryText,
          height: 1.5,
        ),
        h1: TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.bold,
          color: primaryText,
        ),
        h2: TextStyle(
          fontSize: 19,
          fontWeight: FontWeight.bold,
          color: primaryText,
        ),
        h3: TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.bold,
          color: primaryText,
        ),
        code: TextStyle(
          fontFamily: AppStyles.monospaceFontFamily,
          fontFamilyFallback: const ['monospace'],
          fontSize: 13,
          color: primaryText,
          backgroundColor: codeBg,
        ),
        a: TextStyle(
          color: primaryColor,
          decoration: TextDecoration.underline,
        ),
        blockquote: TextStyle(
          fontSize: 15,
          color: secondaryText,
          height: 1.5,
        ),
        blockquoteDecoration: BoxDecoration(
          color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
          borderRadius: BorderRadius.circular(4),
          border: Border(
            left: BorderSide(color: primaryColor, width: 3),
          ),
        ),
        tableBorder: TableBorder.all(color: borderColor),
        horizontalRuleDecoration: BoxDecoration(
          border: Border(
            top: BorderSide(width: 1.0, color: borderColor),
          ),
        ),
      ),
      builders: {
        'pre': CodeBlockBuilder(isDark: isDark),
      },
    );
  }

  Widget _buildEditTab() {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: TextField(
        controller: _editController,
        focusNode: _editFocusNode,
        scrollController: _editScrollController,
        maxLines: null,
        expands: true,
        keyboardType: TextInputType.multiline,
        textAlignVertical: TextAlignVertical.top,
        style: TextStyle(
          fontFamily: AppStyles.monospaceFontFamily,
          fontFamilyFallback: const ['monospace'],
          fontSize: 14,
          color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
        ),
        decoration: const InputDecoration(
          border: InputBorder.none,
          hintText: 'Start writing markdown here...',
        ),
      ),
    );
  }

  Widget _buildBottomBar() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.darkPrimary : AppColors.lightPrimary;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkAppBar : AppColors.lightAppBar,
        border: Border(
          top: BorderSide(
            color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
            width: 1.0,
          ),
        ),
      ),
      child: SafeArea(
        child: SizedBox(
          width: double.infinity,
          height: 48,
          child: ElevatedButton(
            onPressed: _isSaving ? null : _saveAsCopy,
            style: ElevatedButton.styleFrom(
              backgroundColor: primaryColor,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppStyles.borderRadiusButton),
              ),
              elevation: 0,
            ),
            child: Text(
              _isSaving ? 'Saving...' : 'Save Edits as Copy',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 15,
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBg : AppColors.lightBg,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          widget.fileName,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: isDark ? AppColors.darkAppBar : AppColors.lightAppBar,
        foregroundColor: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
        elevation: 0,
        actions: [
          IconButton(
            icon: Icon(isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined),
            onPressed: () {
              ThemeManager().toggleTheme(!isDark);
            },
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1.0),
          child: Container(
            color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
            height: 1.0,
          ),
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                _buildTabToggle(),
                Expanded(
                  child: IndexedStack(
                    index: _isPreviewMode ? 0 : 1,
                    children: [
                      _buildPreviewTab(),
                      _buildEditTab(),
                    ],
                  ),
                ),
              ],
            ),
      bottomNavigationBar: _isLoading ? null : _buildBottomBar(),
    );
  }
}

class CodeBlockBuilder extends MarkdownElementBuilder {
  final bool isDark;

  CodeBlockBuilder({required this.isDark});

  @override
  bool isBlockElement() => true;

  @override
  Widget? visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) {
    var language = '';

    if (element.children != null && element.children!.isNotEmpty) {
      final firstChild = element.children!.first;
      if (firstChild is md.Element && firstChild.tag == 'code') {
        final className = firstChild.attributes['class'];
        if (className != null && className.startsWith('language-')) {
          language = className.substring('language-'.length);
        }
      }
    }

    if (language.isEmpty) {
      final className = element.attributes['class'];
      if (className != null && className.startsWith('language-')) {
        language = className.substring('language-'.length);
      }
    }

    final normalizedLang = language
        .trim()
        .split(RegExp(r'\s+'))
        .first
        .toLowerCase();
    final codeText = element.textContent.trimRight();
    final codeBg = isDark ? AppColors.darkCodeBg : AppColors.lightCodeBg;
    final baseTheme = isDark ? atomOneDarkTheme : atomOneLightTheme;
    final codeTheme = Map<String, TextStyle>.from(baseTheme);
    codeTheme['root'] = (baseTheme['root'] ?? const TextStyle()).copyWith(
      backgroundColor: codeBg,
    );

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: codeBg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
          width: 1,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(7),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: HighlightView(
            codeText,
            language: normalizedLang.isNotEmpty ? normalizedLang : 'plaintext',
            theme: codeTheme,
            padding: const EdgeInsets.all(12),
            textStyle: const TextStyle(
              fontFamily: AppStyles.monospaceFontFamily,
              fontFamilyFallback: ['monospace'],
              fontSize: 13,
              height: 1.45,
            ),
          ),
        ),
      ),
    );
  }
}
