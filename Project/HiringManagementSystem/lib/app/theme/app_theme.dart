import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/core_providers.dart';

/// Canonical spacing and shape scale (screens.md section 1, Estely-inspired).
abstract final class AppSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double space20 = 20;
  static const double xl = 24;
  static const double xxl = 32;
  static const double cardRadius = 20;
  static const double featureRadius = 24;
  static const double sheetRadius = 28;
  static const double pillRadius = 999;
  static const double minTapTarget = 48;
  static const double buttonHeight = 56;
}

/// Estely-inspired motion curves and durations (always gated on reduced motion).
abstract final class EstelyMotion {
  static const Curve easeOut = Cubic(0.23, 1.0, 0.32, 1.0);
  static const Curve easeInOut = Cubic(0.77, 0.0, 0.175, 1.0);
  static const Curve standard = Cubic(0.2, 0.0, 0.0, 1.0);
  static const Curve sheet = Cubic(0.32, 0.72, 0.0, 1.0);

  static const Duration pressIn = Duration(milliseconds: 100);
  static const Duration pressOut = Duration(milliseconds: 180);
  static const Duration glide = Duration(milliseconds: 260);
  static const Duration snap = Duration(milliseconds: 300);
  static const Duration settle = Duration(milliseconds: 400);
  static const Duration rise = Duration(milliseconds: 480);

  static const double pressScaleButton = 0.96;
  static const double pressScaleCard = 0.98;
  static const double chromeMaxTextScale = 1.3;
}

/// Subtle horizontal glide + fade page transition matching Estely's ease-out curve.
class EstelyPageTransitionsBuilder extends PageTransitionsBuilder {
  const EstelyPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return child;
    }
    final curved = CurvedAnimation(
      parent: animation,
      curve: EstelyMotion.easeOut,
      reverseCurve: EstelyMotion.easeInOut,
    );
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0.05, 0),
          end: Offset.zero,
        ).animate(curved),
        child: child,
      ),
    );
  }
}

/// Estely Forest & Sage surface/ink/accent tokens.
@immutable
class EstelyPalette extends ThemeExtension<EstelyPalette> {
  const EstelyPalette({
    required this.bg,
    required this.surface,
    required this.surfaceAlt,
    required this.line,
    required this.ink,
    required this.muted,
    required this.brand,
    required this.brandSoft,
    required this.onBrand,
    required this.onBrandMuted,
    required this.sage,
    required this.gold,
    required this.goldBg,
    required this.positive,
    required this.negative,
  });

  final Color bg;
  final Color surface;
  final Color surfaceAlt;
  final Color line;
  final Color ink;
  final Color muted;
  final Color brand;
  final Color brandSoft;
  final Color onBrand;
  final Color onBrandMuted;
  final Color sage;
  final Color gold;
  final Color goldBg;
  final Color positive;
  final Color negative;

  /// Signature dark-forest hero gradient tokens (used in both Light & Dark).
  static const Color brandGroundTop = Color(0xFF1F332D);
  static const Color brandGroundBottom = Color(0xFF0E1916);
  static const Color brandGroundInk = Color(0xFFF3F6F2);
  static const Color brandGroundMuted = Color(0xFFBCCAC3);
  static const Color brandGroundAccent = Color(0xFFCFE4D8);

  /// Translucent overlay tokens for camera/dark headers.
  static const Color nightBg = Color(0xFF0F1715);
  static const Color nightSurface = Color(0xFF18221F);
  static const Color nightGlass = Color(0x29FFFFFF);
  static const Color nightGlassLine = Color(0x3DFFFFFF);

  static const EstelyPalette light = EstelyPalette(
    bg: Color(0xFFEEF0ED),
    surface: Color(0xFFFBFCFA),
    surfaceAlt: Color(0xFFE4E8E4),
    line: Color(0xFFD6DCD7),
    ink: Color(0xFF16241F),
    muted: Color(0xFF56645E),
    brand: Color(0xFF1F332D),
    brandSoft: Color(0xFF2E4A41),
    onBrand: Color(0xFFF3F6F2),
    onBrandMuted: Color(0xFFBCCAC3),
    sage: Color(0xFFDCE6DF),
    gold: Color(0xFF855A14),
    goldBg: Color(0xFFF1E7D1),
    positive: Color(0xFF2C6A45),
    negative: Color(0xFFAC3429),
  );

  static const EstelyPalette dark = EstelyPalette(
    bg: Color(0xFF0D1412),
    surface: Color(0xFF151E1B),
    surfaceAlt: Color(0xFF1D2824),
    line: Color(0xFF29352F),
    ink: Color(0xFFECF2EE),
    muted: Color(0xFFA0AFA8),
    brand: Color(0xFFA8D0BD),
    brandSoft: Color(0xFFC0DDCF),
    onBrand: Color(0xFF0E1B17),
    onBrandMuted: Color(0xFF2E4A41),
    sage: Color(0xFF1F2C27),
    gold: Color(0xFFE3BA6A),
    goldBg: Color(0xFF2A2619),
    positive: Color(0xFF8DD0A5),
    negative: Color(0xFFF09A8E),
  );

  @override
  EstelyPalette copyWith({
    Color? bg,
    Color? surface,
    Color? surfaceAlt,
    Color? line,
    Color? ink,
    Color? muted,
    Color? brand,
    Color? brandSoft,
    Color? onBrand,
    Color? onBrandMuted,
    Color? sage,
    Color? gold,
    Color? goldBg,
    Color? positive,
    Color? negative,
  }) => EstelyPalette(
    bg: bg ?? this.bg,
    surface: surface ?? this.surface,
    surfaceAlt: surfaceAlt ?? this.surfaceAlt,
    line: line ?? this.line,
    ink: ink ?? this.ink,
    muted: muted ?? this.muted,
    brand: brand ?? this.brand,
    brandSoft: brandSoft ?? this.brandSoft,
    onBrand: onBrand ?? this.onBrand,
    onBrandMuted: onBrandMuted ?? this.onBrandMuted,
    sage: sage ?? this.sage,
    gold: gold ?? this.gold,
    goldBg: goldBg ?? this.goldBg,
    positive: positive ?? this.positive,
    negative: negative ?? this.negative,
  );

  @override
  EstelyPalette lerp(ThemeExtension<EstelyPalette>? other, double t) {
    if (other is! EstelyPalette) return this;
    return EstelyPalette(
      bg: Color.lerp(bg, other.bg, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceAlt: Color.lerp(surfaceAlt, other.surfaceAlt, t)!,
      line: Color.lerp(line, other.line, t)!,
      ink: Color.lerp(ink, other.ink, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      brand: Color.lerp(brand, other.brand, t)!,
      brandSoft: Color.lerp(brandSoft, other.brandSoft, t)!,
      onBrand: Color.lerp(onBrand, other.onBrand, t)!,
      onBrandMuted: Color.lerp(onBrandMuted, other.onBrandMuted, t)!,
      sage: Color.lerp(sage, other.sage, t)!,
      gold: Color.lerp(gold, other.gold, t)!,
      goldBg: Color.lerp(goldBg, other.goldBg, t)!,
      positive: Color.lerp(positive, other.positive, t)!,
      negative: Color.lerp(negative, other.negative, t)!,
    );
  }
}

/// Semantic status colors paired with icons/text (never color-only).
@immutable
class AppSemanticColors extends ThemeExtension<AppSemanticColors> {
  const AppSemanticColors({
    required this.success,
    required this.successContainer,
    required this.warning,
    required this.warningContainer,
    required this.error,
    required this.errorContainer,
    required this.info,
    required this.infoContainer,
    required this.neutral,
    required this.neutralContainer,
  });

  final Color success;
  final Color successContainer;
  final Color warning;
  final Color warningContainer;
  final Color error;
  final Color errorContainer;
  final Color info;
  final Color infoContainer;
  final Color neutral;
  final Color neutralContainer;

  static const AppSemanticColors light = AppSemanticColors(
    success: Color(0xFF2C6A45),
    successContainer: Color(0xFFDCEFE3),
    warning: Color(0xFF855A14),
    warningContainer: Color(0xFFF1E7D1),
    error: Color(0xFFAC3429),
    errorContainer: Color(0xFFFBE4E1),
    info: Color(0xFF1F332D),
    infoContainer: Color(0xFFDCE6DF),
    neutral: Color(0xFF56645E),
    neutralContainer: Color(0xFFE4E8E4),
  );

  static const AppSemanticColors dark = AppSemanticColors(
    success: Color(0xFF8DD0A5),
    successContainer: Color(0xFF163022),
    warning: Color(0xFFE3BA6A),
    warningContainer: Color(0xFF2A2619),
    error: Color(0xFFF09A8E),
    errorContainer: Color(0xFF3A1B19),
    info: Color(0xFFA8D0BD),
    infoContainer: Color(0xFF1F2C27),
    neutral: Color(0xFFA0AFA8),
    neutralContainer: Color(0xFF1D2824),
  );

  @override
  AppSemanticColors copyWith({
    Color? success,
    Color? successContainer,
    Color? warning,
    Color? warningContainer,
    Color? error,
    Color? errorContainer,
    Color? info,
    Color? infoContainer,
    Color? neutral,
    Color? neutralContainer,
  }) => AppSemanticColors(
    success: success ?? this.success,
    successContainer: successContainer ?? this.successContainer,
    warning: warning ?? this.warning,
    warningContainer: warningContainer ?? this.warningContainer,
    error: error ?? this.error,
    errorContainer: errorContainer ?? this.errorContainer,
    info: info ?? this.info,
    infoContainer: infoContainer ?? this.infoContainer,
    neutral: neutral ?? this.neutral,
    neutralContainer: neutralContainer ?? this.neutralContainer,
  );

  @override
  AppSemanticColors lerp(ThemeExtension<AppSemanticColors>? other, double t) {
    if (other is! AppSemanticColors) return this;
    return AppSemanticColors(
      success: Color.lerp(success, other.success, t)!,
      successContainer: Color.lerp(
        successContainer,
        other.successContainer,
        t,
      )!,
      warning: Color.lerp(warning, other.warning, t)!,
      warningContainer: Color.lerp(
        warningContainer,
        other.warningContainer,
        t,
      )!,
      error: Color.lerp(error, other.error, t)!,
      errorContainer: Color.lerp(errorContainer, other.errorContainer, t)!,
      info: Color.lerp(info, other.info, t)!,
      infoContainer: Color.lerp(infoContainer, other.infoContainer, t)!,
      neutral: Color.lerp(neutral, other.neutral, t)!,
      neutralContainer: Color.lerp(
        neutralContainer,
        other.neutralContainer,
        t,
      )!,
    );
  }
}

extension AppSemanticColorsContext on BuildContext {
  AppSemanticColors get semanticColors =>
      Theme.of(this).extension<AppSemanticColors>() ??
      (Theme.of(this).brightness == Brightness.dark
          ? AppSemanticColors.dark
          : AppSemanticColors.light);

  EstelyPalette get estely =>
      Theme.of(this).extension<EstelyPalette>() ??
      (Theme.of(this).brightness == Brightness.dark
          ? EstelyPalette.dark
          : EstelyPalette.light);
}

/// Material 3 light & dark themes built from Estely-inspired forest/sage tokens.
abstract final class AppTheme {
  static TextTheme _buildTextTheme(Color primaryText, Color secondaryText) {
    return TextTheme(
      displaySmall: TextStyle(
        fontSize: 32,
        height: 38 / 32,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.8,
        color: primaryText,
      ),
      headlineMedium: TextStyle(
        fontSize: 28,
        height: 34 / 28,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.6,
        color: primaryText,
      ),
      headlineSmall: TextStyle(
        fontSize: 26,
        height: 31 / 26,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.5,
        color: primaryText,
      ),
      titleLarge: TextStyle(
        fontSize: 19,
        height: 25 / 19,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
        color: primaryText,
      ),
      titleMedium: TextStyle(
        fontSize: 16,
        height: 22 / 16,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.1,
        color: primaryText,
      ),
      titleSmall: TextStyle(
        fontSize: 14,
        height: 20 / 14,
        fontWeight: FontWeight.w700,
        color: primaryText,
      ),
      bodyLarge: TextStyle(
        fontSize: 15.5,
        height: 23 / 15.5,
        fontWeight: FontWeight.w500,
        color: primaryText,
      ),
      bodyMedium: TextStyle(
        fontSize: 14,
        height: 20 / 14,
        fontWeight: FontWeight.w500,
        color: secondaryText,
      ),
      bodySmall: TextStyle(
        fontSize: 12.5,
        height: 17 / 12.5,
        fontWeight: FontWeight.w500,
        color: secondaryText,
      ),
      labelLarge: TextStyle(
        fontSize: 14,
        height: 20 / 14,
        fontWeight: FontWeight.w700,
        color: primaryText,
      ),
      labelMedium: TextStyle(
        fontSize: 12,
        height: 16 / 12,
        fontWeight: FontWeight.w600,
        color: secondaryText,
      ),
      labelSmall: TextStyle(
        fontSize: 11,
        height: 15 / 11,
        fontWeight: FontWeight.w600,
        color: secondaryText,
      ),
    );
  }

  static ThemeData light() {
    const p = EstelyPalette.light;
    const colorScheme = ColorScheme(
      brightness: Brightness.light,
      primary: Color(0xFF1F332D),
      onPrimary: Color(0xFFF3F6F2),
      primaryContainer: Color(0xFFDCE6DF),
      onPrimaryContainer: Color(0xFF16241F),
      secondary: Color(0xFF2E4A41),
      onSecondary: Color(0xFFF3F6F2),
      secondaryContainer: Color(0xFFDCE6DF),
      onSecondaryContainer: Color(0xFF16241F),
      tertiary: Color(0xFF2C6A45),
      onTertiary: Color(0xFFF3F6F2),
      tertiaryContainer: Color(0xFFDCEFE3),
      onTertiaryContainer: Color(0xFF16241F),
      error: Color(0xFFAC3429),
      onError: Color(0xFFFFFFFF),
      errorContainer: Color(0xFFFBE4E1),
      onErrorContainer: Color(0xFF6B1E17),
      surface: Color(0xFFFBFCFA),
      onSurface: Color(0xFF16241F),
      surfaceContainerLowest: Color(0xFFFBFCFA),
      surfaceContainerLow: Color(0xFFEEF0ED),
      surfaceContainer: Color(0xFFE4E8E4),
      surfaceContainerHigh: Color(0xFFDCE2DC),
      surfaceContainerHighest: Color(0xFFDCE6DF),
      onSurfaceVariant: Color(0xFF56645E),
      outline: Color(0xFFBCC5BE),
      outlineVariant: Color(0xFFD6DCD7),
    );

    return _baseTheme(
      colorScheme: colorScheme,
      palette: p,
      semantic: AppSemanticColors.light,
      textTheme: _buildTextTheme(p.ink, p.muted),
    );
  }

  static ThemeData dark() {
    const p = EstelyPalette.dark;
    const colorScheme = ColorScheme(
      brightness: Brightness.dark,
      primary: Color(0xFFA8D0BD),
      onPrimary: Color(0xFF0E1B17),
      primaryContainer: Color(0xFF1F2C27),
      onPrimaryContainer: Color(0xFFECF2EE),
      secondary: Color(0xFFC0DDCF),
      onSecondary: Color(0xFF0E1B17),
      secondaryContainer: Color(0xFF1F2C27),
      onSecondaryContainer: Color(0xFFECF2EE),
      tertiary: Color(0xFF8DD0A5),
      onTertiary: Color(0xFF0E1B17),
      tertiaryContainer: Color(0xFF163022),
      onTertiaryContainer: Color(0xFFECF2EE),
      error: Color(0xFFF09A8E),
      onError: Color(0xFF3A1412),
      errorContainer: Color(0xFF3A1B19),
      onErrorContainer: Color(0xFFFBDCD9),
      surface: Color(0xFF151E1B),
      onSurface: Color(0xFFECF2EE),
      surfaceContainerLowest: Color(0xFF0D1412),
      surfaceContainerLow: Color(0xFF151E1B),
      surfaceContainer: Color(0xFF1D2824),
      surfaceContainerHigh: Color(0xFF24322C),
      surfaceContainerHighest: Color(0xFF1F2C27),
      onSurfaceVariant: Color(0xFFA0AFA8),
      outline: Color(0xFF394840),
      outlineVariant: Color(0xFF29352F),
    );

    return _baseTheme(
      colorScheme: colorScheme,
      palette: p,
      semantic: AppSemanticColors.dark,
      textTheme: _buildTextTheme(p.ink, p.muted),
    );
  }

  static ThemeData _baseTheme({
    required ColorScheme colorScheme,
    required EstelyPalette palette,
    required AppSemanticColors semantic,
    required TextTheme textTheme,
  }) {
    final isDark = colorScheme.brightness == Brightness.dark;
    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: palette.bg,
      textTheme: textTheme,
      extensions: <ThemeExtension<dynamic>>[semantic, palette],
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: <TargetPlatform, PageTransitionsBuilder>{
          TargetPlatform.android: EstelyPageTransitionsBuilder(),
        },
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: palette.bg,
        foregroundColor: palette.ink,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.titleLarge?.copyWith(
          fontSize: 20,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.3,
        ),
      ),
      cardTheme: CardThemeData(
        color: palette.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
          side: BorderSide(color: palette.line),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: palette.brand,
          foregroundColor: palette.onBrand,
          disabledBackgroundColor: palette.brand.withValues(alpha: 0.42),
          disabledForegroundColor: palette.onBrand.withValues(alpha: 0.8),
          elevation: 0,
          minimumSize: const Size(AppSpacing.minTapTarget, 54),
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
          textStyle: const TextStyle(
            fontSize: 15.5,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.1,
          ),
          shape: const StadiumBorder(),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: palette.ink,
          backgroundColor: palette.surface,
          minimumSize: const Size(AppSpacing.minTapTarget, 52),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
          side: BorderSide(color: palette.line),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          shape: const StadiumBorder(),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: palette.brand,
          minimumSize: const Size(
            AppSpacing.minTapTarget,
            AppSpacing.minTapTarget,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          textStyle: const TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w700,
          ),
          shape: const StadiumBorder(),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: palette.brand,
        foregroundColor: palette.onBrand,
        elevation: isDark ? 2 : 4,
        shape: const StadiumBorder(),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: palette.surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        labelStyle: TextStyle(
          color: palette.muted,
          fontWeight: FontWeight.w600,
        ),
        hintStyle: TextStyle(color: palette.muted, fontWeight: FontWeight.w500),
        prefixIconColor: palette.muted,
        suffixIconColor: palette.muted,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: palette.line),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: palette.line),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: palette.brand, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: palette.negative),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: palette.negative, width: 2),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: palette.surface,
        selectedColor: palette.brand,
        secondarySelectedColor: palette.brand,
        disabledColor: palette.surfaceAlt,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        showCheckmark: false,
        side: BorderSide(color: palette.line),
        shape: const StadiumBorder(),
        labelStyle: TextStyle(
          color: palette.ink,
          fontSize: 13.5,
          fontWeight: FontWeight.w600,
        ),
        secondaryLabelStyle: TextStyle(
          color: palette.onBrand,
          fontSize: 13.5,
          fontWeight: FontWeight.w700,
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return palette.onBrand;
          return palette.surface;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return palette.brand;
          return palette.surfaceAlt;
        }),
        trackOutlineColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return Colors.transparent;
          return palette.line;
        }),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          shape: const WidgetStatePropertyAll<OutlinedBorder>(StadiumBorder()),
          side: WidgetStatePropertyAll<BorderSide>(
            BorderSide(color: palette.line),
          ),
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) return palette.brand;
            return palette.surface;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) return palette.onBrand;
            return palette.ink;
          }),
        ),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: palette.onBrand,
        unselectedLabelColor: palette.muted,
        labelStyle: const TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.w700,
        ),
        unselectedLabelStyle: const TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.w600,
        ),
        indicatorSize: TabBarIndicatorSize.tab,
        dividerColor: palette.line,
        indicator: BoxDecoration(
          color: palette.brand,
          borderRadius: BorderRadius.circular(AppSpacing.pillRadius),
        ),
        splashBorderRadius: BorderRadius.circular(AppSpacing.pillRadius),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: palette.bg,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        dragHandleColor: palette.line,
        dragHandleSize: const Size(36, 4),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppSpacing.sheetRadius),
          ),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: palette.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.featureRadius),
          side: BorderSide(color: palette.line),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isDark ? palette.surfaceAlt : palette.ink,
        contentTextStyle: TextStyle(
          color: isDark ? palette.ink : palette.onBrand,
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      dividerTheme: DividerThemeData(color: palette.line, thickness: 1),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: palette.brand,
        linearTrackColor: palette.surfaceAlt,
      ),
    );
  }
}

class ThemeModeController extends Notifier<ThemeMode> {
  static const String _key = 'app_theme_mode';

  @override
  ThemeMode build() {
    Future<void>.microtask(_load);
    return ThemeMode.system;
  }

  Future<void> _load() async {
    final stored = await ref.read(secureStoreProvider).read(_key);
    final parsed = switch (stored) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
    if (parsed != state) state = parsed;
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    state = mode;
    await ref.read(secureStoreProvider).write(_key, mode.name);
  }
}

final themeModeProvider = NotifierProvider<ThemeModeController, ThemeMode>(
  ThemeModeController.new,
);
