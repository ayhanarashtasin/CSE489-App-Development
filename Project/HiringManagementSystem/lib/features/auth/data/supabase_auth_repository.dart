import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/errors/failure.dart';
import '../../../shared/domain/auth_models.dart';

class SupabaseAuthRepository {
  SupabaseAuthRepository(this._client, [this._storage]);

  final SupabaseClient _client;
  final LocalStorage? _storage;

  SupabaseClient get client => _client;

  static Future<SupabaseAuthRepository> initialize() async {
    const url = String.fromEnvironment('SUPABASE_URL');
    const key = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');
    final uri = Uri.tryParse(url);
    if (uri == null ||
        uri.host.isEmpty ||
        !uri.hasAuthority ||
        uri.userInfo.isNotEmpty ||
        (uri.path.isNotEmpty && uri.path != '/') ||
        uri.hasQuery ||
        uri.hasFragment ||
        !_usesAllowedTransport(uri) ||
        !key.startsWith('sb_publishable_') ||
        key.length <= 'sb_publishable_'.length) {
      throw const AppFailure(
        code: FailureCode.unsupported,
        message: 'Configure the app with a Supabase project URL and publishable key.',
      );
    }

    final storage = _EncryptedSessionStorage(uri.origin);
    final supabase = await Supabase.initialize(
      url: uri.origin,
      publishableKey: key,
      debug: false,
      authOptions: FlutterAuthClientOptions(
        detectSessionInUri: false,
        localStorage: storage,
      ),
    );
    return SupabaseAuthRepository(supabase.client, storage);
  }

  static bool _usesAllowedTransport(Uri uri) =>
      uri.scheme == 'https' ||
      (kDebugMode &&
          uri.scheme == 'http' &&
          const {'localhost', '127.0.0.1', '10.0.2.2'}.contains(uri.host));

  Stream<AuthState> get changes => _client.auth.onAuthStateChange;

  bool get hasLocalSession => _client.auth.currentSession != null;

  bool get sessionExpired => _client.auth.currentSession?.isExpired ?? true;

  Future<UserSession?> restoreSession() async {
    final cached = _client.auth.currentSession;
    if (cached == null) return null;

    try {
      if (cached.isExpired) await _client.auth.refreshSession();
      final verifiedUser = (await _client.auth.getUser()).user;
      final email = verifiedUser?.email;
      if (verifiedUser == null || email == null) {
        throw const AppFailure(
          code: FailureCode.forbidden,
          message: 'This account requires an email address.',
        );
      }

      final metadata = verifiedUser.userMetadata ?? const <String, dynamic>{};
      final fullName = (metadata['full_name'] as String?)?.trim();
      final displayName = fullName == null || fullName.isEmpty
          ? email
          : fullName;

      // Exam accounts are created by HR invitations. Each new session counts
      // as one of the limited sign-ins, enforced by PostgreSQL.
      if (verifiedUser.appMetadata['account_type'] == 'candidate') {
        await _registerCandidateLogin();
        if (_client.auth.currentUser?.id != verifiedUser.id) return null;
        return UserSession(
          userId: verifiedUser.id,
          email: email,
          displayName: displayName,
          role: UserRole.candidate,
          demoMode: false,
        );
      }

      var memberships = await _loadMemberships(verifiedUser.id);
      if (memberships.isEmpty) {
        // Company details captured at sign-up complete registration on the
        // first verified sign-in, including after email confirmation.
        final company = (metadata['company_name'] as String?)?.trim();
        if (company != null &&
            company.isNotEmpty &&
            fullName != null &&
            fullName.isNotEmpty) {
          await registerCompany(companyName: company, fullName: fullName);
          memberships = await _loadMemberships(verifiedUser.id);
        }
      }
      if (_client.auth.currentUser?.id != verifiedUser.id) return null;
      if (memberships.length > 1) {
        throw const AppFailure(
          code: FailureCode.forbidden,
          message: 'This account has access to multiple organizations. Contact your administrator.',
        );
      }

      final membership = memberships.singleOrNull;
      if (membership == null) {
        return UserSession(
          userId: verifiedUser.id,
          email: email,
          displayName: displayName,
          role: UserRole.hrManager,
          demoMode: false,
          needsCompanySetup: true,
        );
      }
      return UserSession(
        userId: verifiedUser.id,
        email: email,
        displayName: displayName,
        role: switch (membership['role']) {
          'hrManager' => UserRole.hrManager,
          'hrReviewer' => UserRole.hrReviewer,
          _ => throw const AppFailure(
            code: FailureCode.forbidden,
            message: 'This account has an invalid role.',
          ),
        },
        organizationId: membership['organization_id'] as String?,
        organizationName:
            (membership['organizations'] as Map<String, dynamic>?)?['name']
                as String?,
        permissions:
            (membership['permissions'] as List<dynamic>?)?.cast<String>() ??
            const [],
        demoMode: false,
      );
    } on AuthException catch (error) {
      if (error.statusCode == '401' ||
          error.code == 'session_not_found' ||
          error.code == 'refresh_token_not_found' ||
          error.code == 'refresh_token_already_used' ||
          error.code == 'user_not_found' ||
          error.code == 'bad_jwt') {
        await signOut();
        return null;
      }
      rethrow;
    }
  }

  Future<void> signIn(String email, String password) async {
    try {
      await _client.auth.signInWithPassword(email: email, password: password);
    } on AuthException catch (error) {
      throw switch (error.code) {
        'invalid_credentials' => const AppFailure(
          code: FailureCode.unauthorized,
          message: 'The email address or password is incorrect.',
        ),
        'email_not_confirmed' => const AppFailure(
          code: FailureCode.unauthorized,
          message: 'Confirm your email address before signing in.',
        ),
        'over_request_rate_limit' => const AppFailure(
          code: FailureCode.rateLimited,
          message: 'Too many attempts. Try again in a moment.',
        ),
        _ => const AppFailure(
          code: FailureCode.unknown,
          message: 'Could not sign in. Check your connection and try again.',
        ),
      };
    }
  }

  /// Creates a company (HR) account. The company is registered on the first
  /// verified sign-in from the details stored with the account (D021).
  /// Candidates never sign up: HR invitations create their exam accounts.
  ///
  /// Returns `true` when Supabase signed the user in immediately, or `false`
  /// when the project requires email confirmation first.
  Future<bool> signUp(HrSignUp details) async {
    try {
      final response = await _client.auth.signUp(
        email: details.email,
        password: details.password,
        data: {
          'full_name': details.fullName,
          'company_name': details.companyName,
        },
      );
      return response.session != null;
    } on AuthException catch (error) {
      throw switch (error.code) {
        'user_already_exists' || 'email_exists' => const AppFailure(
          code: FailureCode.conflict,
          message:
              'An account with this email already exists. Sign in instead.',
        ),
        'weak_password' => const AppFailure(
          code: FailureCode.validation,
          message: 'Choose a stronger password.',
        ),
        'email_address_invalid' => const AppFailure(
          code: FailureCode.validation,
          message: 'Enter a valid email address.',
        ),
        'signup_disabled' || 'email_provider_disabled' => const AppFailure(
          code: FailureCode.forbidden,
          message: 'New accounts are not being accepted right now.',
        ),
        'over_email_send_rate_limit' ||
        'over_request_rate_limit' => const AppFailure(
          code: FailureCode.rateLimited,
          message: 'Too many sign-up attempts. Try again later.',
        ),
        _ => const AppFailure(
          code: FailureCode.unknown,
          message: 'Could not create the account. Check your connection and try again.',
        ),
      };
    }
  }

  /// Registers a new company with the signed-in account as its HR Manager.
  Future<void> registerCompany({
    required String companyName,
    required String fullName,
  }) async {
    try {
      await _client.rpc<dynamic>(
        'register_company',
        params: {'p_company_name': companyName, 'p_full_name': fullName},
      );
    } on PostgrestException catch (error) {
      throw AppFailure(
        code: error.code == '42501'
            ? FailureCode.forbidden
            : FailureCode.validation,
        message: error.code == '42501' || error.code == '22023'
            ? error.message
            : 'Could not register the company. Try again.',
      );
    }
  }

  Future<List<Map<String, dynamic>>> _loadMemberships(String userId) => _client
      .from('org_memberships')
      .select('organization_id, role, permissions, organizations!inner(name)')
      .eq('user_id', userId)
      .limit(2);

  Future<void> _registerCandidateLogin() async {
    try {
      await _client.rpc<dynamic>('register_candidate_login');
    } on PostgrestException catch (error) {
      if (error.code == 'PT403') {
        await signOut();
        throw AppFailure(code: FailureCode.expired, message: error.message);
      }
      rethrow;
    }
  }

  /// Returns whether Supabase confirmed revocation after clearing this device.
  Future<bool> signOut() async {
    try {
      await _client.auth
          .signOut(scope: SignOutScope.local)
          .timeout(const Duration(seconds: 8));
      return true;
    } on AuthException {
      if (hasLocalSession) rethrow;
      return false;
    } on TimeoutException {
      if (hasLocalSession) rethrow;
      return false;
    } finally {
      await _storage?.removePersistedSession();
    }
  }
}

/// Encrypt the Supabase session with platform-backed storage and namespace it
/// by project.
class _EncryptedSessionStorage extends LocalStorage {
  _EncryptedSessionStorage(String origin) : _key = 'supabase-session:$origin';

  static const _storage = FlutterSecureStorage();
  final String _key;

  @override
  Future<void> initialize() async {}

  @override
  Future<bool> hasAccessToken() => _storage.containsKey(key: _key);

  @override
  Future<String?> accessToken() => _storage.read(key: _key);

  @override
  Future<void> persistSession(String persistSessionString) =>
      _storage.write(key: _key, value: persistSessionString);

  @override
  Future<void> removePersistedSession() => _storage.delete(key: _key);
}

/// Company (HR) sign-up details.
typedef HrSignUp = ({
  String fullName,
  String companyName,
  String email,
  String password,
});
