// Kept on material.dart for ThemeMode / MaterialApp test coverage.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:md_editor/core/theme_manager.dart';
import 'package:md_editor/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ThemeManager.init()', () {
    test('loads saved dark preference without throwing', () async {
      SharedPreferences.setMockInitialValues({'theme_mode': 'dark'});
      await ThemeManager().init();
      expect(ThemeManager().themeMode, ThemeMode.dark);
    });

    test('loads saved light preference without throwing', () async {
      SharedPreferences.setMockInitialValues({'theme_mode': 'light'});
      await ThemeManager().init();
      expect(ThemeManager().themeMode, ThemeMode.light);
    });

    test('loads saved system preference and defaults to system when unset', () async {
      SharedPreferences.setMockInitialValues({'theme_mode': 'system'});
      await ThemeManager().init();
      expect(ThemeManager().themeMode, ThemeMode.system);

      SharedPreferences.setMockInitialValues({});
      await ThemeManager().init();
      expect(ThemeManager().themeMode, ThemeMode.system);
    });

    testWidgets('MyApp uses loaded ThemeMode on first build', (tester) async {
      SharedPreferences.setMockInitialValues({'theme_mode': 'dark'});
      await ThemeManager().init();

      await tester.pumpWidget(const MyApp());
      final materialApp = tester.widget<MaterialApp>(find.byType(MaterialApp));
      expect(materialApp.themeMode, ThemeMode.dark);
    });
  });
}
