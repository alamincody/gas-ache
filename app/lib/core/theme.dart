import 'package:flutter/material.dart';

import '../data/models.dart';

/// Brand and status colours. Status colours always come with an icon and a
/// word, so meaning never depends on colour alone.
abstract final class Brand {
  static const navy = Color(0xFF14213D);
  static const navySoft = Color(0xFF2B3A5C);
  static const flame = Color(0xFFF26B1D);
  static const paper = Color(0xFFF6F5F1);
  static const ink = Color(0xFF14171F);
}

@immutable
class StatusPalette extends ThemeExtension<StatusPalette> {
  const StatusPalette({
    required this.acheFg,
    required this.acheBg,
    required this.lowFg,
    required this.lowBg,
    required this.naiFg,
    required this.naiBg,
    required this.unknownFg,
    required this.unknownBg,
  });

  final Color acheFg, acheBg, lowFg, lowBg, naiFg, naiBg, unknownFg, unknownBg;

  static const light = StatusPalette(
    acheFg: Color(0xFF0B6E4F),
    acheBg: Color(0xFFE3F4EC),
    lowFg: Color(0xFF8A5300),
    lowBg: Color(0xFFFFF1D6),
    naiFg: Color(0xFFB42318),
    naiBg: Color(0xFFFDE8E7),
    unknownFg: Color(0xFF5B616E),
    unknownBg: Color(0xFFEDEEF0),
  );

  static const dark = StatusPalette(
    acheFg: Color(0xFF6FD3A8),
    acheBg: Color(0xFF103A2C),
    lowFg: Color(0xFFF5C26B),
    lowBg: Color(0xFF3D2C0B),
    naiFg: Color(0xFFFF8A80),
    naiBg: Color(0xFF4A1612),
    unknownFg: Color(0xFFA9AFBB),
    unknownBg: Color(0xFF262A33),
  );

  Color fg(DisplayState s) => switch (s) {
        DisplayState.ache => acheFg,
        DisplayState.low => lowFg,
        DisplayState.nai => naiFg,
        DisplayState.unknown => unknownFg,
      };

  Color bg(DisplayState s) => switch (s) {
        DisplayState.ache => acheBg,
        DisplayState.low => lowBg,
        DisplayState.nai => naiBg,
        DisplayState.unknown => unknownBg,
      };

  @override
  StatusPalette copyWith({
    Color? acheFg,
    Color? acheBg,
    Color? lowFg,
    Color? lowBg,
    Color? naiFg,
    Color? naiBg,
    Color? unknownFg,
    Color? unknownBg,
  }) =>
      StatusPalette(
        acheFg: acheFg ?? this.acheFg,
        acheBg: acheBg ?? this.acheBg,
        lowFg: lowFg ?? this.lowFg,
        lowBg: lowBg ?? this.lowBg,
        naiFg: naiFg ?? this.naiFg,
        naiBg: naiBg ?? this.naiBg,
        unknownFg: unknownFg ?? this.unknownFg,
        unknownBg: unknownBg ?? this.unknownBg,
      );

  @override
  StatusPalette lerp(ThemeExtension<StatusPalette>? other, double t) {
    if (other is! StatusPalette) return this;
    return StatusPalette(
      acheFg: Color.lerp(acheFg, other.acheFg, t)!,
      acheBg: Color.lerp(acheBg, other.acheBg, t)!,
      lowFg: Color.lerp(lowFg, other.lowFg, t)!,
      lowBg: Color.lerp(lowBg, other.lowBg, t)!,
      naiFg: Color.lerp(naiFg, other.naiFg, t)!,
      naiBg: Color.lerp(naiBg, other.naiBg, t)!,
      unknownFg: Color.lerp(unknownFg, other.unknownFg, t)!,
      unknownBg: Color.lerp(unknownBg, other.unknownBg, t)!,
    );
  }
}

extension StatusPaletteX on BuildContext {
  StatusPalette get status => Theme.of(this).extension<StatusPalette>() ?? StatusPalette.light;
}

abstract final class AppTheme {
  static const radius = 16.0;
  static const radiusSmall = 12.0;

  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final scheme = ColorScheme.fromSeed(
      seedColor: Brand.navy,
      brightness: brightness,
    ).copyWith(
      primary: isDark ? const Color(0xFFB9C6E8) : Brand.navy,
      onPrimary: isDark ? Brand.navy : Colors.white,
      secondary: Brand.flame,
      onSecondary: Colors.white,
      surface: isDark ? const Color(0xFF14171F) : Brand.paper,
      onSurface: isDark ? const Color(0xFFE8E9ED) : Brand.ink,
      surfaceContainerLowest: isDark ? const Color(0xFF1B1F29) : Colors.white,
      surfaceContainerLow: isDark ? const Color(0xFF1F2430) : const Color(0xFFFBFAF7),
      surfaceContainer: isDark ? const Color(0xFF242A37) : const Color(0xFFF0EFEA),
      outlineVariant: isDark ? const Color(0xFF323848) : const Color(0xFFE3E1DA),
    );

    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      brightness: brightness,
      scaffoldBackgroundColor: scheme.surface,
      visualDensity: VisualDensity.standard,
      // Same crisp Bangla on every phone, whatever the manufacturer's font.
      fontFamilyFallback: const ['NotoSansBengali'],
      extensions: [isDark ? StatusPalette.dark : StatusPalette.light],
    );

    final text = base.textTheme.copyWith(
      headlineMedium: base.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w700, letterSpacing: -0.4),
      headlineSmall: base.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700, letterSpacing: -0.2),
      titleLarge: base.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
      titleMedium: base.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
      titleSmall: base.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
      bodyLarge: base.textTheme.bodyLarge?.copyWith(height: 1.4),
      bodyMedium: base.textTheme.bodyMedium?.copyWith(height: 1.4),
      labelLarge: base.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600),
    );

    final cardShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radius),
      side: BorderSide(color: scheme.outlineVariant),
    );

    return base.copyWith(
      textTheme: text,
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: text.titleLarge?.copyWith(color: scheme.onSurface),
      ),
      cardTheme: CardThemeData(
        color: scheme.surfaceContainerLowest,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: cardShape,
        clipBehavior: Clip.antiAlias,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surfaceContainerLowest,
        indicatorColor: isDark ? const Color(0xFF2B3A5C) : const Color(0xFFDDE3F0),
        surfaceTintColor: Colors.transparent,
        height: 68,
        labelTextStyle: WidgetStatePropertyAll(text.labelMedium?.copyWith(fontWeight: FontWeight.w600)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 52),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radiusSmall)),
          textStyle: text.labelLarge?.copyWith(fontSize: 16),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 52),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radiusSmall)),
          side: BorderSide(color: scheme.outlineVariant),
          textStyle: text.labelLarge?.copyWith(fontSize: 16),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(textStyle: text.labelLarge),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainerLowest,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusSmall),
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusSmall),
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
      chipTheme: base.chipTheme.copyWith(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
        side: BorderSide(color: scheme.outlineVariant),
        labelStyle: text.labelLarge,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surfaceContainerLowest,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      ),
      dividerTheme: DividerThemeData(color: scheme.outlineVariant, space: 1, thickness: 1),
      listTileTheme: ListTileThemeData(
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 2),
        iconColor: scheme.onSurface.withValues(alpha: 0.7),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radiusSmall)),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          visualDensity: VisualDensity.standard,
          textStyle: WidgetStatePropertyAll(text.labelLarge),
        ),
      ),
    );
  }
}
