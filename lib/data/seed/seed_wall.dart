import '../../models/wall.dart';
import 'seed_gym.dart';

class SeedWallData {
  SeedWallData._();

  static final List<WallModel> walls = [
    WallModel(
      id: 'seed-wall-boulder-test-main',
      gymId: 'seed-gym-boulder-test',
      name: 'Main Wall',
      sectorName: 'A Sector',
      memo: '관리자가 등록해 둔 테스트 벽입니다.',
      createdAt: SeedGymData.seededAt,
      updatedAt: SeedGymData.seededAt,
    ),
    WallModel(
      id: 'seed-wall-seoul-slab',
      gymId: 'seed-gym-seoul-climbing',
      name: 'Slab Wall',
      sectorName: 'Balance',
      memo: '관리자 등록 샘플 벽입니다.',
      createdAt: SeedGymData.seededAt,
      updatedAt: SeedGymData.seededAt,
    ),
    WallModel(
      id: 'seed-wall-the-climb-overhang',
      gymId: 'seed-gym-the-climb-sample',
      name: 'Overhang Wall',
      sectorName: 'Power',
      memo: '관리자 등록 샘플 벽입니다.',
      createdAt: SeedGymData.seededAt,
      updatedAt: SeedGymData.seededAt,
    ),
  ];
}
