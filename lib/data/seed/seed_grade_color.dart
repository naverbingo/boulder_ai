import '../../models/gym_grade_color.dart';
import '../../models/hold.dart';
import 'seed_gym.dart';

class SeedGradeColorData {
  SeedGradeColorData._();

  static final List<GymGradeColorModel> gradeColors = [
    for (final gym in SeedGymData.gyms) ...[
      GymGradeColorModel(
        id: '${gym.id}-v0-yellow',
        gymId: gym.id,
        grade: 'V0',
        color: HoldColor.yellow,
        createdAt: SeedGymData.seededAt,
        updatedAt: SeedGymData.seededAt,
      ),
      GymGradeColorModel(
        id: '${gym.id}-v1-green',
        gymId: gym.id,
        grade: 'V1',
        color: HoldColor.green,
        createdAt: SeedGymData.seededAt,
        updatedAt: SeedGymData.seededAt,
      ),
      GymGradeColorModel(
        id: '${gym.id}-v2-blue',
        gymId: gym.id,
        grade: 'V2',
        color: HoldColor.blue,
        createdAt: SeedGymData.seededAt,
        updatedAt: SeedGymData.seededAt,
      ),
      GymGradeColorModel(
        id: '${gym.id}-v3-red',
        gymId: gym.id,
        grade: 'V3',
        color: HoldColor.red,
        createdAt: SeedGymData.seededAt,
        updatedAt: SeedGymData.seededAt,
      ),
    ],
  ];
}
