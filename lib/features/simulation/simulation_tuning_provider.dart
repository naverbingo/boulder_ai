import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/legacy.dart';

import 'simulation_motion_tuning.dart';

final simulationTuningProvider =
    StateNotifierProvider<SimulationTuningController, SimulationMotionTuning>(
      (ref) => SimulationTuningController()..load(),
    );

class SimulationTuningController extends StateNotifier<SimulationMotionTuning> {
  SimulationTuningController() : super(defaultSimulationMotionTuning);

  static const _fileName = 'boulder_ai_simulation_tuning_v1.json';

  File get _file => File('${Directory.systemTemp.path}/$_fileName');

  Future<void> load() async {
    if (!kDebugMode) return;
    try {
      if (!_file.existsSync()) return;
      final data = jsonDecode(await _file.readAsString());
      if (data is Map<String, Object?>) {
        state = SimulationMotionTuning.fromJson(data);
      }
    } catch (error, stackTrace) {
      developer.log(
        'Failed to load simulation tuning.',
        name: 'BoulderAI.Simulation',
        error: error,
        stackTrace: stackTrace,
      );
    }
  }

  Future<void> save() async {
    if (!kDebugMode) return;
    try {
      await _file.writeAsString(
        const JsonEncoder.withIndent('  ').convert(state.toJson()),
      );
      developer.log(
        'Simulation tuning saved: ${jsonEncode(state.toJson())}',
        name: 'BoulderAI.Simulation',
      );
    } catch (error, stackTrace) {
      developer.log(
        'Failed to save simulation tuning.',
        name: 'BoulderAI.Simulation',
        error: error,
        stackTrace: stackTrace,
      );
    }
  }

  Future<void> restoreDefaults() async {
    state = defaultSimulationMotionTuning;
    await save();
  }

  void logCurrent() {
    if (!kDebugMode) return;
    developer.log(
      'Simulation tuning: ${jsonEncode(state.toJson())}',
      name: 'BoulderAI.Simulation',
    );
  }

  void update(SimulationMotionTuning value) {
    state = value;
  }
}
