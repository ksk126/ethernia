
import 'package:flutter/material.dart';

class AppTheme {
  static ThemeData get darkTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: const Color(0xFF10121B),
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFFB99B61),
        brightness: Brightness.dark,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xFF10121B),
        foregroundColor: Color(0xFFE8DCC3),
        centerTitle: true,
      ),
      textTheme: const TextTheme(
        headlineLarge: TextStyle(
          color: Color(0xFFE8DCC3),
          fontSize: 36,
          fontWeight: FontWeight.bold,
          letterSpacing: 3,
        ),
        bodyLarge: TextStyle(
          color: Color(0xFFD4C9B5),
          fontSize: 16,
        ),
      ),
    );
  }
}
