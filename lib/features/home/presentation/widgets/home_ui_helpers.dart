import 'package:fantasy/features/home/presentation/theme/home_theme.dart';
import 'package:fantasy/features/manager/data/models/fantasy_manager_model.dart';
import 'package:flutter/material.dart';

/// Presentation-only formatting shared by the redesigned Home sections.
///
/// None of these helpers derive domain values; they only format values already
/// resolved by the Home cubit/calculators.

String homeFormatPoints(int points) {
  final digits = points.abs().toString().replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => ',',
  );
  return points < 0 ? '-$digits' : digits;
}

String homeFormatCompactNumber(int? value) {
  if (value == null) return '—';
  final absolute = value.abs();
  final sign = value < 0 ? '-' : '';
  String fixed(double scaled) =>
      scaled.toStringAsFixed(1).replaceAll(RegExp(r'\.0$'), '');
  if (absolute >= 1000000) {
    return '$sign${fixed(absolute / 1000000)}M';
  }
  if (absolute >= 1000) {
    return '$sign${fixed(absolute / 1000)}K';
  }
  return '$sign$absolute';
}

bool homeContainsArabic(String value) =>
    RegExp(r'[\u0600-\u06FF]').hasMatch(value);

String homeFormatMoney(double value) => '£${value.toStringAsFixed(1)}m';

String homeFormatSignedPoints(int points) =>
    points > 0 ? '+${homeFormatPoints(points)}' : homeFormatPoints(points);

String homeFormatAverage(FantasyManagerModel manager) {
  if (manager.totalPlayedGWs <= 0) return '—';
  return (manager.totalPoints / manager.totalPlayedGWs).toStringAsFixed(1);
}

String homeFormatMovement(int? movement) {
  if (movement == null) return '—';
  if (movement == 0) return '• 0';
  final arrow = movement > 0 ? '▲' : '▼';
  final sign = movement > 0 ? '+' : '-';
  return '$arrow $sign${homeFormatCompactNumber(movement.abs())}';
}

String homeFormatChip(String? rawChip) {
  final trimmed = rawChip?.trim() ?? '';
  if (trimmed.isEmpty) return '';
  switch (trimmed.toLowerCase()) {
    case 'triple_captain':
    case '3xc':
      return 'Triple Captain';
    case 'bench_boost':
      return 'Bench Boost';
    case 'free_hit':
      return 'Free Hit';
    case 'wildcard':
      return 'Wildcard';
  }
  return trimmed
      .split(RegExp(r'[_\-\s]+'))
      .where((part) => part.isNotEmpty)
      .map((part) => '${part[0].toUpperCase()}${part.substring(1)}')
      .join(' ');
}

/// Picks a high-contrast foreground for a solid coloured chip.
Color homeForegroundOn(Color background, HomePalette palette) {
  return ThemeData.estimateBrightnessForColor(background) == Brightness.dark
      ? palette.onImageText
      : palette.deepSurface;
}

/// Image-overlay accents always sit on the dark private-league scrim, so they
/// use the approved Dark accent tokens in both Light and Dark themes.
const HomePalette homeOverlayPalette = HomePalette.dark;
