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
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF146B5C)),
      scaffoldBackgroundColor: const Color(0xFFF7F8F4),
      appBarTheme: const AppBarTheme(backgroundColor: Color(0xFFF7F8F4)),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0xFFE0E5DE)),
        ),
      ),
      useMaterial3: true,
    ),
    home: const VisitsPage(),
  );
}
