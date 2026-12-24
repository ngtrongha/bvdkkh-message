import 'package:flutter/material.dart';

/// Design tokens mirrored from root `DESIGN.md` — derived from the official
/// Khanh Hoa General Hospital (Bệnh viện Đa khoa Khánh Hòa) emblem.
final class AppTheme {
  const AppTheme._();

  // Official Hospital Brand Colors (Zero purple/violet)
  static const Color primaryBlue = Color(0xFF174595); // Swallow / Wave
  static const Color primaryBlueHover = Color(0xFF113575);
  static const Color primarySoft = Color(0xFFEAF0FA);
  static const Color railNavy = Color(0xFF0E2346);

  static const Color leafGreen = Color(0xFF4FA32E); // Sail / Online
  static const Color leafGreenInk = Color(0xFF2B6E1A); // Accessible text on light
  static const Color leafGreenSoft = Color(0xFFEDF7E8);
  static const Color leafGreenBorder = Color(0xFFCBE6C0);

  static const Color crimsonUrgent = Color(0xFFC61D23); // Asclepius disc / Urgent
  static const Color crimsonSoft = Color(0xFFFCECEC);
  static const Color crimsonBorder = Color(0xFFF5C2C4);

  static const Color dutyAmber = Color(0xFFC97A12);
  static const Color dutyAmberInk = Color(0xFF9A5B0B); // Accessible text on light
  static const Color dutyAmberSoft = Color(0xFFFDF3E7);
  static const Color dutyAmberBorder = Color(0xFFF2D5AE);

  // Motion tokens (unslop spec: single ease-out curve)
  static const Curve motionCurve = Cubic(0.22, 1.0, 0.36, 1.0);
  static const Duration motionFast = Duration(milliseconds: 160);
  static const Duration motionNormal = Duration(milliseconds: 220);
  static const Duration motionEntrance = Duration(milliseconds: 360);

  // Calm Clinical Neutral Ramp
  static const Color canvas = Color(0xFFF4F7FB);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceSubtle = Color(0xFFEBF1F8);
  static const Color border = Color(0xFFDCE4F0);

  static const Color inkPrimary = Color(0xFF0F172A);
  static const Color inkSecondary = Color(0xFF475569);
  static const Color inkMuted = Color(0xFF64748B);
  static const Color onRail = Color(0xFFE2E8F0);
  static const Color onRailMuted = Color(0xFF94A3B8);

  // Backwards-compatible aliases
  static const Color primaryTeal = primaryBlue;
  static const Color medicalBlue = primaryBlue;
  static const Color urgentRed = crimsonUrgent;
  static const Color surfaceSlate = canvas;
  static const Color borderSlate = border;
  static const Color inkSlate = inkPrimary;
  static const Color mutedSlate = inkSecondary;
  static const Color railDark = railNavy;
  static const Color onlineGreen = leafGreen;

  static const String fontFamily = 'Segoe UI';

  static TextStyle tabular(TextStyle base) => base.copyWith(
    fontFeatures: const [FontFeature.tabularFigures()],
  );

  static ThemeData light() {
    const scheme = ColorScheme.light(
      primary: primaryBlue,
      onPrimary: Colors.white,
      secondary: leafGreen,
      onSecondary: Colors.white,
      error: crimsonUrgent,
      onError: Colors.white,
      surface: surface,
      onSurface: inkPrimary,
      outline: border,
    );

    return ThemeData(
      useMaterial3: true,
      fontFamily: fontFamily,
      colorScheme: scheme,
      scaffoldBackgroundColor: canvas,
      extensions: const [HospitalPalette.light],
      dividerTheme: const DividerThemeData(
        color: border,
        thickness: 1,
        space: 1,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: surface,
        foregroundColor: inkPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surfaceSubtle,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 12,
        ),
        hintStyle: const TextStyle(color: inkMuted, fontSize: 13),
        labelStyle: const TextStyle(color: inkSecondary, fontSize: 13),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: primaryBlue, width: 1.5),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: primaryBlue,
          foregroundColor: Colors.white,
          elevation: 0,
          textStyle: const TextStyle(
            fontFamily: fontFamily,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: inkPrimary,
          side: const BorderSide(color: border),
          textStyle: const TextStyle(
            fontFamily: fontFamily,
            fontSize: 13,
            fontWeight: FontWeight.w500,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: surface,
        selectedColor: primarySoft,
        side: const BorderSide(color: border),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
        ),
        labelStyle: const TextStyle(
          fontFamily: fontFamily,
          fontSize: 12,
          fontWeight: FontWeight.w500,
          color: inkSecondary,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: primaryBlue,
          textStyle: const TextStyle(
            fontFamily: fontFamily,
            fontSize: 13,
            fontWeight: FontWeight.w500,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
          side: const WidgetStatePropertyAll(BorderSide(color: border)),
          textStyle: const WidgetStatePropertyAll(
            TextStyle(
              fontFamily: fontFamily,
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) return primarySoft;
            return surface;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) return primaryBlue;
            return inkSecondary;
          }),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        elevation: 6,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: border),
        ),
      ),
    );
  }

  static ThemeData dark() {
    const darkCanvas = Color(0xFF0D1117);
    const darkSurface = Color(0xFF141A24);
    const darkSubtle = Color(0xFF1C2432);
    const darkBorder = Color(0xFF263042);
    const darkPrimary = Color(0xFF60A5FA);
    const darkOnPrimary = Color(0xFF0B1220);
    const darkPrimarySoft = Color(0xFF1A2B45);
    const darkInk = Color(0xFFEEF2F7);
    const darkInkSecondary = Color(0xFFA8B3C5);
    const darkInkMuted = Color(0xFF7D8A9E);
    const darkError = Color(0xFFF87171);

    const scheme = ColorScheme.dark(
      primary: darkPrimary,
      onPrimary: darkOnPrimary,
      secondary: Color(0xFF4CC38A),
      onSecondary: darkOnPrimary,
      error: darkError,
      onError: darkOnPrimary,
      surface: darkSurface,
      onSurface: darkInk,
      outline: darkBorder,
    );

    return ThemeData(
      useMaterial3: true,
      fontFamily: fontFamily,
      colorScheme: scheme,
      scaffoldBackgroundColor: darkCanvas,
      extensions: const [HospitalPalette.dark],
      dividerTheme: const DividerThemeData(
        color: darkBorder,
        thickness: 1,
        space: 1,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: darkSurface,
        foregroundColor: darkInk,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: darkSubtle,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 12,
        ),
        hintStyle: const TextStyle(color: darkInkMuted, fontSize: 13),
        labelStyle: const TextStyle(color: darkInkSecondary, fontSize: 13),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: darkBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: darkBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: darkPrimary, width: 1.5),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: darkPrimary,
          foregroundColor: darkOnPrimary,
          elevation: 0,
          textStyle: const TextStyle(
            fontFamily: fontFamily,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: darkInk,
          side: const BorderSide(color: darkBorder),
          textStyle: const TextStyle(
            fontFamily: fontFamily,
            fontSize: 13,
            fontWeight: FontWeight.w500,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: darkSurface,
        selectedColor: darkPrimarySoft,
        side: const BorderSide(color: darkBorder),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
        ),
        labelStyle: const TextStyle(
          fontFamily: fontFamily,
          fontSize: 12,
          fontWeight: FontWeight.w500,
          color: darkInkSecondary,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: darkPrimary,
          textStyle: const TextStyle(
            fontFamily: fontFamily,
            fontSize: 13,
            fontWeight: FontWeight.w500,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
          side: const WidgetStatePropertyAll(BorderSide(color: darkBorder)),
          textStyle: const WidgetStatePropertyAll(
            TextStyle(
              fontFamily: fontFamily,
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) return darkPrimarySoft;
            return darkSurface;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) return darkPrimary;
            return darkInkSecondary;
          }),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: darkSurface,
        elevation: 6,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: darkBorder),
        ),
      ),
    );
  }
}

/// Semantic color ramp for both Light (morning coastal clinical) and
/// Dark (calm Ink-Graphite night shift) themes.
@immutable
final class HospitalPalette extends ThemeExtension<HospitalPalette> {
  const HospitalPalette({
    required this.canvas,
    required this.surface,
    required this.surfaceSubtle,
    required this.border,
    required this.inkPrimary,
    required this.inkSecondary,
    required this.inkMuted,
    required this.primary,
    required this.primarySoft,
    required this.onPrimary,
    required this.outgoingBubbleBg,
    required this.outgoingBubbleMeta,
    required this.leafGreenDot,
    required this.leafGreenInk,
    required this.leafGreenSoft,
    required this.leafGreenBorder,
    required this.crimsonDot,
    required this.crimsonInk,
    required this.crimsonSoft,
    required this.crimsonBorder,
    required this.amberDot,
    required this.amberInk,
    required this.amberSoft,
    required this.amberBorder,
  });

  final Color canvas;
  final Color surface;
  final Color surfaceSubtle;
  final Color border;
  final Color inkPrimary;
  final Color inkSecondary;
  final Color inkMuted;
  final Color primary;
  final Color primarySoft;
  final Color onPrimary;
  final Color outgoingBubbleBg;
  final Color outgoingBubbleMeta;
  final Color leafGreenDot;
  final Color leafGreenInk;
  final Color leafGreenSoft;
  final Color leafGreenBorder;
  final Color crimsonDot;
  final Color crimsonInk;
  final Color crimsonSoft;
  final Color crimsonBorder;
  final Color amberDot;
  final Color amberInk;
  final Color amberSoft;
  final Color amberBorder;

  static const HospitalPalette light = HospitalPalette(
    canvas: Color(0xFFF4F7FB),
    surface: Color(0xFFFFFFFF),
    surfaceSubtle: Color(0xFFEBF1F8),
    border: Color(0xFFDCE4F0),
    inkPrimary: Color(0xFF0F172A),
    inkSecondary: Color(0xFF475569),
    inkMuted: Color(0xFF64748B),
    primary: Color(0xFF174595),
    primarySoft: Color(0xFFEAF0FA),
    onPrimary: Color(0xFFFFFFFF),
    outgoingBubbleBg: Color(0xFF174595),
    outgoingBubbleMeta: Color(0xFFDBEAFE),
    leafGreenDot: Color(0xFF4FA32E),
    leafGreenInk: Color(0xFF2B6E1A),
    leafGreenSoft: Color(0xFFEDF7E8),
    leafGreenBorder: Color(0xFFCBE6C0),
    crimsonDot: Color(0xFFC61D23),
    crimsonInk: Color(0xFFC61D23),
    crimsonSoft: Color(0xFFFCECEC),
    crimsonBorder: Color(0xFFF5C2C4),
    amberDot: Color(0xFFC97A12),
    amberInk: Color(0xFF9A5B0B),
    amberSoft: Color(0xFFFDF3E7),
    amberBorder: Color(0xFFF2D5AE),
  );

  static const HospitalPalette dark = HospitalPalette(
    canvas: Color(0xFF0D1117),
    surface: Color(0xFF141A24),
    surfaceSubtle: Color(0xFF1C2432),
    border: Color(0xFF263042),
    inkPrimary: Color(0xFFEEF2F7),
    inkSecondary: Color(0xFFA8B3C5),
    inkMuted: Color(0xFF7D8A9E),
    primary: Color(0xFF60A5FA),
    primarySoft: Color(0xFF1A2B45),
    onPrimary: Color(0xFF0B1220),
    outgoingBubbleBg: Color(0xFF174595),
    outgoingBubbleMeta: Color(0xFFDBEAFE),
    leafGreenDot: Color(0xFF4CC38A),
    leafGreenInk: Color(0xFF4CC38A),
    leafGreenSoft: Color(0xFF132920),
    leafGreenBorder: Color(0xFF214D3A),
    crimsonDot: Color(0xFFF87171),
    crimsonInk: Color(0xFFF87171),
    crimsonSoft: Color(0xFF2B1519),
    crimsonBorder: Color(0xFF5E232C),
    amberDot: Color(0xFFE6A23C),
    amberInk: Color(0xFFE6A23C),
    amberSoft: Color(0xFF292014),
    amberBorder: Color(0xFF57411F),
  );

  @override
  HospitalPalette copyWith({
    Color? canvas,
    Color? surface,
    Color? surfaceSubtle,
    Color? border,
    Color? inkPrimary,
    Color? inkSecondary,
    Color? inkMuted,
    Color? primary,
    Color? primarySoft,
    Color? onPrimary,
    Color? outgoingBubbleBg,
    Color? outgoingBubbleMeta,
    Color? leafGreenDot,
    Color? leafGreenInk,
    Color? leafGreenSoft,
    Color? leafGreenBorder,
    Color? crimsonDot,
    Color? crimsonInk,
    Color? crimsonSoft,
    Color? crimsonBorder,
    Color? amberDot,
    Color? amberInk,
    Color? amberSoft,
    Color? amberBorder,
  }) {
    return HospitalPalette(
      canvas: canvas ?? this.canvas,
      surface: surface ?? this.surface,
      surfaceSubtle: surfaceSubtle ?? this.surfaceSubtle,
      border: border ?? this.border,
      inkPrimary: inkPrimary ?? this.inkPrimary,
      inkSecondary: inkSecondary ?? this.inkSecondary,
      inkMuted: inkMuted ?? this.inkMuted,
      primary: primary ?? this.primary,
      primarySoft: primarySoft ?? this.primarySoft,
      onPrimary: onPrimary ?? this.onPrimary,
      outgoingBubbleBg: outgoingBubbleBg ?? this.outgoingBubbleBg,
      outgoingBubbleMeta: outgoingBubbleMeta ?? this.outgoingBubbleMeta,
      leafGreenDot: leafGreenDot ?? this.leafGreenDot,
      leafGreenInk: leafGreenInk ?? this.leafGreenInk,
      leafGreenSoft: leafGreenSoft ?? this.leafGreenSoft,
      leafGreenBorder: leafGreenBorder ?? this.leafGreenBorder,
      crimsonDot: crimsonDot ?? this.crimsonDot,
      crimsonInk: crimsonInk ?? this.crimsonInk,
      crimsonSoft: crimsonSoft ?? this.crimsonSoft,
      crimsonBorder: crimsonBorder ?? this.crimsonBorder,
      amberDot: amberDot ?? this.amberDot,
      amberInk: amberInk ?? this.amberInk,
      amberSoft: amberSoft ?? this.amberSoft,
      amberBorder: amberBorder ?? this.amberBorder,
    );
  }

  @override
  HospitalPalette lerp(ThemeExtension<HospitalPalette>? other, double t) {
    if (other is! HospitalPalette) return this;
    return HospitalPalette(
      canvas: Color.lerp(canvas, other.canvas, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceSubtle: Color.lerp(surfaceSubtle, other.surfaceSubtle, t)!,
      border: Color.lerp(border, other.border, t)!,
      inkPrimary: Color.lerp(inkPrimary, other.inkPrimary, t)!,
      inkSecondary: Color.lerp(inkSecondary, other.inkSecondary, t)!,
      inkMuted: Color.lerp(inkMuted, other.inkMuted, t)!,
      primary: Color.lerp(primary, other.primary, t)!,
      primarySoft: Color.lerp(primarySoft, other.primarySoft, t)!,
      onPrimary: Color.lerp(onPrimary, other.onPrimary, t)!,
      outgoingBubbleBg: Color.lerp(outgoingBubbleBg, other.outgoingBubbleBg, t)!,
      outgoingBubbleMeta:
          Color.lerp(outgoingBubbleMeta, other.outgoingBubbleMeta, t)!,
      leafGreenDot: Color.lerp(leafGreenDot, other.leafGreenDot, t)!,
      leafGreenInk: Color.lerp(leafGreenInk, other.leafGreenInk, t)!,
      leafGreenSoft: Color.lerp(leafGreenSoft, other.leafGreenSoft, t)!,
      leafGreenBorder: Color.lerp(leafGreenBorder, other.leafGreenBorder, t)!,
      crimsonDot: Color.lerp(crimsonDot, other.crimsonDot, t)!,
      crimsonInk: Color.lerp(crimsonInk, other.crimsonInk, t)!,
      crimsonSoft: Color.lerp(crimsonSoft, other.crimsonSoft, t)!,
      crimsonBorder: Color.lerp(crimsonBorder, other.crimsonBorder, t)!,
      amberDot: Color.lerp(amberDot, other.amberDot, t)!,
      amberInk: Color.lerp(amberInk, other.amberInk, t)!,
      amberSoft: Color.lerp(amberSoft, other.amberSoft, t)!,
      amberBorder: Color.lerp(amberBorder, other.amberBorder, t)!,
    );
  }
}

extension HospitalPaletteContext on BuildContext {
  HospitalPalette get palette =>
      Theme.of(this).extension<HospitalPalette>() ?? HospitalPalette.light;
}
