import 'package:flutter/material.dart';

class AppColors {
  static const Color primeColor = Color(0xFFB3002D);
  static const Color background = Color(0xFF181818);
}

class AppTheme{
  static ThemeData get darkTheme{
    return ThemeData(
      brightness: Brightness.dark,
        scaffoldBackgroundColor: AppColors.background,
        primaryColor: AppColors.primeColor,
        colorScheme: ColorScheme.dark(
          surface: AppColors.background,
          primary: AppColors.primeColor,
        ),
    );
  }
}