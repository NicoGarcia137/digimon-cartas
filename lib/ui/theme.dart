import 'package:material_ui/material_ui.dart';

/// Night navy surfaces with the blue and yellow of the app logo.
ThemeData appTheme() {
  const yellow = Color(0xFFF2C62C);
  const night = Color(0xFF05070F);
  const panel = Color(0xFF151A2A);
  const raised = Color(0xFF222A40);
  final scheme =
      ColorScheme.fromSeed(
        seedColor: const Color(0xFF1B3F9C),
        brightness: Brightness.dark,
      ).copyWith(
        primary: yellow,
        onPrimary: const Color(0xFF241C00),
        secondaryContainer: const Color(0xFF1F449E),
        onSecondaryContainer: const Color(0xFFE6ECFF),
        surface: night,
        onSurface: const Color(0xFFEDF0FA),
        onSurfaceVariant: const Color(0xFFB4BDD8),
        surfaceContainer: panel,
        surfaceContainerHigh: raised,
        surfaceContainerHighest: raised,
        outline: const Color(0xFF5A678C),
        outlineVariant: const Color(0xFF2B3654),
      );
  const radius = BorderRadius.all(Radius.circular(12));
  return ThemeData(
    // iOS scrolling, page transitions and adaptive controls on Android too.
    platform: TargetPlatform.iOS,
    splashFactory: NoSplash.splashFactory,
    highlightColor: const Color(0x14FFFFFF),
    colorScheme: scheme,
    scaffoldBackgroundColor: night,
    appBarTheme: const AppBarTheme(
      centerTitle: false,
      toolbarHeight: 72,
      backgroundColor: night,
      scrolledUnderElevation: 0,
      titleTextStyle: TextStyle(
        fontSize: 34,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.5,
        color: Color(0xFFEDF0FA),
      ),
    ),
    cardTheme: const CardThemeData(
      color: panel,
      elevation: 0,
      margin: EdgeInsets.symmetric(vertical: 5),
      shape: RoundedRectangleBorder(borderRadius: radius),
      clipBehavior: Clip.antiAlias,
    ),
    inputDecorationTheme: const InputDecorationThemeData(
      filled: true,
      fillColor: panel,
      // An underline border keeps the floating label inside the field.
      border: UnderlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide.none,
      ),
      focusedBorder: UnderlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide(color: yellow, width: 2),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 52),
        shape: const RoundedRectangleBorder(borderRadius: radius),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 48),
        shape: const RoundedRectangleBorder(borderRadius: radius),
      ),
    ),
    dialogTheme: const DialogThemeData(backgroundColor: panel),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      linearTrackColor: Color(0xFF2B3654),
    ),
  );
}
