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
    this.match = true,
    this.allowFootMatch = true,
    this.normalizedWidth,
    this.normalizedHeight,
    this.rotationDegree = 0,
    this.sizeConfidence,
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
  bool allowFootMatch;
  double? normalizedWidth;
  double? normalizedHeight;
  double rotationDegree;
  double? sizeConfidence;

  bool get allowHandMatch => match;

  set allowHandMatch(bool value) {
    match = value;
  }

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
      allowFootMatch: allowFootMatch,
      normalizedWidth: normalizedWidth,
      normalizedHeight: normalizedHeight,
      rotationDegree: rotationDegree,
      sizeConfidence: sizeConfidence,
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
      match: (map['match'] as int? ?? 1) == 1,
      allowFootMatch: (map['allow_foot_match'] as int? ?? 1) == 1,
      normalizedWidth: (map['normalized_width'] as num?)?.toDouble(),
      normalizedHeight: (map['normalized_height'] as num?)?.toDouble(),
      rotationDegree: (map['rotation_degree'] as num?)?.toDouble() ?? 0,
      sizeConfidence: (map['size_confidence'] as num?)?.toDouble(),
    );
  }

  double get effectiveNormalizedWidth =>
      normalizedWidth ?? (size / 1000).clamp(0.01, 0.30).toDouble();

  double get effectiveNormalizedHeight =>
      normalizedHeight ?? effectiveNormalizedWidth;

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
