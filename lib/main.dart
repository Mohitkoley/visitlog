import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

import 'visits/application/visits_controller.dart';
import 'core/database/database_client.dart';
import 'visits/presentation/visits_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    if (kIsWeb) databaseFactory = databaseFactoryFfiWeb;
    final db = await DatabaseClient.open();
    runApp(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: const VisitLogApp(),
      ),
    );
  } catch (_) {
    runApp(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: Text(
              'Could not open local storage. Restart the app to try again.',
            ),
          ),
        ),
      ),
    );
  }
}

class VisitLogApp extends StatelessWidget {
  const VisitLogApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'VisitLog',
    theme: _theme(Brightness.light),
    darkTheme: _theme(Brightness.dark),
    home: const VisitsPage(),
  );
}

ThemeData _theme(Brightness brightness) {
  final light = brightness == Brightness.light;
  final colors = ColorScheme.fromSeed(
    seedColor: const Color(0xFF146B5C),
    brightness: brightness,
  );
  final background = light ? const Color(0xFFF7F8F4) : colors.surface;
  return ThemeData(
    colorScheme: colors,
    scaffoldBackgroundColor: background,
    appBarTheme: AppBarTheme(backgroundColor: background),
    cardTheme: CardThemeData(
      color: light ? Colors.white : colors.surfaceContainer,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: light ? const Color(0xFFE0E5DE) : colors.outlineVariant,
        ),
      ),
    ),
    useMaterial3: true,
  );
}
