import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/errors/failure.dart';
import '../../../shared/domain/auth_models.dart';
import '../data/supabase_auth_repository.dart';

final supabaseAuthRepositoryProvider = FutureProvider<SupabaseAuthRepository>(
  (ref) => SupabaseAuthRepository.initialize(),
  retry: (_, _) => null,
);

final connectedSessionProvider =
    AsyncNotifierProvider<ConnectedSessionController, UserSession?>(
      ConnectedSessionController.new,
      retry: (_, _) => null,
    );

class ConnectedSessionController extends AsyncNotifier<UserSession?> {
  static const _recheckInterval = Duration(minutes: 1);

  bool _signingOut = false;
  bool _refreshing = false;
  int _sessionGeneration = 0;

  String? signOutNotice;

  @override
  Future<UserSession?> build() async {
    final auth = await ref.watch(supabaseAuthRepositoryProvider.future);
    final subscription = auth.changes.listen(
      (change) {
        switch (change.event) {
          case AuthChangeEvent.signedOut:
            if (!_signingOut && (state.hasValue || state.hasError)) {
              _sessionGeneration++;
              state = const AsyncData(null);
            }
          case AuthChangeEvent.tokenRefreshed:
            unawaited(refreshSession());
          default:
            break;
        }
      },
      onError: (Object error, StackTrace stackTrace) {
        if (state.hasValue && state.value != null && auth.sessionExpired) {
          state = AsyncError(error, stackTrace);
        }
      },
    );
    final lifecycle = AppLifecycleListener(
      onResume: () => unawaited(refreshSession()),
    );
    final recheck = Timer.periodic(_recheckInterval, (_) {
      if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
        unawaited(refreshSession());
      }
    });
    ref.onDispose(() {
      recheck.cancel();
      lifecycle.dispose();
      unawaited(subscription.cancel());
    });
    return _restoreOrSignOut(auth);
  }

  /// A spent or expired exam login signs the device out with a notice.
  Future<UserSession?> _restoreOrSignOut(SupabaseAuthRepository auth) async {
    try {
      return await auth.restoreSession();
    } on AppFailure catch (error) {
      if (error.code != FailureCode.expired) rethrow;
      signOutNotice = error.message;
      return null;
    }
  }

  Future<void> signIn(String email, String password) async {
    final auth = await ref.read(supabaseAuthRepositoryProvider.future);
    await auth.signIn(email, password);
    if (!ref.mounted) return;
    signOutNotice = null;
    state = const AsyncLoading();
    final restored = await AsyncValue.guard(auth.restoreSession);
    if (!ref.mounted) return;
    if (restored case AsyncError(:final error)
        when error is AppFailure && error.code == FailureCode.expired) {
      state = const AsyncData(null);
      throw error;
    }
    state = restored;
  }

  /// Creates a company (HR) account. Returns a notice to show on the sign-in
  /// form when the project requires email confirmation, or `null` once the
  /// user is signed in.
  Future<String?> signUp(HrSignUp details) async {
    final auth = await ref.read(supabaseAuthRepositoryProvider.future);
    final signedIn = await auth.signUp(details);
    if (!signedIn) {
      return 'Check ${details.email} for a confirmation link. After confirming, sign in to finish setting up ${details.companyName}.';
    }
    if (!ref.mounted) return null;
    signOutNotice = null;
    state = const AsyncLoading();
    final restored = await AsyncValue.guard(auth.restoreSession);
    if (ref.mounted) state = restored;
    return null;
  }

  /// Registers the signed-in account's company, then reloads its role.
  Future<void> registerCompany({
    required String companyName,
    required String fullName,
  }) async {
    final auth = await ref.read(supabaseAuthRepositoryProvider.future);
    await auth.registerCompany(companyName: companyName, fullName: fullName);
    if (!ref.mounted) return;
    _sessionGeneration++;
    final restored = await AsyncValue.guard(auth.restoreSession);
    if (ref.mounted) state = restored;
  }

  Future<void> signOut() async {
    if (_signingOut) return;
    _signingOut = true;
    _sessionGeneration++;
    state = const AsyncLoading();
    final result = await AsyncValue.guard<UserSession?>(() async {
      final auth = await ref.read(supabaseAuthRepositoryProvider.future);
      final revoked = await auth.signOut();
      signOutNotice = revoked ? null : 'Signed out on this device. Server sign-out could not be confirmed.';
      return null;
    });
    _signingOut = false;
    if (ref.mounted) state = result;
  }

  Future<void> refreshSession() async {
    if (_signingOut || _refreshing || state.isLoading) return;
    final auth = ref.read(supabaseAuthRepositoryProvider).value;
    if (auth == null || !auth.hasLocalSession) return;

    _refreshing = true;
    final generation = _sessionGeneration;
    final result = await AsyncValue.guard(() => _restoreOrSignOut(auth));
    _refreshing = false;
    if (ref.mounted && generation == _sessionGeneration) {
      // Keep an active signed-in session intact across transient resume network hiccups
      // so an in-progress exam is never unmounted unexpectedly.
      if (state.asData?.value != null && result.hasError) return;
      if (state == result) {
        ref.notifyListeners();
      } else {
        state = result;
      }
    }
  }

  void retry() {
    if (ref.read(supabaseAuthRepositoryProvider).hasError) {
      ref.invalidate(supabaseAuthRepositoryProvider);
    }
    ref.invalidateSelf();
  }
}
