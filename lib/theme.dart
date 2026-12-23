import 'package:flutter/material.dart';

/// Colours of the website (src/app.css). Neutral greys do the layout; colour only appears on
/// file types and on selection.
class Look extends ThemeExtension<Look> {
  const Look._({
    required this.page, required this.surface, required this.wash, required this.hover, required this.line, required this.edge, required this.ink, required this.mute,
    required this.accent, required this.pick, required this.danger, required this.notice,
  });

  static const light = Look._(
    page: Color(0xfff5f5f5), surface: Color(0xffffffff), wash: Color(0xfff5f5f5), hover: Color(0xffebebeb), line: Color(0xffe6e6e6), edge: Color(0xffc9c9c9),
    ink: Color(0xff1b1b1b), mute: Color(0xff696969), accent: Color(0xff0b63ce), pick: Color(0xffd9e8fc), danger: Color(0xffc22a1f), notice: Color(0xfffdecea),
  );
  static const dark = Look._(
    page: Color(0xff121212), surface: Color(0xff1b1b1b), wash: Color(0xff262626), hover: Color(0xff333333), line: Color(0xff303030), edge: Color(0xff505050),
    ink: Color(0xffececec), mute: Color(0xffa3a3a3), accent: Color(0xff72aef8), pick: Color(0xff20364f), danger: Color(0xffff9186), notice: Color(0xff3f211e),
  );

  final Color page, surface, wash, hover, line, edge, ink, mute, accent, pick, danger, notice;

  @override
  Look copyWith() => this;
  @override
  Look lerp(Look? other, double t) => t < 0.5 || other == null ? this : other;
}

extension LookContext on BuildContext {
  Look get look => Theme.of(this).extension<Look>()!;
  bool get isDark => Theme.of(this).brightness == Brightness.dark;
}

ThemeData themeFor(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final c = dark ? Look.dark : Look.light;
  TextStyle text(double size, FontWeight weight, {double height = 1.4, double spacing = 0, Color? color}) =>
      TextStyle(fontFamily: 'Hanken', fontSize: size, fontWeight: weight, height: height, letterSpacing: spacing, color: color ?? c.ink);

  return ThemeData(
    brightness: brightness,
    fontFamily: 'Hanken',
    scaffoldBackgroundColor: c.surface,
    canvasColor: c.surface,
    splashFactory: InkSparkle.splashFactory,
    splashColor: c.ink.withValues(alpha: 0.08),
    highlightColor: c.ink.withValues(alpha: 0.04),
    colorScheme: ColorScheme.fromSeed(seedColor: c.accent, brightness: brightness).copyWith(
      primary: c.ink, onPrimary: c.surface, surface: c.surface, onSurface: c.ink, onSurfaceVariant: c.mute, secondary: c.accent,
      outline: c.edge, outlineVariant: c.line, error: c.danger, surfaceTint: Colors.transparent,
    ),
    extensions: [c],
    textTheme: TextTheme(
      headlineSmall: text(24, FontWeight.w600, height: 1.33, spacing: -0.48), // login
      titleSmall: text(18, FontWeight.w600, height: 1.35, spacing: -0.2), // page titles
      titleLarge: text(17, FontWeight.w600, height: 1.35), // dialogs
      titleMedium: text(14, FontWeight.w500, height: 1.43), // file names, buttons, menus
      bodyLarge: text(15, FontWeight.w400),
      bodyMedium: text(14, FontWeight.w400, height: 1.43),
      bodySmall: text(12.5, FontWeight.w400, height: 1.45, color: c.mute), // sizes and dates
      labelLarge: text(14, FontWeight.w500, height: 1.43),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 40),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        backgroundColor: c.ink,
        foregroundColor: c.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        textStyle: text(14, FontWeight.w500),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 40),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        foregroundColor: c.ink,
        side: BorderSide(color: c.line),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        textStyle: text(14, FontWeight.w500),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(0, 40),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        foregroundColor: c.ink,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        textStyle: text(14, FontWeight.w500),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(foregroundColor: c.mute, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
    ),
    inputDecorationTheme: InputDecorationTheme(
      hintStyle: text(15, FontWeight.w400, color: c.mute),
      errorStyle: text(13, FontWeight.w400, color: c.danger),
      errorMaxLines: 4,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: c.edge)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: c.accent, width: 2)),
      errorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: c.danger)),
      focusedErrorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: c.danger, width: 2)),
    ),
    textSelectionTheme: TextSelectionThemeData(cursorColor: c.accent, selectionColor: c.accent.withValues(alpha: 0.3), selectionHandleColor: c.accent),
    popupMenuTheme: PopupMenuThemeData(
      color: c.surface,
      elevation: 8,
      shadowColor: Colors.black38,
      menuPadding: const EdgeInsets.all(4),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: c.line)),
    ),
    drawerTheme: DrawerThemeData(backgroundColor: c.page, width: 272, elevation: 0, shape: const RoundedRectangleBorder(), scrimColor: Colors.black.withValues(alpha: 0.3)),
    dialogTheme: DialogThemeData(
      backgroundColor: c.surface,
      insetPadding: const EdgeInsets.all(16),
      constraints: const BoxConstraints(maxWidth: 400),
      barrierColor: Colors.black.withValues(alpha: 0.35),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: c.surface,
      elevation: 8,
      insetPadding: const EdgeInsets.all(16),
      contentTextStyle: text(14, FontWeight.w400),
      actionTextColor: c.accent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: c.line)),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: c.accent, linearTrackColor: Colors.transparent),
    dividerTheme: DividerThemeData(color: c.line, space: 1, thickness: 1),
  );
}
