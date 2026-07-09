import '../models/route_model.dart';
import '../services/route_repository.dart';

abstract class IChallengeRouteRepository {
  Future<List<ChallengeRouteModel>> getChallengeRoutes();
  Future<void> saveChallengeRoute(ChallengeRouteModel route);
  Future<void> deleteChallengeRoute(String id);
}

class SqliteChallengeRouteRepository implements IChallengeRouteRepository {
  const SqliteChallengeRouteRepository(this._routeRepository);

  final RouteRepository _routeRepository;

  @override
  Future<List<ChallengeRouteModel>> getChallengeRoutes() {
    return _routeRepository.getRoutes();
  }

  @override
  Future<void> saveChallengeRoute(ChallengeRouteModel route) {
    return _routeRepository.saveRoute(route);
  }

  @override
  Future<void> deleteChallengeRoute(String id) {
    return _routeRepository.deleteRoute(id);
  }
}

// TODO: Firebase 연동 시 IChallengeRouteRepository 구현체로 교체한다.
class FirebaseChallengeRouteRepository implements IChallengeRouteRepository {
  const FirebaseChallengeRouteRepository();

  @override
  Future<List<ChallengeRouteModel>> getChallengeRoutes() {
    throw UnimplementedError(
      'FirebaseChallengeRouteRepository is reserved for later.',
    );
  }

  @override
  Future<void> saveChallengeRoute(ChallengeRouteModel route) {
    throw UnimplementedError(
      'FirebaseChallengeRouteRepository is reserved for later.',
    );
  }

  @override
  Future<void> deleteChallengeRoute(String id) {
    throw UnimplementedError(
      'FirebaseChallengeRouteRepository is reserved for later.',
    );
  }
}
