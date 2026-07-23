import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import 'models/simulation_beta.dart';
import 'simulation_beta_repository.dart';

final simulationBetasProvider =
    StateNotifierProvider.family<
      SimulationBetaController,
      AsyncValue<List<SimulationBetaModel>>,
      String
    >((ref, routeId) {
      return SimulationBetaController(
        repository: SQLiteSimulationBetaRepository.instance,
        routeId: routeId,
      )..load();
    });

class SimulationBetaController
    extends StateNotifier<AsyncValue<List<SimulationBetaModel>>> {
  SimulationBetaController({required this.repository, required this.routeId})
    : super(const AsyncValue.loading());

  final ISimulationBetaRepository repository;
  final String routeId;

  Future<void> load() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() => repository.getBetasByRouteId(routeId));
  }

  Future<void> saveBeta(SimulationBetaModel beta) async {
    await repository.saveBeta(beta);
    await load();
  }

  Future<void> updateBeta(SimulationBetaModel beta) async {
    await repository.updateBeta(beta);
    await load();
  }

  Future<void> deleteBeta(String id) async {
    await repository.deleteBeta(id);
    await load();
  }
}
