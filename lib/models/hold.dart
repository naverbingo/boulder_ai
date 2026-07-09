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
  static const double defaultSize = 20;

  static int _nextId = 1;

  HoldPoint({
    int? id,
    required this.x,
    required this.y,
    required this.type,
    double size = defaultSize,
    this.color = HoldColor.unknown,
    this.hand = true,
    this.foot = true,
    this.match = false,
  }) : id = id ?? _nextId++,
       size = normalizeSize(size) {
    if (id != null && id >= _nextId) {
      _nextId = id + 1;
    }
  }

  final int id;
  double x;
  double y;
  double size;
  HoldType type;
  HoldColor color;
  bool hand;
  bool foot;
  bool match;

  HoldPoint clone() {
    return HoldPoint(
      id: id,
      x: x,
      y: y,
      size: size,
      type: type,
      color: color,
      hand: hand,
      foot: foot,
      match: match,
    );
  }

  static double normalizeSize(double? value) {
    if (value == null || value <= 10) return defaultSize;
    return value;
  }

  Map<String, Object?> toMap(String routeId, int sortOrder) {
    return {
      'id': id,
      'route_id': routeId,
      'x': x,
      'y': y,
      'size': size,
      'type': type.name,
      'color': color.name,
      'hand': hand ? 1 : 0,
      'foot': foot ? 1 : 0,
      'match': match ? 1 : 0,
      'sort_order': sortOrder,
    };
  }

  factory HoldPoint.fromMap(Map<String, Object?> map) {
    final typeName = map['type'] as String? ?? HoldType.normal.name;
    final colorName = map['color'] as String?;

    return HoldPoint(
      id: map['id'] as int?,
      x: (map['x'] as num).toDouble(),
      y: (map['y'] as num).toDouble(),
      size: normalizeSize((map['size'] as num?)?.toDouble()),
      type: HoldType.values.byName(typeName),
      color: colorName == null
          ? HoldColor.unknown
          : HoldColor.values.byName(colorName),
      hand: (map['hand'] as int? ?? 1) == 1,
      foot: (map['foot'] as int? ?? 1) == 1,
      match: (map['match'] as int? ?? 0) == 1,
    );
  }

  Color get markerColor {
    if (color != HoldColor.unknown) {
      return color.materialColor;
    }

    switch (type) {
      case HoldType.start:
        return Colors.greenAccent.shade400;
      case HoldType.top:
        return Colors.redAccent.shade400;
      case HoldType.normal:
        return Colors.orangeAccent.shade400;
    }
  }
}

extension HoldColorMaterial on HoldColor {
  Color get materialColor {
    return switch (this) {
      HoldColor.yellow => Colors.yellowAccent,
      HoldColor.blue => Colors.blueAccent,
      HoldColor.red => Colors.redAccent,
      HoldColor.green => Colors.greenAccent,
      HoldColor.purple => Colors.purpleAccent,
      HoldColor.black => Colors.black,
      HoldColor.white => Colors.white,
      HoldColor.orange => Colors.orangeAccent,
      HoldColor.pink => Colors.pinkAccent,
      HoldColor.gray => Colors.blueGrey,
      HoldColor.unknown => Colors.orangeAccent,
    };
  }
}
