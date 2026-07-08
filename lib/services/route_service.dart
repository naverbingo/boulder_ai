import '../models/route_model.dart';

class RouteService {
  static final RouteService instance = RouteService._internal();

  RouteService._internal();

  final List<ClimbingRoute> _routes = [];

  void saveRoute(ClimbingRoute route) {
    _routes.add(route);
  }

  List<ClimbingRoute> getRoutes() {
    return List.unmodifiable(_routes);
  }

  void deleteRoute(String id) {
    _routes.removeWhere((route) => route.id == id);
  }
}
