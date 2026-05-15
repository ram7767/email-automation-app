import 'package:flutter/material.dart';

class AppColors {
  AppColors._();
  static const bg = Color(0xFF0B0F19);
  static const surface = Color(0xFF131825);
  static const surface2 = Color(0xFF1B2030);
  static const border = Color(0xFF262C3D);
  static const text = Color(0xFFE6E9F0);
  static const textMuted = Color(0xFF9AA3B2);
  static const primary = Color(0xFF6366F1);
  static const primaryHover = Color(0xFF4F46E5);
  static const success = Color(0xFF10B981);
  static const warning = Color(0xFFF59E0B);
  static const danger = Color(0xFFEF4444);
  static const focusRing = Color(0xFF818CF8);
}

class AppRadius {
  AppRadius._();
  static const sm = 6.0;
  static const md = 10.0;
  static const lg = 14.0;
}

class AppSpace {
  AppSpace._();
  static const x1 = 4.0;
  static const x2 = 8.0;
  static const x3 = 12.0;
  static const x4 = 16.0;
  static const x6 = 24.0;
  static const x8 = 32.0;
}

class AppMotion {
  AppMotion._();
  static const fast = Duration(milliseconds: 120);
  static const mid = Duration(milliseconds: 220);
  static const curve = Curves.easeOutCubic;
}
