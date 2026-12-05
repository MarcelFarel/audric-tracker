import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

/// Semantic color tokens for "Almanak Elevasi Harian" (Impeccable seed:75620466454c8641).
@immutable
class AppColorTokens extends ThemeExtension<AppColorTokens> {
  const AppColorTokens({
    required this.heroShell,
    required this.heroOnShell,
    required this.heroMuted,
    required this.heroChartTrack,
    required this.heroChartLine,
    required this.canvas,
    required this.bandSubtle,
    required this.cardSurface,
    required this.hairline,
    required this.protein,
    required this.carbs,
    required this.fat,
    required this.fiber,
    required this.whoWarnFg,
    required this.whoWarnBg,
    required this.whoWarnBorder,
    required this.whoOkFg,
    required this.whoOkBg,
    required this.microLowFg,
  });

  final Color heroShell;
  final Color heroOnShell;
  final Color heroMuted;
  final Color heroChartTrack;
  final Color heroChartLine;
  final Color canvas;
  final Color bandSubtle;
  final Color cardSurface;
  final Color hairline;
  final Color protein;
  final Color carbs;
  final Color fat;
  final Color fiber;
  final Color whoWarnFg;
  final Color whoWarnBg;
  final Color whoWarnBorder;
  final Color whoOkFg;
  final Color whoOkBg;
  final Color microLowFg;

  static const light = AppColorTokens(
    heroShell: Color(0xFF0E4D5C),
    heroOnShell: Color(0xFFFFFFFF),
    heroMuted: Color(0xFFB9DCE4),
    heroChartTrack: Color(0x73062128),
    heroChartLine: Color(0xFF8CE4F0),
    canvas: Color(0xFFF1F5F7),
    bandSubtle: Color(0xFFE7EFF2),
    cardSurface: Color(0xFFFFFFFF),
    hairline: Color(0xFFD9E4E8),
    protein: Color(0xFF1D6FA5),
    carbs: Color(0xFFC98A1A),
    fat: Color(0xFF7A5C43),
    fiber: Color(0xFF2F7A4D),
    whoWarnFg: Color(0xFFB42318),
    whoWarnBg: Color(0xFFFDECE9),
    whoWarnBorder: Color(0xFFF7C7BE),
    whoOkFg: Color(0xFF1E643B),
    whoOkBg: Color(0xFFE4F3EA),
    microLowFg: Color(0xFFB45309),
  );

  static const dark = AppColorTokens(
    heroShell: Color(0xFF0A2E38),
    heroOnShell: Color(0xFFF2F9FB),
    heroMuted: Color(0xFF9AC5D0),
    heroChartTrack: Color(0x8A04151A),
    heroChartLine: Color(0xFF67D9E8),
    canvas: Color(0xFF0F1419),
    bandSubtle: Color(0xFF162028),
    cardSurface: Color(0xFF1B2730),
    hairline: Color(0xFF263540),
    protein: Color(0xFF5AA9E6),
    carbs: Color(0xFFE5B04B),
    fat: Color(0xFFC39C7B),
    fiber: Color(0xFF52B778),
    whoWarnFg: Color(0xFFFCA5A5),
    whoWarnBg: Color(0xFF3B1816),
    whoWarnBorder: Color(0xFF6B2A26),
    whoOkFg: Color(0xFF86EFAC),
    whoOkBg: Color(0xFF153222),
    microLowFg: Color(0xFFFBBF24),
  );

  @override
  AppColorTokens copyWith({
    Color? heroShell,
    Color? heroOnShell,
    Color? heroMuted,
    Color? heroChartTrack,
    Color? heroChartLine,
    Color? canvas,
    Color? bandSubtle,
    Color? cardSurface,
    Color? hairline,
    Color? protein,
    Color? carbs,
    Color? fat,
    Color? fiber,
    Color? whoWarnFg,
    Color? whoWarnBg,
    Color? whoWarnBorder,
    Color? whoOkFg,
    Color? whoOkBg,
    Color? microLowFg,
  }) => AppColorTokens(
    heroShell: heroShell ?? this.heroShell,
    heroOnShell: heroOnShell ?? this.heroOnShell,
    heroMuted: heroMuted ?? this.heroMuted,
    heroChartTrack: heroChartTrack ?? this.heroChartTrack,
    heroChartLine: heroChartLine ?? this.heroChartLine,
    canvas: canvas ?? this.canvas,
    bandSubtle: bandSubtle ?? this.bandSubtle,
    cardSurface: cardSurface ?? this.cardSurface,
    hairline: hairline ?? this.hairline,
    protein: protein ?? this.protein,
    carbs: carbs ?? this.carbs,
    fat: fat ?? this.fat,
    fiber: fiber ?? this.fiber,
    whoWarnFg: whoWarnFg ?? this.whoWarnFg,
    whoWarnBg: whoWarnBg ?? this.whoWarnBg,
    whoWarnBorder: whoWarnBorder ?? this.whoWarnBorder,
    whoOkFg: whoOkFg ?? this.whoOkFg,
    whoOkBg: whoOkBg ?? this.whoOkBg,
    microLowFg: microLowFg ?? this.microLowFg,
  );

  @override
  AppColorTokens lerp(ThemeExtension<AppColorTokens>? other, double t) {
    if (other is! AppColorTokens) return this;
    return AppColorTokens(
      heroShell: Color.lerp(heroShell, other.heroShell, t)!,
      heroOnShell: Color.lerp(heroOnShell, other.heroOnShell, t)!,
      heroMuted: Color.lerp(heroMuted, other.heroMuted, t)!,
      heroChartTrack: Color.lerp(heroChartTrack, other.heroChartTrack, t)!,
      heroChartLine: Color.lerp(heroChartLine, other.heroChartLine, t)!,
      canvas: Color.lerp(canvas, other.canvas, t)!,
      bandSubtle: Color.lerp(bandSubtle, other.bandSubtle, t)!,
      cardSurface: Color.lerp(cardSurface, other.cardSurface, t)!,
      hairline: Color.lerp(hairline, other.hairline, t)!,
      protein: Color.lerp(protein, other.protein, t)!,
      carbs: Color.lerp(carbs, other.carbs, t)!,
      fat: Color.lerp(fat, other.fat, t)!,
      fiber: Color.lerp(fiber, other.fiber, t)!,
      whoWarnFg: Color.lerp(whoWarnFg, other.whoWarnFg, t)!,
      whoWarnBg: Color.lerp(whoWarnBg, other.whoWarnBg, t)!,
      whoWarnBorder: Color.lerp(whoWarnBorder, other.whoWarnBorder, t)!,
      whoOkFg: Color.lerp(whoOkFg, other.whoOkFg, t)!,
      whoOkBg: Color.lerp(whoOkBg, other.whoOkBg, t)!,
      microLowFg: Color.lerp(microLowFg, other.microLowFg, t)!,
    );
  }
}

extension AppTokensContext on BuildContext {
  AppColorTokens get tokens =>
      Theme.of(this).extension<AppColorTokens>() ?? AppColorTokens.light;
}

class AppTheme {
  const AppTheme._();

  static TextStyle mono({
    double fontSize = 12,
    FontWeight fontWeight = FontWeight.w600,
    Color? color,
  }) => GoogleFonts.robotoMono(
    fontSize: fontSize,
    fontWeight: fontWeight,
    color: color,
    fontFeatures: const [FontFeature.tabularFigures()],
  );

  static ThemeData light() {
    const tokens = AppColorTokens.light;
    final colorScheme = const ColorScheme.light(
      primary: Color(0xFF0E4D5C),
      onPrimary: Colors.white,
      primaryContainer: Color(0xFFD3ECEF),
      onPrimaryContainer: Color(0xFF07323C),
      secondary: Color(0xFF1D6FA5),
      onSecondary: Colors.white,
      secondaryContainer: Color(0xFFDCECF8),
      onSecondaryContainer: Color(0xFF0D3A57),
      surface: Color(0xFFF1F5F7),
      onSurface: Color(0xFF0F1D24),
      surfaceContainerLowest: Color(0xFFFFFFFF),
      surfaceContainerLow: Color(0xFFEBF1F4),
      surfaceContainer: Color(0xFFE7EFF2),
      surfaceContainerHigh: Color(0xFFDCE6EA),
      onSurfaceVariant: Color(0xFF4A6470),
      outline: Color(0xFFB5C7CE),
      outlineVariant: Color(0xFFD9E4E8),
      error: Color(0xFFC83E2B),
      onError: Colors.white,
    );
    return _buildTheme(colorScheme, tokens);
  }

  static ThemeData dark() {
    const tokens = AppColorTokens.dark;
    final colorScheme = const ColorScheme.dark(
      primary: Color(0xFF5AC4D4),
      onPrimary: Color(0xFF042229),
      primaryContainer: Color(0xFF124653),
      onPrimaryContainer: Color(0xFFD0F1F6),
      secondary: Color(0xFF5AA9E6),
      onSecondary: Color(0xFF072338),
      secondaryContainer: Color(0xFF143854),
      onSecondaryContainer: Color(0xFFD7ECFC),
      surface: Color(0xFF0F1419),
      onSurface: Color(0xFFEAF2F5),
      surfaceContainerLowest: Color(0xFF0B1014),
      surfaceContainerLow: Color(0xFF141C23),
      surfaceContainer: Color(0xFF162028),
      surfaceContainerHigh: Color(0xFF1F2D37),
      onSurfaceVariant: Color(0xFF93AAB5),
      outline: Color(0xFF3E5360),
      outlineVariant: Color(0xFF263540),
      error: Color(0xFFF87171),
      onError: Color(0xFF3B0B0B),
    );
    return _buildTheme(colorScheme, tokens);
  }

  static ThemeData _buildTheme(ColorScheme scheme, AppColorTokens tokens) {
    final baseText = GoogleFonts.robotoTextTheme(
      scheme.brightness == Brightness.dark
          ? ThemeData.dark().textTheme
          : ThemeData.light().textTheme,
    ).apply(
      bodyColor: scheme.onSurface,
      displayColor: scheme.onSurface,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: tokens.canvas,
      textTheme: baseText,
      extensions: [tokens],
      dividerTheme: DividerThemeData(
        color: tokens.hairline,
        thickness: 1,
        space: 1,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: tokens.heroShell,
        foregroundColor: tokens.heroOnShell,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: tokens.cardSurface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: scheme.primaryContainer,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        height: 70,
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final active = states.contains(WidgetState.selected);
          return IconThemeData(
            color: active ? scheme.onPrimaryContainer : scheme.onSurfaceVariant,
          );
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final active = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 12,
            fontWeight: active ? FontWeight.w700 : FontWeight.w500,
            color: active ? scheme.primary : scheme.onSurfaceVariant,
          );
        }),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: tokens.heroShell,
        foregroundColor: tokens.heroOnShell,
        elevation: 3,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: tokens.cardSurface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: tokens.hairline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: tokens.hairline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: scheme.primary, width: 1.5),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: tokens.cardSurface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
      ),
    );
  }
}
