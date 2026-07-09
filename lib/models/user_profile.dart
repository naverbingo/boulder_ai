class UserProfile {
  const UserProfile({
    this.favoriteGymIds = const {},
    this.heightCm,
    this.armSpanCm,
    this.legLengthCm,
    this.boltHoleSpacingCm = 20.0,
  });

  final Set<String> favoriteGymIds;
  final double? heightCm;
  final double? armSpanCm;
  final double? legLengthCm;
  final double boltHoleSpacingCm;

  bool get hasBodyInfo =>
      heightCm != null && armSpanCm != null && legLengthCm != null;

  double? get apeIndex {
    final height = heightCm;
    final armSpan = armSpanCm;
    if (height == null || armSpan == null) return null;
    return armSpan - height;
  }

  UserProfile copyWith({
    Set<String>? favoriteGymIds,
    double? heightCm,
    double? armSpanCm,
    double? legLengthCm,
    double? boltHoleSpacingCm,
  }) {
    return UserProfile(
      favoriteGymIds: favoriteGymIds ?? this.favoriteGymIds,
      heightCm: heightCm ?? this.heightCm,
      armSpanCm: armSpanCm ?? this.armSpanCm,
      legLengthCm: legLengthCm ?? this.legLengthCm,
      boltHoleSpacingCm: boltHoleSpacingCm ?? this.boltHoleSpacingCm,
    );
  }
}
