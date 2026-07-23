import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'models/simulation_feasibility.dart';

final reachCheckerProvider = Provider<ReachChecker>((ref) {
  return const ReachChecker();
});
