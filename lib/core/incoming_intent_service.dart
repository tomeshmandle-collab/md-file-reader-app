import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Represents a Markdown file or shared text payload delivered to the app
/// via Android `ACTION_VIEW` or `ACTION_SEND`.
class IncomingMarkdownPayload {
  final String fileName;
  final Uint8List? bytes;
  final String? tempFilePath;
  final String? uriString;
  final bool isReadOnly;
  final String? error;

  const IncomingMarkdownPayload({
    required this.fileName,
    this.bytes,
    this.tempFilePath,
    this.uriString,
    this.isReadOnly = true,
    this.error,
  });

  bool get hasError => error != null && error!.isNotEmpty;

  static IncomingMarkdownPayload? fromMap(Map<Object?, Object?>? map) {
    if (map == null) return null;
    final rawName = map['fileName'] as String?;
    final fileName =
        (rawName != null && rawName.trim().isNotEmpty) ? rawName.trim() : 'shared.md';

    Uint8List? bytes;
    final rawBytes = map['bytes'];
    if (rawBytes is Uint8List) {
      bytes = rawBytes;
    } else if (rawBytes is List) {
      bytes = Uint8List.fromList(rawBytes.whereType<int>().toList());
    }

    final tempFilePath = map['tempFilePath'] as String?;
    final uriString = map['uriString'] as String?;
    final isReadOnly = (map['isReadOnly'] as bool?) ?? true;
    final error = map['error'] as String?;

    if (error == null && bytes == null && (tempFilePath == null || tempFilePath.isEmpty)) {
      return null;
    }

    return IncomingMarkdownPayload(
      fileName: fileName,
      bytes: bytes,
      tempFilePath: tempFilePath,
      uriString: uriString,
      isReadOnly: isReadOnly,
      error: error,
    );
  }

  /// Resolves the raw bytes from inline memory or the temporary cache file
  /// created for oversized payloads, cleaning up the temporary file afterwards.
  Future<Uint8List> resolveBytes() async {
    if (bytes != null) return bytes!;
    final path = tempFilePath;
    if (path != null && path.isNotEmpty) {
      final file = File(path);
      try {
        return await file.readAsBytes();
      } finally {
        try {
          if (await file.exists()) {
            await file.delete();
          }
        } catch (e) {
          debugPrint('Failed to clean up incoming intent temp file: $e');
        }
      }
    }
    return Uint8List(0);
  }
}

/// Coordinates Android cold-start (`getInitialIntent`) and warm-start
/// (`onNewIntent`) incoming Markdown intents over a `MethodChannel`.
class IncomingIntentService {
  static const String channelName = 'com.tomeshmandle.md_editor/incoming_intent';

  final MethodChannel _channel;
  bool _initialized = false;

  IncomingIntentService({MethodChannel? channel})
      : _channel = channel ?? const MethodChannel(channelName);

  Future<void> init(void Function(IncomingMarkdownPayload payload) onPayload) async {
    if (_initialized) return;
    _initialized = true;

    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onNewIntent') {
        final raw = call.arguments;
        if (raw is Map<Object?, Object?>) {
          final payload = IncomingMarkdownPayload.fromMap(raw);
          if (payload != null) {
            onPayload(payload);
          }
        }
      }
    });

    try {
      final initial = await _channel.invokeMapMethod<Object?, Object?>(
        'getInitialIntent',
      );
      final payload = IncomingMarkdownPayload.fromMap(initial);
      if (payload != null) {
        onPayload(payload);
      }
    } on MissingPluginException {
      // Expected in widget tests or unsupported platforms without native handler.
    } on PlatformException catch (e) {
      debugPrint('Error reading initial incoming intent: $e');
    }
  }

  void dispose() {
    if (_initialized) {
      _channel.setMethodCallHandler(null);
      _initialized = false;
    }
  }
}
