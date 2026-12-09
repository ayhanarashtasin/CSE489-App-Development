import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers/core_providers.dart';
import '../../../core/errors/failure.dart';
import '../../../core/errors/result.dart';
import '../../../core/security/deep_link_validator.dart';
import '../../../shared/domain/auth_models.dart';
import '../../../shared/domain/repositories.dart';
import '../data/mock_auth_repository.dart';

enum SessionStatus { bootstrapping, unauthenticated, authenticated, error }

class SessionState {
  const SessionState({
    required this.status,
    this.session,
    this.failure,
    this.onboardingSeen = false,
    this.pendingDeepLink,
    this.activeAttemptId,
  });

  const SessionState.bootstrapping()
    : status = SessionStatus.bootstrapping,
      session = null,
      failure = null,
      onboardingSeen = false,
      pendingDeepLink = null,
      activeAttemptId = null;

  final SessionStatus status;
  final UserSession? session;
  final AppFailure? failure;
  final bool onboardingSeen;
  final String? pendingDeepLink;
  final String? activeAttemptId;

  bool get isAuthenticated =>
      status == SessionStatus.authenticated && session != null;

  SessionState copyWith({
    SessionStatus? status,
    UserSession? session,
    bool clearSession = false,
    AppFailure? failure,
    bool clearFailure = false,
    bool? onboardingSeen,
    String? pendingDeepLink,
    bool clearPendingDeepLink = false,
    String? activeAttemptId,
    bool clearActiveAttemptId = false,
  }) => SessionState(
    status: status ?? this.status,
    session: clearSession ? null : (session ?? this.session),
    failure: clearFailure ? null : (failure ?? this.failure),
    onboardingSeen: onboardingSeen ?? this.onboardingSeen,
    pendingDeepLink: clearPendingDeepLink
        ? null
        : (pendingDeepLink ?? this.pendingDeepLink),
    activeAttemptId: clearActiveAttemptId
        ? null
        : (activeAttemptId ?? this.activeAttemptId),
  );
}

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return MockAuthRepository(
    config: ref.watch(appConfigProvider),
    secureStore: ref.watch(secureStoreProvider),
    clock: ref.watch(clockProvider),
  );
});

class SessionController extends Notifier<SessionState> {
  static const String _onboardingKey = 'demo_onboarding_seen';
  bool _bootstrapStarted = false;

  @override
  SessionState build() {
    if (!_bootstrapStarted) {
      _bootstrapStarted = true;
      Future<void>.microtask(bootstrap);
    }
    return const SessionState.bootstrapping();
  }

  Future<void> bootstrap() async {
    final config = ref.read(appConfigProvider);
    final configErr = config.configurationError;
    if (configErr != null) {
      state = state.copyWith(
        status: SessionStatus.error,
        clearSession: true,
        failure: AppFailure(code: FailureCode.unsupported, message: configErr),
      );
      return;
    }

    final store = ref.read(secureStoreProvider);
    final seenRaw = await store.read(_onboardingKey);
    final onboardingSeen = seenRaw == 'true';

    final repo = ref.read(authRepositoryProvider);
    final restored = await repo.restoreSession();
    switch (restored) {
      case Success<UserSession?>(:final value):
        if (value != null) {
          state = state.copyWith(
            status: SessionStatus.authenticated,
            session: value,
            onboardingSeen: true,
            clearFailure: true,
          );
        } else {
          state = state.copyWith(
            status: SessionStatus.unauthenticated,
            clearSession: true,
            onboardingSeen: onboardingSeen,
            clearFailure: true,
          );
        }
      case Failure<UserSession?>(:final failure):
        state = state.copyWith(
          status: SessionStatus.error,
          clearSession: true,
          failure: failure,
        );
    }
  }

  Future<void> completeOnboarding() async {
    await ref.read(secureStoreProvider).write(_onboardingKey, 'true');
    state = state.copyWith(onboardingSeen: true);
  }

  Future<Result<UserSession>> signInDemo(String userId) async {
    final repo = ref.read(authRepositoryProvider);
    final result = await repo.signInDemo(userId);
    if (result is Success<UserSession>) {
      await ref.read(secureStoreProvider).write(_onboardingKey, 'true');
      state = state.copyWith(
        status: SessionStatus.authenticated,
        session: result.value,
        onboardingSeen: true,
        clearFailure: true,
      );
    }
    return result;
  }

  Future<void> signOut() async {
    await ref.read(authRepositoryProvider).signOut();
    state = SessionState(
      status: SessionStatus.unauthenticated,
      onboardingSeen: state.onboardingSeen,
    );
  }

  void setPendingDeepLink(String? rawLocation) {
    final sanitized = DeepLinkValidator.sanitizeInternalRedirect(rawLocation);
    if (sanitized == state.pendingDeepLink) return;
    state = state.copyWith(
      pendingDeepLink: sanitized,
      clearPendingDeepLink: sanitized == null,
    );
  }

  String? consumePendingDeepLinkForRole(UserRole role) {
    final target = state.pendingDeepLink;
    if (target == null) return null;
    state = state.copyWith(clearPendingDeepLink: true);
    if (role.isCandidate &&
        (target.startsWith('/candidate/') ||
            target.startsWith('/apply/') ||
            target.startsWith('/exam/') ||
            target.startsWith('/attempt/') ||
            target == '/notifications' ||
            target == '/settings')) {
      if (target.startsWith('/apply/')) {
        final jobId = DeepLinkValidator.parseJobIdFromLink(target);
        if (jobId != null) return '/candidate/jobs/$jobId';
        return null;
      }
      return target;
    }
    if (role.isHr &&
        (target.startsWith('/hr/') ||
            target == '/notifications' ||
            target == '/settings')) {
      return target;
    }
    return null;
  }

  void setActiveAttemptId(String? attemptId) {
    if (attemptId == state.activeAttemptId) return;
    state = state.copyWith(
      activeAttemptId: attemptId,
      clearActiveAttemptId: attemptId == null,
    );
  }
}

final sessionControllerProvider =
    NotifierProvider<SessionController, SessionState>(SessionController.new);
