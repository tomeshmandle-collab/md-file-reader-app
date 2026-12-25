// Kept on material.dart for flutter_markdown_plus ThemeData compatibility.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:md_editor/core/constants.dart';
import 'package:md_editor/core/incoming_intent_service.dart';
import 'package:md_editor/core/theme_manager.dart';
import 'package:md_editor/screens/home_screen.dart';
import 'package:md_editor/screens/reader_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ThemeManager().init();
  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  final IncomingIntentService? intentService;

  const MyApp({super.key, this.intentService});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  final GlobalKey<ScaffoldMessengerState> _scaffoldMessengerKey =
      GlobalKey<ScaffoldMessengerState>();
  late final IncomingIntentService _intentService;
  int _intentRequestCounter = 0;

  @override
  void initState() {
    super.initState();
    _intentService = widget.intentService ?? IncomingIntentService();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _intentService.init(_handleIncomingPayload);
      }
    });
  }

  @override
  void dispose() {
    _intentService.dispose();
    super.dispose();
  }

  Future<void> _handleIncomingPayload(IncomingMarkdownPayload payload) async {
    final requestId = ++_intentRequestCounter;

    if (payload.hasError) {
      _showError(payload.error!);
      return;
    }

    try {
      final bytes = await payload.resolveBytes();
      if (!mounted || requestId != _intentRequestCounter) return;

      final navigator = _navigatorKey.currentState;
      if (navigator == null) return;

      // Keep navigation stack clean when opening another file from external apps.
      navigator.popUntil((route) => route.isFirst);
      navigator.push(
        MaterialPageRoute(
          builder: (_) => ReaderScreen(
            key: ValueKey('incoming_${requestId}_${payload.fileName}'),
            fileName: payload.fileName,
            initialBytes: bytes,
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        _showError('Could not open file: $e');
      }
    }
  }

  void _showError(String message) {
    final messenger = _scaffoldMessengerKey.currentState;
    if (messenger == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: ThemeManager(),
      builder: (context, _) {
        return MaterialApp(
          title: 'Offline MD Editor',
          navigatorKey: _navigatorKey,
          scaffoldMessengerKey: _scaffoldMessengerKey,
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
