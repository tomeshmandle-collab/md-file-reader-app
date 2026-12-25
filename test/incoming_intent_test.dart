import 'dart:convert';
import 'dart:io';

// Kept on material.dart for ReaderScreen Icons.arrow_back finder compatibility.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:md_editor/core/incoming_intent_service.dart';
import 'package:md_editor/core/theme_manager.dart';
import 'package:md_editor/main.dart';
import 'package:md_editor/screens/home_screen.dart';
import 'package:md_editor/screens/reader_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const testChannel = MethodChannel(IncomingIntentService.channelName);

  group('IncomingMarkdownPayload', () {
    test('fromMap parses Uint8List bytes and file metadata', () {
      final rawBytes = Uint8List.fromList(utf8.encode('# Hello Intent'));
      final payload = IncomingMarkdownPayload.fromMap({
        'fileName': 'notes.md',
        'bytes': rawBytes,
        'uriString': 'content://com.android.externalstorage.documents/1',
        'isReadOnly': true,
      });

      expect(payload, isNotNull);
      expect(payload!.fileName, 'notes.md');
      expect(payload.bytes, rawBytes);
      expect(payload.uriString, 'content://com.android.externalstorage.documents/1');
      expect(payload.isReadOnly, isTrue);
      expect(payload.hasError, isFalse);
    });

    test('fromMap converts List<int> bytes and defaults blank fileName', () {
      final payload = IncomingMarkdownPayload.fromMap({
        'fileName': '   ',
        'bytes': utf8.encode('Shared snippet'),
        'isReadOnly': false,
      });

      expect(payload, isNotNull);
      expect(payload!.fileName, 'shared.md');
      expect(utf8.decode(payload.bytes!), 'Shared snippet');
      expect(payload.isReadOnly, isFalse);
    });

    test('fromMap returns null when map is null or empty of content/error', () {
      expect(IncomingMarkdownPayload.fromMap(null), isNull);
      expect(IncomingMarkdownPayload.fromMap({'fileName': 'empty.md'}), isNull);
      expect(
        IncomingMarkdownPayload.fromMap({
          'fileName': 'empty_path.md',
          'tempFilePath': '',
        }),
        isNull,
      );
    });

    test('fromMap preserves error payloads', () {
      final payload = IncomingMarkdownPayload.fromMap({
        'fileName': 'broken.md',
        'error': 'Permission denied for content URI.',
      });

      expect(payload, isNotNull);
      expect(payload!.hasError, isTrue);
      expect(payload.error, 'Permission denied for content URI.');
    });

    test('resolveBytes reads tempFilePath and deletes temp file afterwards', () async {
      final tempDir = await Directory.systemTemp.createTemp('incoming_intent_test_');
      addTearDown(() async {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });

      final tempFile = File('${tempDir.path}/large.md');
      final expectedBytes = utf8.encode('# Large Shared Markdown\n\nBody content.');
      await tempFile.writeAsBytes(expectedBytes);

      final payload = IncomingMarkdownPayload.fromMap({
        'fileName': 'large.md',
        'tempFilePath': tempFile.path,
      });

      expect(payload, isNotNull);
      final resolved = await payload!.resolveBytes();
      expect(resolved, expectedBytes);
      expect(await tempFile.exists(), isFalse);
    });
  });

  group('MyApp incoming intent navigation', () {
    late Map<String, Object?>? initialIntentResponse;

    Future<void> emitNativeNewIntent(Map<String, Object?> payload) async {
      final encoded = const StandardMethodCodec().encodeMethodCall(
        MethodCall('onNewIntent', payload),
      );
      await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .handlePlatformMessage(testChannel.name, encoded, (_) {});
    }

    setUp(() async {
      initialIntentResponse = null;
      SharedPreferences.setMockInitialValues({'theme_mode': 'light'});
      await ThemeManager().init();

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(testChannel, (call) async {
        if (call.method == 'getInitialIntent') {
          return initialIntentResponse;
        }
        return null;
      });
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(testChannel, null);
    });

    testWidgets(
      'cold start intent opens ReaderScreen with opaque read-only filename and returns cleanly to HomeScreen',
      (tester) async {
        initialIntentResponse = {
          'fileName': 'whatsapp_doc',
          'bytes': utf8.encode('# Cold File\n\nReceived via WhatsApp.'),
          'uriString': 'content://com.whatsapp.provider.media/item/42',
          'isReadOnly': true,
        };

        await tester.pumpWidget(
          MyApp(intentService: IncomingIntentService(channel: testChannel)),
        );
        await tester.pumpAndSettle();

        expect(find.byType(ReaderScreen), findsOneWidget);
        expect(find.text('whatsapp_doc'), findsOneWidget);
        expect(find.text('Cold File'), findsOneWidget);
        expect(find.text('Received via WhatsApp.'), findsOneWidget);

        // Switching to Edit still exposes Save Edits as Copy without crashing
        // when filePath is null (read-only content:// URI).
        await tester.tap(find.text('Edit'));
        await tester.pumpAndSettle();
        expect(find.text('Save Edits as Copy'), findsOneWidget);

        await tester.tap(find.byIcon(Icons.arrow_back));
        await tester.pumpAndSettle();

        expect(find.byType(ReaderScreen), findsNothing);
        expect(find.byType(HomeScreen), findsOneWidget);
      },
    );

    testWidgets(
      'warm start onNewIntent opens file and replaces already-open ReaderScreen cleanly',
      (tester) async {
        await tester.pumpWidget(
          MyApp(intentService: IncomingIntentService(channel: testChannel)),
        );
        await tester.pumpAndSettle();

        expect(find.byType(HomeScreen), findsOneWidget);
        expect(find.byType(ReaderScreen), findsNothing);

        await emitNativeNewIntent({
          'fileName': 'first.md',
          'bytes': utf8.encode('# First Document\n\nInitial body.'),
          'isReadOnly': true,
        });
        await tester.pumpAndSettle();

        expect(find.byType(ReaderScreen), findsOneWidget);
        expect(find.text('first.md'), findsOneWidget);
        expect(find.text('First Document'), findsOneWidget);

        // Open a second file while the first ReaderScreen is still open.
        await emitNativeNewIntent({
          'fileName': 'second.md',
          'bytes': utf8.encode('# Second Document\n\nReplacement body.'),
          'isReadOnly': true,
        });
        await tester.pumpAndSettle();

        expect(find.byType(ReaderScreen), findsOneWidget);
        expect(find.text('second.md'), findsOneWidget);
        expect(find.text('Second Document'), findsOneWidget);
        expect(find.text('First Document'), findsNothing);

        // A single back navigation returns directly to HomeScreen (stack not accumulated).
        await tester.tap(find.byIcon(Icons.arrow_back));
        await tester.pumpAndSettle();

        expect(find.byType(ReaderScreen), findsNothing);
        expect(find.byType(HomeScreen), findsOneWidget);
      },
    );

    testWidgets(
      'shows error SnackBar without crashing when incoming intent carries an error',
      (tester) async {
        await tester.pumpWidget(
          MyApp(intentService: IncomingIntentService(channel: testChannel)),
        );
        await tester.pumpAndSettle();

        await emitNativeNewIntent({
          'fileName': 'unreadable.md',
          'error': 'Unable to read the opened Markdown file.',
        });
        await tester.pumpAndSettle();

        expect(find.byType(ReaderScreen), findsNothing);
        expect(find.byType(HomeScreen), findsOneWidget);
        expect(
          find.text('Unable to read the opened Markdown file.'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'decodes malformed UTF-8 bytes in incoming intent safely',
      (tester) async {
        await tester.pumpWidget(
          MyApp(intentService: IncomingIntentService(channel: testChannel)),
        );
        await tester.pumpAndSettle();

        await emitNativeNewIntent({
          'fileName': 'legacy_bytes.md',
          'bytes': Uint8List.fromList([0x23, 0x20, 0x48, 0x69, 0x20, 0xFF]),
          'isReadOnly': true,
        });
        await tester.pumpAndSettle();

        expect(find.byType(ReaderScreen), findsOneWidget);
        expect(find.text('legacy_bytes.md'), findsOneWidget);
      },
    );
  });
}
