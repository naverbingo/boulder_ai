import '../data/seed/seed_gym.dart';
import '../models/gym.dart';

abstract class IGymRepository {
  Future<List<GymModel>> getGyms();
}

class SeedGymRepository implements IGymRepository {
  const SeedGymRepository();

  @override
  Future<List<GymModel>> getGyms() async {
    return SeedGymData.gyms;
  }
}

// TODO: Firebase 연동 시 IGymRepository 구현체로 교체한다.
// TODO: 관리자 API 연동 시 관리자 등록 암장 데이터를 이 계층에서 읽는다.
class FirebaseGymRepository implements IGymRepository {
  const FirebaseGymRepository();

  @override
  Future<List<GymModel>> getGyms() {
    throw UnimplementedError('FirebaseGymRepository is reserved for later.');
  }
}
