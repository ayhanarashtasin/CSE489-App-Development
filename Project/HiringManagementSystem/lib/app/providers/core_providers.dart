import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/ids/id_generator.dart';
import '../../core/storage/secure_store.dart';
import '../../core/time/clock.dart';
import '../config/app_config.dart';

/// Core infrastructure providers (overridable in tests).
final appConfigProvider = Provider<AppConfig>(
  (ref) => AppConfig.fromEnvironment(),
);

final clockProvider = Provider<Clock>((ref) => SystemClock());

final idGeneratorProvider = Provider<IdGenerator>((ref) => SecureIdGenerator());

final secureStoreProvider = Provider<SecureStore>(
  (ref) => InMemorySecureStore(),
);
