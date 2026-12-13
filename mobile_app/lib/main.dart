import 'package:flutter/material.dart';

import 'screens/app_shell.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const OpenRouteApp());
}

class OpenRouteApp extends StatelessWidget {
  const OpenRouteApp({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFFB00020),
      brightness: Brightness.light,
    );

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'OpenRoute Rutgers',
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: scheme,
        scaffoldBackgroundColor: scheme.surface,
        appBarTheme: AppBarTheme(
          centerTitle: false,
          backgroundColor: scheme.surface,
          foregroundColor: scheme.onSurface,
          titleTextStyle: TextStyle(
            fontSize: 23,
            fontWeight: FontWeight.w800,
            color: scheme.onSurface,
          ),
        ),
      ),
      home: const AppShell(),
    );
  }
}
