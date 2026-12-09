import '../../../app/config/app_config.dart';
import '../../../core/errors/failure.dart';
import '../../../core/errors/result.dart';
import '../../../core/storage/secure_store.dart';
import '../../../core/time/clock.dart';
import '../../../shared/domain/auth_models.dart';
import '../../../shared/domain/repositories.dart';

/// Deterministic synthetic demo authentication repository.
///
/// Uses fictional `@demo.invalid` accounts only. Fails closed if accidentally
/// invoked when [AppConfig.isConnected] is true.
class MockAuthRepository implements AuthRepository {
  MockAuthRepository({
    required this.config,
    required this.secureStore,
    required this.clock,
  }) {
    _seedProfiles();
  }

  static const String _sessionKey = 'demo_active_user_id';

  final AppConfig config;
  final SecureStore secureStore;
  final Clock clock;
  final Map<String, CandidateProfile> _profiles = <String, CandidateProfile>{};

  static final List<UserSession> _demoAccounts = List<UserSession>.unmodifiable(
    <UserSession>[
      UserSession(
        userId: 'usr_cand_01',
        displayName: 'Sam Rivera (Demo)',
        email: 'sam.rivera@demo.invalid',
        role: UserRole.candidate,
        permissions: const <String>['applications:own', 'exam:own'],
        demoMode: true,
      ),
      UserSession(
        userId: 'usr_cand_02',
        displayName: 'Maya Chen (Demo)',
        email: 'maya.chen@demo.invalid',
        role: UserRole.candidate,
        permissions: const <String>['applications:own', 'exam:own'],
        demoMode: true,
      ),
      UserSession(
        userId: 'usr_hr_01',
        displayName: 'Alex Morgan (HR Manager)',
        email: 'alex.morgan@demo.invalid',
        role: UserRole.hrManager,
        organizationId: 'org_demo_01',
        organizationName: 'Northstar Labs (Demo)',
        permissions: const <String>[
          'jobs:write',
          'applications:review',
          'assessments:write',
          'results:publish',
          'incidents:review',
          'interviews:write',
        ],
        demoMode: true,
      ),
      UserSession(
        userId: 'usr_hr_02',
        displayName: 'Jordan Patel (HR Reviewer)',
        email: 'jordan.patel@demo.invalid',
        role: UserRole.hrReviewer,
        organizationId: 'org_demo_01',
        organizationName: 'Northstar Labs (Demo)',
        permissions: const <String>['applications:review', 'incidents:review'],
        demoMode: true,
      ),
    ],
  );

  void _seedProfiles() {
    final now = clock.nowUtc();
    _profiles['usr_cand_01'] = CandidateProfile(
      candidateId: 'usr_cand_01',
      displayName: 'Sam Rivera (Demo)',
      email: 'sam.rivera@demo.invalid',
      phone: '+1-555-0101',
      education: 'BSc Computer Science, Demo State University (2026)',
      skills: const <String>['Flutter', 'Dart', 'SQL', 'Python', 'Git'],
      portfolioUrls: const <String>['https://example.invalid/sam-rivera'],
      updatedAt: now,
    );
    _profiles['usr_cand_02'] = CandidateProfile(
      candidateId: 'usr_cand_02',
      displayName: 'Maya Chen (Demo)',
      email: 'maya.chen@demo.invalid',
      phone: '+1-555-0102',
      education: 'BBA Operations & Analytics, Demo College (2026)',
      skills: const <String>[
        'Financial Modeling',
        'SQL',
        'Excel',
        'Operations',
      ],
      portfolioUrls: const <String>['https://example.invalid/maya-chen'],
      updatedAt: now,
    );
  }

  void resetProfiles() {
    _profiles.clear();
    _seedProfiles();
  }

  @override
  List<UserSession> listDemoAccounts() {
    if (config.isConnected) return const <UserSession>[];
    return _demoAccounts;
  }

  @override
  Future<Result<UserSession?>> restoreSession() async {
    if (config.isConnected) {
      return const Failure<UserSession?>(
        AppFailure(
          code: FailureCode.unsupported,
          message: 'Mock auth is disabled in connected mode.',
        ),
      );
    }
    final userId = await secureStore.read(_sessionKey);
    if (userId == null || userId.isEmpty) {
      return const Success<UserSession?>(null);
    }
    for (final account in _demoAccounts) {
      if (account.userId == userId) {
        return Success<UserSession?>(account);
      }
    }
    await secureStore.delete(_sessionKey);
    return const Success<UserSession?>(null);
  }

  @override
  Future<Result<UserSession>> signInDemo(String userId) async {
    if (config.isConnected) {
      return const Failure<UserSession>(
        AppFailure(
          code: FailureCode.forbidden,
          message: 'Demo sign-in is disabled in connected builds.',
        ),
      );
    }
    for (final account in _demoAccounts) {
      if (account.userId == userId) {
        await secureStore.write(_sessionKey, account.userId);
        return Success<UserSession>(account);
      }
    }
    return const Failure<UserSession>(
      AppFailure(
        code: FailureCode.notFound,
        message: 'Selected demo account does not exist.',
      ),
    );
  }

  @override
  Future<Result<void>> signOut() async {
    await secureStore.delete(_sessionKey);
    return const Success<void>(null);
  }

  @override
  Future<Result<CandidateProfile>> getCandidateProfile(
    UserSession session,
  ) async {
    if (!session.role.isCandidate) {
      return const Failure<CandidateProfile>(
        AppFailure(
          code: FailureCode.forbidden,
          message: 'Only candidates have a candidate profile.',
        ),
      );
    }
    final existing = _profiles[session.userId];
    if (existing != null) {
      return Success<CandidateProfile>(existing);
    }
    final created = CandidateProfile(
      candidateId: session.userId,
      displayName: session.displayName,
      email: session.email,
      updatedAt: clock.nowUtc(),
    );
    _profiles[session.userId] = created;
    return Success<CandidateProfile>(created);
  }

  @override
  Future<Result<CandidateProfile>> updateCandidateProfile(
    UserSession session,
    CandidateProfile profile,
  ) async {
    if (!session.role.isCandidate || profile.candidateId != session.userId) {
      return const Failure<CandidateProfile>(
        AppFailure(
          code: FailureCode.forbidden,
          message: 'You can only edit your own candidate profile.',
        ),
      );
    }
    final name = profile.displayName.trim();
    final email = profile.email.trim();
    final fieldErrors = <String, String>{};
    if (name.length < 2 || name.length > 80) {
      fieldErrors['displayName'] = 'Name must be between 2 and 80 characters.';
    }
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      fieldErrors['email'] = 'Enter a valid email address.';
    }
    for (final url in profile.portfolioUrls) {
      final parsed = Uri.tryParse(url.trim());
      if (parsed == null || parsed.scheme != 'https' || parsed.host.isEmpty) {
        fieldErrors['portfolioUrls'] =
            'Portfolio links must be valid https:// URLs.';
        break;
      }
    }
    if (fieldErrors.isNotEmpty) {
      return Failure<CandidateProfile>(
        AppFailure(
          code: FailureCode.validation,
          message: 'Please fix the highlighted profile fields.',
          fieldErrors: fieldErrors,
        ),
      );
    }
    final updated = profile.copyWith(
      displayName: name,
      email: email,
      updatedAt: clock.nowUtc(),
    );
    _profiles[session.userId] = updated;
    return Success<CandidateProfile>(updated);
  }
}
