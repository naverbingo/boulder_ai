import 'package:flutter_riverpod/legacy.dart';

import '../models/user_profile.dart';

final userProfileProvider =
    StateNotifierProvider<UserProfileController, UserProfile>((ref) {
      return UserProfileController();
    });

class UserProfileController extends StateNotifier<UserProfile> {
  UserProfileController() : super(const UserProfile());

  void toggleFavoriteGym(String gymId) {
    final nextIds = {...state.favoriteGymIds};
    if (nextIds.contains(gymId)) {
      nextIds.remove(gymId);
    } else {
      nextIds.add(gymId);
    }
    state = state.copyWith(favoriteGymIds: nextIds);
  }

  void updateBodyInfo({
    required double heightCm,
    required double armSpanCm,
    required double legLengthCm,
    double? boltHoleSpacingCm,
  }) {
    state = state.copyWith(
      heightCm: heightCm,
      armSpanCm: armSpanCm,
      legLengthCm: legLengthCm,
      boltHoleSpacingCm: boltHoleSpacingCm,
    );
  }
}
