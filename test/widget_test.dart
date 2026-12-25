// Kept on material.dart for ThemeMode / MyApp smoke test compatibility.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:md_editor/core/theme_manager.dart';
import 'package:md_editor/main.dart';
import 'package:md_editor/models/recent_file.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('RecentFile serialization', () {
    test('toMap and fromMap round-trip fields accurately', () {
      final openedAt = DateTime(2026, 12, 25, 14, 30, 15, 250);
      final original = RecentFile(
        filePath: '/storage/emulated/0/Documents/notes.md',
        fileName: 'notes.md',
        lastOpened: openedAt,
      );

      final map = original.toMap();
      expect(map['filePath'], original.filePath);
      expect(map['fileName'], original.fileName);
      expect(map['lastOpened'], openedAt.toIso8601String());

      final restored = RecentFile.fromMap(map);
      expect(restored.filePath, original.filePath);
      expect(restored.fileName, original.fileName);
      expect(restored.lastOpened, original.lastOpened);
    });

    test('toJson and fromJson round-trip cleanly', () {
      final original = RecentFile(
        filePath: '/storage/emulated/0/Download/readme.markdown',
        fileName: 'readme.markdown',
        lastOpened: DateTime.utc(2026, 6, 30, 8, 15),
      );

      final jsonString = original.toJson();
      final restored = RecentFile.fromJson(jsonString);

      expect(restored.filePath, original.filePath);
      expect(restored.fileName, original.fileName);
      expect(restored.lastOpened, original.lastOpened);
    });

    test('fromJson throws on malformed JSON or invalid fields', () {
      expect(() => RecentFile.fromJson('not json'), throwsFormatException);
      expect(
        () => RecentFile.fromJson('{"filePath": "/a.md", "fileName": "a.md"}'),
        throwsA(isA<TypeError>()),
      );
    });
  });

  group('MyApp smoke tests', () {
    testWidgets('launches HomeScreen and toggles theme cleanly', (tester) async {
      SharedPreferences.setMockInitialValues({'theme_mode': 'light'});
      await ThemeManager().init();

      await tester.pumpWidget(const MyApp());
      await tester.pumpAndSettle();

      expect(find.text('Markdown Editor'), findsOneWidget);
      expect(
        find.text('No files opened yet. Tap + to open a Markdown file.'),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.add), findsOneWidget);
      expect(ThemeManager().themeMode, ThemeMode.light);

      await tester.tap(find.byIcon(Icons.dark_mode_outlined));
      await tester.pumpAndSettle();

      expect(ThemeManager().themeMode, ThemeMode.dark);
      expect(find.byIcon(Icons.light_mode_outlined), findsOneWidget);

      await tester.tap(find.byIcon(Icons.light_mode_outlined));
      await tester.pumpAndSettle();

      expect(ThemeManager().themeMode, ThemeMode.light);
    });
  });
}
