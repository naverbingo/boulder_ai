import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/legacy.dart';

import 'simulation_display_settings.dart';

final simulationDisplaySettingsProvider =
    StateNotifierProvider<
      SimulationDisplaySettingsController,
      SimulationDisplaySettings
    >((ref) => SimulationDisplaySettingsController()..load());

class SimulationDisplaySettingsController
    extends StateNotifier<SimulationDisplaySettings> {
  SimulationDisplaySettingsController()
    : super(defaultSimulationDisplaySettings);

  static const _fileName = 'boulder_ai_simulation_display_settings_v1.json';

  File get _file => File('${Directory.systemTemp.path}/$_fileName');

  Future<void> load() async {
    if (!kDebugMode) return;
    try {
      if (!_file.existsSync()) return;
      final data = jsonDecode(await _file.readAsString());
      if (data is Map<String, Object?>) {
        state = SimulationDisplaySettings.fromJson(data);
      }
    } catch (error, stackTrace) {
      developer.log(
        'Failed to load simulation display settings.',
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
        'Simulation display settings saved: ${jsonEncode(state.toJson())}',
        name: 'BoulderAI.Simulation',
      );
    } catch (error, stackTrace) {
      developer.log(
        'Failed to save simulation display settings.',
        name: 'BoulderAI.Simulation',
        error: error,
        stackTrace: stackTrace,
      );
    }
  }

  Future<void> restoreDefaults() async {
    state = defaultSimulationDisplaySettings;
    await save();
  }

  void logCurrent() {
    if (!kDebugMode) return;
    developer.log(
      'Simulation display settings: ${jsonEncode(state.toJson())}',
      name: 'BoulderAI.Simulation',
    );
  }

  void update(SimulationDisplaySettings value) {
    state = value;
  }
}
