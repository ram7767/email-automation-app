import 'package:flutter/widgets.dart';

enum WindowSize { compact, medium, expanded, large, extraLarge }

class Breakpoints {
  Breakpoints._();
  static const double medium = 600;
  static const double expanded = 840;
  static const double large = 1200;
  static const double extraLarge = 1600;

  static WindowSize sizeFor(double width) {
    if (width < medium) return WindowSize.compact;
    if (width < expanded) return WindowSize.medium;
    if (width < large) return WindowSize.expanded;
    if (width < extraLarge) return WindowSize.large;
    return WindowSize.extraLarge;
  }

  static WindowSize of(BuildContext context) =>
      sizeFor(MediaQuery.sizeOf(context).width);
}
