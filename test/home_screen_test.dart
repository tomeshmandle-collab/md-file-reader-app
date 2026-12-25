import 'dart:io';

// Kept on material.dart for ThemeData / MaterialApp widget test coverage.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:md_editor/models/recent_file.dart';
import 'package:md_editor/screens/home_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('HomeScreen recent files resilience & UI', () {
    testWidgets('shows empty state when no recent files exist', (tester) async {
      SharedPreferences.setMockInitialValues({});

      await tester.pumpWidget(const MaterialApp(home: HomeScreen()));
      await tester.pumpAndSettle();

      expect(
        find.text('No files opened yet. Tap + to open a Markdown file.'),
        findsOneWidget,
      );
    });

    testWidgets(
      'skips corrupt JSON entries in recent_files and still renders valid entries',
      (tester) async {
        final older = RecentFile(
          filePath: '/storage/emulated/0/Documents/older.md',
          fileName: 'older.md',
          lastOpened: DateTime(2026, 1, 1, 10, 0),
        ).toJson();
        final newer = RecentFile(
          filePath: '/storage/emulated/0/Documents/newer.md',
          fileName: 'newer.md',
          lastOpened: DateTime(2026, 1, 2, 12, 30),
        ).toJson();

        SharedPreferences.setMockInitialValues({
          'recent_files': [
            '{not valid json',
            '{"filePath": 123, "fileName": "bad_type.md"}',
            '{"filePath": "", "fileName": "empty_path.md", "lastOpened": "2026-01-03T10:00:00.000"}',
            older,
            newer,
          ],
        });

        await tester.pumpWidget(const MaterialApp(home: HomeScreen()));
        await tester.pumpAndSettle();

        expect(find.text('newer.md'), findsOneWidget);
        expect(find.text('older.md'), findsOneWidget);
        expect(find.text('bad_type.md'), findsNothing);
        expect(find.text('empty_path.md'), findsNothing);
      },
    );

    testWidgets('caps recent_files list at 30 entries', (tester) async {
      final items = List.generate(35, (i) {
        return RecentFile(
          filePath: '/storage/emulated/0/Documents/doc_$i.md',
          fileName: 'doc_$i.md',
          lastOpened: DateTime(2026, 1, 1).add(Duration(minutes: i)),
        ).toJson();
      });

      SharedPreferences.setMockInitialValues({'recent_files': items});

      await tester.pumpWidget(const MaterialApp(home: HomeScreen()));
      await tester.pumpAndSettle();

      // Newest entries (doc_34 down to doc_5) are retained; oldest 5 dropped.
      expect(find.text('doc_34.md'), findsOneWidget);
      expect(find.text('doc_0.md'), findsNothing);
    });

    testWidgets('removes missing file gracefully when tapped', (tester) async {
      final missingPath =
          '${Directory.systemTemp.path}/definitely_missing_${DateTime.now().microsecondsSinceEpoch}.md';
      SharedPreferences.setMockInitialValues({
        'recent_files': [
          RecentFile(
            filePath: missingPath,
            fileName: 'gone.md',
            lastOpened: DateTime(2026, 1, 2),
          ).toJson(),
        ],
      });

      await tester.pumpWidget(const MaterialApp(home: HomeScreen()));
      await tester.pumpAndSettle();

      expect(find.text('gone.md'), findsOneWidget);
      await tester.tap(find.text('gone.md'));
      await tester.pump();
      for (var i = 0;
          i < 40 && find.text('File no longer available').evaluate().isEmpty;
          i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 25)),
        );
        await tester.pump(const Duration(milliseconds: 50));
      }

      expect(find.text('File no longer available'), findsOneWidget);
      expect(find.text('gone.md'), findsNothing);
    });

    testWidgets('long-press opens Remove from Recents dialog and deletes entry', (
      tester,
    ) async {
      final entry = RecentFile(
        filePath: '/storage/emulated/0/Documents/keep_or_remove.md',
        fileName: 'keep_or_remove.md',
        lastOpened: DateTime(2026, 2, 10, 9, 45),
      ).toJson();
      SharedPreferences.setMockInitialValues({
        'recent_files': [entry],
      });

      await tester.pumpWidget(const MaterialApp(home: HomeScreen()));
      await tester.pumpAndSettle();

      expect(find.text('keep_or_remove.md'), findsOneWidget);
      expect(find.text('Opened: 2026-02-10 09:45'), findsOneWidget);

      await tester.longPress(find.text('keep_or_remove.md'));
      await tester.pumpAndSettle();

      expect(find.text('Remove from Recents?'), findsOneWidget);
      await tester.tap(find.text('Remove'));
      await tester.pumpAndSettle();

      expect(find.text('keep_or_remove.md'), findsNothing);
      expect(
        find.text('No files opened yet. Tap + to open a Markdown file.'),
        findsOneWidget,
      );

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getStringList('recent_files'), isEmpty);
    });
  });
}
