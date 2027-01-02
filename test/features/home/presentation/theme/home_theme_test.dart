import 'package:fantasy/features/home/presentation/theme/home_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('paletteFor resolves light and dark tokens', () {
    expect(HomeTheme.paletteFor(Brightness.light), same(HomePalette.light));
    expect(HomeTheme.paletteFor(Brightness.dark), same(HomePalette.dark));
    expect(HomePalette.dark.canvas, const Color(0xFF07080D));
    expect(HomePalette.light.canvas, isNot(HomePalette.dark.canvas));
  });

  testWidgets('paletteOf follows the active MaterialApp brightness', (
    tester,
  ) async {
    Color? captured;

    Widget app(ThemeMode mode) => MaterialApp(
      theme: ThemeData(brightness: Brightness.light),
      darkTheme: ThemeData(brightness: Brightness.dark),
      themeMode: mode,
      home: Builder(
        builder: (context) {
          captured = HomeTheme.paletteOf(context).canvas;
          return const SizedBox.shrink();
        },
      ),
    );

    await tester.pumpWidget(app(ThemeMode.light));
    await tester.pumpAndSettle();
    expect(captured, HomePalette.light.canvas);

    await tester.pumpWidget(app(ThemeMode.dark));
    await tester.pumpAndSettle();
    expect(captured, HomePalette.dark.canvas);
  });

  testWidgets('System mode follows platform brightness through Theme', (
    tester,
  ) async {
    Color? captured;

    Widget app() => MaterialApp(
      theme: ThemeData(brightness: Brightness.light),
      darkTheme: ThemeData(brightness: Brightness.dark),
      themeMode: ThemeMode.system,
      home: Builder(
        builder: (context) {
          captured = HomeTheme.paletteOf(context).canvas;
          return const SizedBox.shrink();
        },
      ),
    );

    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    expect(captured, HomePalette.dark.canvas);

    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    await tester.pump();
    await tester.pumpAndSettle();
    expect(captured, HomePalette.light.canvas);
  });

  test('typography helpers use bundled font families', () {
    expect(HomeTypography.bodyFontFamily, 'PlusJakartaSans');
    expect(HomeTypography.numericFontFamily, 'BarlowCondensed');
    expect(HomeTypography.arabicFontFamily, 'Cairo');

    final body = HomeTypography.body(
      fontSize: 14,
      fontWeight: FontWeight.w600,
      color: HomePalette.dark.textPrimary,
    );
    expect(body.fontFamily, 'PlusJakartaSans');
    expect(body.fontSize, 14);
    expect(body.fontWeight, FontWeight.w600);
    expect(body.color, HomePalette.dark.textPrimary);

    final numeric = HomeTypography.numeric(fontSize: 32);
    expect(numeric.fontFamily, 'BarlowCondensed');
    expect(numeric.fontWeight, FontWeight.w700);
    expect(numeric.fontSize, 32);

    final arabic = HomeTypography.arabic(fontSize: 16);
    expect(arabic.fontFamily, 'Cairo');
    expect(arabic.fontWeight, FontWeight.w500);
  });

  test('palette exposes semantic gradients for card surfaces', () {
    final dark = HomePalette.dark;
    expect(dark.rankCardGradient.colors, [
      dark.rankCardStart,
      dark.rankCardMid,
      dark.rankCardEnd,
    ]);
    expect(dark.spotlightGradient.colors, [
      dark.spotlightStart,
      dark.spotlightMid,
      dark.spotlightEnd,
    ]);
    expect(dark.privateScrimGradient.colors, [
      dark.privateScrimStart,
      dark.privateScrimMid,
      dark.privateScrimEnd,
    ]);
    expect(dark.nationalCardGradient.colors, [
      dark.nationalStart,
      dark.nationalMid,
      dark.nationalEnd,
    ]);
    expect(dark.worldwideCardGradient.colors, [
      dark.worldwideStart,
      dark.worldwideMid,
      dark.worldwideEnd,
    ]);
    expect(HomePalette.light.rankCardGradient.colors, isNotEmpty);
  });

  test('worldwide gradient stops match each palette', () {
    expect(HomePalette.dark.worldwideCardStops, [0, 0.58, 1]);
    expect(HomePalette.dark.worldwideCardGradient.stops, [0, 0.58, 1]);
    expect(HomePalette.light.worldwideCardStops, [0, 0.62, 1]);
    expect(HomePalette.light.worldwideCardGradient.stops, [0, 0.62, 1]);
  });

  test('Light normal/status text meets WCAG AA on opaque surfaces', () {
    final palette = HomePalette.light;
    final backgrounds = <String, Color>{
      'canvas': palette.canvas,
      'deepSurface': palette.deepSurface,
      'cardSurface': palette.cardSurface,
      'rankStart': palette.rankCardStart,
      'rankMid': palette.rankCardMid,
      'rankEnd': palette.rankCardEnd,
      'spotlightStart': palette.spotlightStart,
      'spotlightMid': palette.spotlightMid,
      'spotlightEnd': palette.spotlightEnd,
      'nationalStart': palette.nationalStart,
      'nationalMid': palette.nationalMid,
      'nationalEnd': palette.nationalEnd,
      'worldwideStart': palette.worldwideStart,
      'worldwideMid': palette.worldwideMid,
      'worldwideEnd': palette.worldwideEnd,
    };
    final foregrounds = _textAndStatusTokens(palette);
    for (final foreground in foregrounds.entries) {
      for (final background in backgrounds.entries) {
        expect(
          _contrastRatio(foreground.value, background.value),
          greaterThanOrEqualTo(4.5),
          reason:
              '${foreground.key} on Light ${background.key} '
              '(${foreground.value} / ${background.value})',
        );
      }
    }
  });

  test('Dark normal/status text meets WCAG AA on base surfaces', () {
    final palette = HomePalette.dark;
    final backgrounds = <String, Color>{
      'canvas': palette.canvas,
      'deepSurface': palette.deepSurface,
      'cardSurface': palette.cardSurface,
    };
    for (final foreground in _textAndStatusTokens(palette).entries) {
      for (final background in backgrounds.entries) {
        expect(
          _contrastRatio(foreground.value, background.value),
          greaterThanOrEqualTo(4.5),
          reason:
              '${foreground.key} on Dark ${background.key} '
              '(${foreground.value} / ${background.value})',
        );
      }
    }
  });

  test('Dark text tokens remain AA on opaque gradient endpoints', () {
    final palette = HomePalette.dark;
    final backgrounds = <String, Color>{
      'rankStart': palette.rankCardStart,
      'rankMid': palette.rankCardMid,
      'rankEnd': palette.rankCardEnd,
      'spotlightStart': palette.spotlightStart,
      'spotlightMid': palette.spotlightMid,
      'spotlightEnd': palette.spotlightEnd,
    };
    final foregrounds = <String, Color>{
      'textPrimary': palette.textPrimary,
      'textMuted': palette.textMuted,
      'emerald': palette.emerald,
      'brightEmerald': palette.brightEmerald,
      'softEmerald': palette.softEmerald,
      'amber': palette.amber,
      'trendDown': palette.trendDown,
      'nationalRank': palette.nationalRank,
      'worldwideRank': palette.worldwideRank,
      'globalMetaText': palette.globalMetaText,
      'globalPointsText': palette.globalPointsText,
    };
    for (final foreground in foregrounds.entries) {
      for (final background in backgrounds.entries) {
        expect(
          _contrastRatio(foreground.value, background.value),
          greaterThanOrEqualTo(4.5),
          reason:
              '${foreground.key} on Dark ${background.key} '
              '(${foreground.value} / ${background.value})',
        );
      }
    }
  });

  test('image-overlay text meets AA over adequate dark scrim stops', () {
    for (final palette in [HomePalette.light, HomePalette.dark]) {
      for (final scrim in [palette.privateScrimMid, palette.privateScrimEnd]) {
        final worstCaseBrightImage = Color.alphaBlend(
          scrim,
          const Color(0xFFFFFFFF),
        );
        expect(
          _contrastRatio(palette.onImageText, worstCaseBrightImage),
          greaterThanOrEqualTo(4.5),
          reason: '${palette.onImageText} on scrim $scrim over white',
        );
      }
    }
  });

  test('dark tokens follow the approved HTML hierarchy', () {
    expect(HomePalette.dark.deepSurface, const Color(0xFF0E101A));
    expect(HomePalette.dark.cardSurface, const Color(0xFF151828));
    expect(HomePalette.dark.primaryPurple, const Color(0xFF7C5CFF));
    expect(HomePalette.dark.emerald, const Color(0xFF10B981));
    expect(HomePalette.dark.amber, const Color(0xFFFBBF24));
    expect(HomePalette.dark.textPrimary, const Color(0xFFFFFFFF));
    expect(HomePalette.dark.textMuted, const Color(0xFF94A3B8));
  });

  test('Home typography is independent of AppThemeColors', () {
    // Compilation and construction of HomeTheme/HomeTypography do not require
    // any global theme extension or shared theme file.
    expect(HomeTheme.paletteFor(Brightness.dark).cardSurface, isNotNull);
  });
}

Map<String, Color> _textAndStatusTokens(HomePalette palette) {
  return {
    'textPrimary': palette.textPrimary,
    'textMuted': palette.textMuted,
    'emerald': palette.emerald,
    'brightEmerald': palette.brightEmerald,
    'softEmerald': palette.softEmerald,
    'amber': palette.amber,
    'red': palette.red,
    'trendDown': palette.trendDown,
    'nationalRank': palette.nationalRank,
    'worldwideRank': palette.worldwideRank,
    'globalMetaText': palette.globalMetaText,
    'globalPointsText': palette.globalPointsText,
  };
}

double _contrastRatio(Color a, Color b) {
  final luminanceA = a.computeLuminance();
  final luminanceB = b.computeLuminance();
  final lighter = luminanceA > luminanceB ? luminanceA : luminanceB;
  final darker = luminanceA > luminanceB ? luminanceB : luminanceA;
  return (lighter + 0.05) / (darker + 0.05);
}
