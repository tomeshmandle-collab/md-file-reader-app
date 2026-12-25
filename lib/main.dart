// Kept on material.dart for flutter_markdown_plus ThemeData compatibility.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:md_editor/core/constants.dart';
import 'package:md_editor/core/theme_manager.dart';
import 'package:md_editor/screens/home_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ThemeManager().init();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: ThemeManager(),
      builder: (context, _) {
        return MaterialApp(
          title: 'Offline MD Editor',
          themeMode: ThemeManager().themeMode,
          theme: ThemeData(
            useMaterial3: true,
            brightness: Brightness.light,
            scaffoldBackgroundColor: AppColors.lightBg,
            cardColor: AppColors.lightSurface,
            dividerColor: AppColors.lightBorder,
            colorScheme: ColorScheme.fromSeed(
              seedColor: AppColors.lightPrimary,
              brightness: Brightness.light,
              primary: AppColors.lightPrimary,
              surface: AppColors.lightSurface,
              onSurface: AppColors.lightTextPrimary,
              outline: AppColors.lightBorder,
            ),
            appBarTheme: const AppBarTheme(
              backgroundColor: AppColors.lightAppBar,
              foregroundColor: AppColors.lightTextPrimary,
              elevation: 0,
              scrolledUnderElevation: 0,
            ),
          ),
          darkTheme: ThemeData(
            useMaterial3: true,
            brightness: Brightness.dark,
            scaffoldBackgroundColor: AppColors.darkBg,
            cardColor: AppColors.darkSurface,
            dividerColor: AppColors.darkBorder,
            colorScheme: ColorScheme.fromSeed(
              seedColor: AppColors.darkPrimary,
              brightness: Brightness.dark,
              primary: AppColors.darkPrimary,
              surface: AppColors.darkSurface,
              onSurface: AppColors.darkTextPrimary,
              outline: AppColors.darkBorder,
            ),
            appBarTheme: const AppBarTheme(
              backgroundColor: AppColors.darkAppBar,
              foregroundColor: AppColors.darkTextPrimary,
              elevation: 0,
              scrolledUnderElevation: 0,
            ),
          ),
          home: const HomeScreen(),
        );
      },
    );
  }
}
