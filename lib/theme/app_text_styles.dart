import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Typography tuned for a desktop application: denser and smaller than
/// Material's phone defaults, because tables and forms need to fit a lot
/// of rows into a 1440px window.
class AppTextStyles {
  AppTextStyles._();

  static const String fontFamily = 'Segoe UI';

  static const TextStyle screenTitle = TextStyle(
    fontSize: 22,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.2,
  );

  static const TextStyle sectionTitle = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w700,
  );

  static const TextStyle cardLabel = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w600,
    color: AppColors.textSecondary,
    letterSpacing: 0.3,
  );

  static const TextStyle cardValue = TextStyle(
    fontSize: 26,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.5,
  );

  static const TextStyle tableHeader = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w700,
    color: AppColors.textSecondary,
    letterSpacing: 0.4,
  );

  static const TextStyle tableCell = TextStyle(fontSize: 13);

  static const TextStyle body = TextStyle(fontSize: 13.5);

  static const TextStyle caption = TextStyle(
    fontSize: 11.5,
    color: AppColors.textSecondary,
  );

  /// Tabular figures for internal IDs, IMEIs and bill numbers, so digits
  /// line up when reading down a table column.
  static const TextStyle mono = TextStyle(
    fontSize: 13,
    fontFeatures: [FontFeature.tabularFigures()],
    letterSpacing: 0.4,
  );

  static const TextStyle monoBold = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w700,
    fontFeatures: [FontFeature.tabularFigures()],
    letterSpacing: 0.4,
  );

  static const TextStyle money = TextStyle(
    fontSize: 13.5,
    fontWeight: FontWeight.w600,
    fontFeatures: [FontFeature.tabularFigures()],
  );
}
