import 'package:flutter/material.dart';

/// Resolves the Home-local palette from the active Material theme brightness.
///
/// This intentionally reads [Theme.of] instead of modifying the shared
/// [AppThemeColors] extension, so Light, Dark, and System modes continue to be
/// handled by the existing MaterialApp theme resolution.
class HomeTheme {
  HomeTheme._();

  static HomePalette paletteOf(BuildContext context) {
    return paletteFor(Theme.of(context).brightness);
  }

  static HomePalette paletteFor(Brightness brightness) {
    return brightness == Brightness.dark ? HomePalette.dark : HomePalette.light;
  }
}

/// Semantic color tokens used by the redesigned Home surface.
///
/// Token roles:
/// - Normal/status text tokens: [textPrimary], [textMuted], [emerald],
///   [brightEmerald], [softEmerald], [amber], [red], [trendDown],
///   [nationalRank], [worldwideRank], [globalMetaText], and [globalPointsText].
///   These meet WCAG AA 4.5:1 on the documented opaque Light backgrounds and
///   on the base Dark surfaces. Dark [primaryPurple]/[deepPurple] are brand
///   and decorative fills, not normal-text colors.
/// - Image-overlay text: [onImageText] is only for use over the dark
///   [privateScrimMid] / [privateScrimEnd] scrim stops.
/// - Decorative/fill tokens: [primaryPurple], [deepPurple], gradients, borders
///   ([hairline], [border]), and surfaces.
class HomePalette {
  const HomePalette({
    required this.canvas,
    required this.deepSurface,
    required this.cardSurface,
    required this.glassSurface,
    required this.hairline,
    required this.border,
    required this.primaryPurple,
    required this.deepPurple,
    required this.emerald,
    required this.brightEmerald,
    required this.softEmerald,
    required this.amber,
    required this.red,
    required this.trendDown,
    required this.textPrimary,
    required this.textMuted,
    required this.onImageText,
    required this.rankCardStart,
    required this.rankCardMid,
    required this.rankCardEnd,
    required this.spotlightStart,
    required this.spotlightMid,
    required this.spotlightEnd,
    required this.privateScrimStart,
    required this.privateScrimMid,
    required this.privateScrimEnd,
    required this.nationalStart,
    required this.nationalMid,
    required this.nationalEnd,
    required this.worldwideStart,
    required this.worldwideMid,
    required this.worldwideEnd,
    required this.worldwideCardStops,
    required this.nationalRank,
    required this.worldwideRank,
    required this.globalMetaText,
    required this.globalPointsText,
  });

  final Color canvas;
  final Color deepSurface;
  final Color cardSurface;
  final Color glassSurface;
  final Color hairline;
  final Color border;

  final Color primaryPurple;
  final Color deepPurple;
  final Color emerald;
  final Color brightEmerald;
  final Color softEmerald;
  final Color amber;
  final Color red;
  final Color trendDown;

  final Color textPrimary;
  final Color textMuted;
  final Color onImageText;

  final Color rankCardStart;
  final Color rankCardMid;
  final Color rankCardEnd;
  final Color spotlightStart;
  final Color spotlightMid;
  final Color spotlightEnd;

  final Color privateScrimStart;
  final Color privateScrimMid;
  final Color privateScrimEnd;

  final Color nationalStart;
  final Color nationalMid;
  final Color nationalEnd;
  final Color worldwideStart;
  final Color worldwideMid;
  final Color worldwideEnd;
  final List<double> worldwideCardStops;
  final Color nationalRank;
  final Color worldwideRank;
  final Color globalMetaText;
  final Color globalPointsText;

  LinearGradient get rankCardGradient => LinearGradient(
    begin: const Alignment(-0.8, -0.6),
    end: const Alignment(0.8, 0.6),
    colors: [rankCardStart, rankCardMid, rankCardEnd],
    stops: const [0, 0.58, 1],
  );

  LinearGradient get spotlightGradient => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [spotlightStart, spotlightMid, spotlightEnd],
  );

  LinearGradient get privateScrimGradient => LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [privateScrimStart, privateScrimMid, privateScrimEnd],
    stops: const [0, 0.42, 1],
  );

  LinearGradient get nationalCardGradient => LinearGradient(
    begin: const Alignment(-0.75, -0.4),
    end: const Alignment(0.75, 0.4),
    colors: [nationalStart, nationalMid, nationalEnd],
    stops: const [0, 0.6, 1],
  );

  LinearGradient get worldwideCardGradient => LinearGradient(
    begin: const Alignment(-0.75, -0.4),
    end: const Alignment(0.75, 0.4),
    colors: [worldwideStart, worldwideMid, worldwideEnd],
    stops: worldwideCardStops,
  );

  /// Approved Dark tokens from the reference HTML.
  static const dark = HomePalette(
    canvas: Color(0xFF07080D),
    deepSurface: Color(0xFF0E101A),
    cardSurface: Color(0xFF151828),
    glassSurface: Color(0xD1151828),
    hairline: Color(0x0FFFFFFF),
    border: Color(0x1FFFFFFF),
    primaryPurple: Color(0xFF7C5CFF),
    deepPurple: Color(0xFF4C32B8),
    emerald: Color(0xFF10B981),
    brightEmerald: Color(0xFF34D399),
    softEmerald: Color(0xFF6EE7B7),
    amber: Color(0xFFFBBF24),
    red: Color(0xFFEF4444),
    trendDown: Color(0xFFFB7185),
    textPrimary: Color(0xFFFFFFFF),
    textMuted: Color(0xFF94A3B8),
    onImageText: Color(0xFFFFFFFF),
    rankCardStart: Color(0xFF211D3B),
    rankCardMid: Color(0xFF17182B),
    rankCardEnd: Color(0xFF101522),
    spotlightStart: Color(0xFF1A1633),
    spotlightMid: Color(0xFF151828),
    spotlightEnd: Color(0xFF122220),
    privateScrimStart: Color(0x7A0E101A),
    privateScrimMid: Color(0xC70E101A),
    privateScrimEnd: Color(0xF70E101A),
    nationalStart: Color(0x297C5CFF),
    nationalMid: Color(0xC71E293B),
    nationalEnd: Color(0x1A10B981),
    worldwideStart: Color(0x407C5CFF),
    worldwideMid: Color(0xB8312E81),
    worldwideEnd: Color(0x21F59E0B),
    worldwideCardStops: [0, 0.58, 1],
    nationalRank: Color(0xFF67E8F9),
    worldwideRank: Color(0xFFFBBF24),
    globalMetaText: Color(0xFFAAB5C7),
    globalPointsText: Color(0xFFCBD5E1),
  );

  /// Derived Light palette anchored to the reference's Light global-card values.
  static const light = HomePalette(
    canvas: Color(0xFFF6F7FB),
    deepSurface: Color(0xFFFFFFFF),
    cardSurface: Color(0xFFFFFFFF),
    glassSurface: Color(0xE6FFFFFF),
    hairline: Color(0x14172233),
    border: Color(0x1A64748B),
    primaryPurple: Color(0xFF6D4AE8),
    deepPurple: Color(0xFF4C32B8),
    emerald: Color(0xFF047857),
    brightEmerald: Color(0xFF046C4E),
    softEmerald: Color(0xFF065F46),
    amber: Color(0xFF92400E),
    red: Color(0xFFB91C1C),
    trendDown: Color(0xFFBE123C),
    textPrimary: Color(0xFF172033),
    textMuted: Color(0xFF475569),
    onImageText: Color(0xFFFFFFFF),
    rankCardStart: Color(0xFFF1EDFF),
    rankCardMid: Color(0xFFFFFFFF),
    rankCardEnd: Color(0xFFE8F8F1),
    spotlightStart: Color(0xFFEEE9FF),
    spotlightMid: Color(0xFFFFFFFF),
    spotlightEnd: Color(0xFFECFDF5),
    privateScrimStart: Color(0x7A0E101A),
    privateScrimMid: Color(0xC70E101A),
    privateScrimEnd: Color(0xF70E101A),
    nationalStart: Color(0xFFF1EDFF),
    nationalMid: Color(0xFFFFFFFF),
    nationalEnd: Color(0xFFE8F8F1),
    worldwideStart: Color(0xFFEEE9FF),
    worldwideMid: Color(0xFFFFFFFF),
    worldwideEnd: Color(0xFFFFF5DF),
    worldwideCardStops: [0, 0.62, 1],
    nationalRank: Color(0xFF0E7490),
    worldwideRank: Color(0xFF854D0E),
    globalMetaText: Color(0xFF475569),
    globalPointsText: Color(0xFF475569),
  );
}

/// Home-local typography constants backed by bundled font assets.
class HomeTypography {
  HomeTypography._();

  static const String bodyFontFamily = 'PlusJakartaSans';
  static const String numericFontFamily = 'BarlowCondensed';
  static const String arabicFontFamily = 'Cairo';

  static TextStyle body({
    double fontSize = 14,
    FontWeight fontWeight = FontWeight.w400,
    Color? color,
    double? height,
    double? letterSpacing,
    TextDecoration? decoration,
  }) {
    return TextStyle(
      fontFamily: bodyFontFamily,
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      height: height,
      letterSpacing: letterSpacing,
      decoration: decoration,
    );
  }

  static TextStyle numeric({
    double fontSize = 16,
    FontWeight fontWeight = FontWeight.w700,
    Color? color,
    double? height,
    double? letterSpacing,
  }) {
    return TextStyle(
      fontFamily: numericFontFamily,
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      height: height,
      letterSpacing: letterSpacing,
    );
  }

  static TextStyle arabic({
    double fontSize = 14,
    FontWeight fontWeight = FontWeight.w500,
    Color? color,
    double? height,
  }) {
    return TextStyle(
      fontFamily: arabicFontFamily,
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      height: height,
    );
  }
}
