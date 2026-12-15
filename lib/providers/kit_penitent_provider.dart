import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models/kit_penitent_step.dart';
import '../data/repositories/kit_penitent_repository.dart';

final kitPenitentRepositoryProvider = Provider<KitPenitentRepository>(
  (ref) => KitPenitentRepository(),
);

final kitPenitentStepsProvider = FutureProvider<List<KitPenitentStep>>(
  (ref) => ref.watch(kitPenitentRepositoryProvider).loadSteps(),
);
