import 'package:material_ui/material_ui.dart';

import 'motion.dart';

/// Charte graphique ETS TAP-PAUL AMANA.
class AppColors {
  static const navy = Color(0xFF12345A);
  static const orange = Color(0xFFF28C28);
  static const white = Color(0xFFFFFFFF);
  static const background = Color(0xFFF5F7FA);
  static const muted = Color(0xFF5A6B82);
  static const border = Color(0xFFE1E6EE);
}

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.navy,
    primary: AppColors.navy,
    secondary: AppColors.orange,
    surface: AppColors.white,
  );
  return ThemeData(
    colorScheme: scheme,
    fontFamily: 'Arial',
    pageTransitionsTheme: amanaPageTransitions,
    scaffoldBackgroundColor: AppColors.background,
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.navy,
      foregroundColor: AppColors.white,
      elevation: 0,
    ),
    // Onglets lisibles sur le bandeau bleu (14/12) : blanc, gras, gros,
    // onglet choisi souligne en orange.
    tabBarTheme: const TabBarThemeData(
      labelColor: AppColors.white,
      unselectedLabelColor: Color(0xFFD6DEEA),
      labelStyle: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
      unselectedLabelStyle: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w700,
      ),
      indicatorColor: AppColors.orange,
      indicatorSize: TabBarIndicatorSize.tab,
      indicator: UnderlineTabIndicator(
        borderSide: BorderSide(color: AppColors.orange, width: 4),
      ),
      dividerColor: Colors.transparent,
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.orange,
        foregroundColor: AppColors.white,
        minimumSize: const Size.fromHeight(54),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
      ),
    ),
    cardTheme: CardThemeData(
      color: AppColors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppColors.border),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.white,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
    ),
  );
}
