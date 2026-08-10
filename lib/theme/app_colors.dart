import 'package:flutter/material.dart';

/// Central colour palette for the desktop POS UI.
///
/// Kept deliberately small: a single brand hue, a neutral ramp for the
/// sidebar/tables, and one colour per mobile status so a status reads the
/// same everywhere (badge, table row, dashboard tile).
class AppColors {
  AppColors._();

  // ─── Brand ──────────────────────────────────────────────────
  static const Color primary = Color(0xFF1E40AF);
  static const Color primaryLight = Color(0xFF3B82F6);
  static const Color primaryDark = Color(0xFF1E3A8A);
  static const Color accent = Color(0xFF0891B2);

  // ─── Semantic ───────────────────────────────────────────────
  static const Color success = Color(0xFF059669);
  static const Color warning = Color(0xFFD97706);
  static const Color danger = Color(0xFFDC2626);
  static const Color info = Color(0xFF2563EB);

  // ─── Neutrals (light) ───────────────────────────────────────
  static const Color background = Color(0xFFF1F5F9);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceAlt = Color(0xFFF8FAFC);
  static const Color border = Color(0xFFE2E8F0);
  static const Color textPrimary = Color(0xFF0F172A);
  static const Color textSecondary = Color(0xFF64748B);
  static const Color textMuted = Color(0xFF94A3B8);

  // ─── Neutrals (dark) ────────────────────────────────────────
  static const Color darkBackground = Color(0xFF0B1120);
  static const Color darkSurface = Color(0xFF16203A);
  static const Color darkSurfaceAlt = Color(0xFF1E293B);
  static const Color darkBorder = Color(0xFF334155);

  // ─── Sidebar ────────────────────────────────────────────────
  static const Color sidebar = Color(0xFF0F172A);
  static const Color sidebarActive = Color(0xFF1E40AF);
  static const Color sidebarText = Color(0xFFCBD5E1);

  // ─── Mobile status ──────────────────────────────────────────
  static const Color statusInStock = Color(0xFF059669);
  static const Color statusReserved = Color(0xFFD97706);
  static const Color statusSold = Color(0xFF2563EB);
  static const Color statusReturned = Color(0xFF7C3AED);
  static const Color statusService = Color(0xFFDC2626);

  /// Chart series colours, used by the dashboard and admin reports.
  static const List<Color> chartSeries = [
    Color(0xFF3B82F6),
    Color(0xFF059669),
    Color(0xFFD97706),
    Color(0xFF7C3AED),
    Color(0xFF0891B2),
    Color(0xFFDC2626),
  ];
}
