import 'package:drift_flutter/drift_flutter.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/native/native_secure_exam_port.dart';
import '../../core/storage/demo_authority.dart';
import '../../core/storage/demo_database.dart';
import '../../features/proctoring/data/simulated_proctoring_port.dart';
import '../../shared/domain/repositories.dart';
import 'core_providers.dart';

final demoDatabaseProvider = Provider<DemoDatabase>((ref) {
  final db = DemoDatabase(driftDatabase(name: 'hr_recruitment_demo'));
  ref.onDispose(db.close);
  return db;
});

final demoAuthorityProvider = Provider<DemoAuthority>((ref) {
  return DemoAuthority(
    db: ref.watch(demoDatabaseProvider),
    config: ref.watch(appConfigProvider),
    clock: ref.watch(clockProvider),
    ids: ref.watch(idGeneratorProvider),
  );
});

final recruitmentRepositoryProvider = Provider<RecruitmentRepository>(
  (ref) => ref.watch(demoAuthorityProvider),
);

final assessmentRepositoryProvider = Provider<AssessmentRepository>(
  (ref) => ref.watch(demoAuthorityProvider),
);

final examRepositoryProvider = Provider<ExamRepository>(
  (ref) => ref.watch(demoAuthorityProvider),
);

final notificationRepositoryProvider = Provider<NotificationRepository>(
  (ref) => ref.watch(demoAuthorityProvider),
);

final interviewRepositoryProvider = Provider<InterviewRepository>(
  (ref) => ref.watch(demoAuthorityProvider),
);

final incidentRepositoryProvider = Provider<IncidentRepository>(
  (ref) => ref.watch(demoAuthorityProvider),
);

final demoAdminProvider = Provider<DemoAdminPort>(
  (ref) => ref.watch(demoAuthorityProvider),
);

final proctoringPortProvider = Provider<ProctoringPort>((ref) {
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    return NativeSecureExamPort();
  }
  final port = SimulatedProctoringPort();
  ref.onDispose(port.dispose);
  return port;
});

/// Monotonic tick incremented after local mutations so shared HR & Candidate
/// screens refresh cleanly from Drift without duplicating state.
class DataRevisionNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void bump() => state = state + 1;
}

final dataRevisionProvider = NotifierProvider<DataRevisionNotifier, int>(
  DataRevisionNotifier.new,
);
