import '../../models/gym.dart';

class SeedGymData {
  SeedGymData._();

  static final DateTime seededAt = DateTime(2026, 1, 1);

  static final List<GymModel> gyms = [
    GymModel(
      id: 'seed-gym-boulder-test',
      name: 'Boulder Test Gym',
      address: 'Seoul Sample District',
      memo: '관리자가 등록해 둔 테스트 암장입니다.',
      createdAt: seededAt,
      updatedAt: seededAt,
    ),
    GymModel(
      id: 'seed-gym-seoul-climbing',
      name: 'Seoul Climbing',
      address: 'Seoul',
      memo: '관리자 등록 샘플 암장입니다.',
      createdAt: seededAt,
      updatedAt: seededAt,
    ),
    GymModel(
      id: 'seed-gym-the-climb-sample',
      name: 'The Climb Sample',
      address: 'Sample City',
      memo: '관리자 등록 샘플 암장입니다.',
      createdAt: seededAt,
      updatedAt: seededAt,
    ),
  ];
}
