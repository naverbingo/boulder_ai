import 'package:flutter/material.dart';

enum HoldType { start, normal, top }

enum HoldColor {
  yellow,
  blue,
  red,
  green,
  purple,
  black,
  white,
  orange,
  pink,
  gray,
  unknown,
}

class HoldPoint {
  static int _nextId = 1;

  final int id;
  double x;
  double y;
  double size;
  HoldType type;
  HoldColor color;
  bool hand;
  bool foot;
  bool match;

  HoldPoint({
    int? id,
    required this.x,
    required this.y,
    required this.type,
    this.size = 10,
    this.color = HoldColor.unknown,
    this.hand = true,
    this.foot = true,
    this.match = false,
  }) : id = id ?? _nextId++;

  Color get markerColor {
    switch (type) {
      case HoldType.start:
        return Colors.green;
      case HoldType.top:
        return Colors.red;
      case HoldType.normal:
        return Colors.orange;
    }
  }
}
