import 'package:flutter/widgets.dart';

/// Spacing scale (4pt grid) and radii used across the app.
abstract final class Insets {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;

  static const screen = EdgeInsets.symmetric(horizontal: 20);
  static const card = EdgeInsets.all(16);
}

abstract final class Radii {
  static const double sm = 10;
  static const double md = 14;
  static const double lg = 20;
  static const double xl = 28;
}

const gap4 = SizedBox(width: 4, height: 4);
const gap6 = SizedBox(width: 6, height: 6);
const gap8 = SizedBox(width: 8, height: 8);
const gap12 = SizedBox(width: 12, height: 12);
const gap16 = SizedBox(width: 16, height: 16);
const gap20 = SizedBox(width: 20, height: 20);
const gap24 = SizedBox(width: 24, height: 24);
const gap32 = SizedBox(width: 32, height: 32);

abstract final class Motion {
  static const fast = Duration(milliseconds: 180);
  static const medium = Duration(milliseconds: 320);
  static const slow = Duration(milliseconds: 650);
}
