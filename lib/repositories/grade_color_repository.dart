import '../data/seed/seed_grade_color.dart';
import '../models/gym_grade_color.dart';

abstract class IGradeColorRepository {
  Future<List<GymGradeColorModel>> getGradeColors({String? gymId});
}

class SeedGradeColorRepository implements IGradeColorRepository {
  const SeedGradeColorRepository();

  @override
  Future<List<GymGradeColorModel>> getGradeColors({String? gymId}) async {
    return SeedGradeColorData.gradeColors
        .where((item) => gymId == null || item.gymId == gymId)
        .toList();
  }
}

// TODO: 관리자 API 연동 시 암장별 난이도 색상표를 이 구현체로 교체한다.
class FirebaseGradeColorRepository implements IGradeColorRepository {
  const FirebaseGradeColorRepository();

  @override
  Future<List<GymGradeColorModel>> getGradeColors({String? gymId}) {
    throw UnimplementedError(
      'FirebaseGradeColorRepository is reserved for later.',
    );
  }
}
