import '../data/seed/seed_wall.dart';
import '../models/wall.dart';

abstract class IWallRepository {
  Future<List<WallModel>> getWalls({String? gymId});
}

class SeedWallRepository implements IWallRepository {
  const SeedWallRepository();

  @override
  Future<List<WallModel>> getWalls({String? gymId}) async {
    return SeedWallData.walls
        .where((wall) => gymId == null || wall.gymId == gymId)
        .toList();
  }
}

// TODO: Firebase 연동 시 IWallRepository 구현체로 교체한다.
// TODO: 관리자 API 연동 시 관리자 등록 벽/섹터 데이터를 이 계층에서 읽는다.
class FirebaseWallRepository implements IWallRepository {
  const FirebaseWallRepository();

  @override
  Future<List<WallModel>> getWalls({String? gymId}) {
    throw UnimplementedError('FirebaseWallRepository is reserved for later.');
  }
}
