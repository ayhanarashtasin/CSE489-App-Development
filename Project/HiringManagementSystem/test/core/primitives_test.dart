import 'package:flutter_test/flutter_test.dart';
import 'package:hr_recruitment/app/config/app_config.dart';
import 'package:hr_recruitment/core/errors/failure.dart';
import 'package:hr_recruitment/core/errors/result.dart';
import 'package:hr_recruitment/core/ids/id_generator.dart';
import 'package:hr_recruitment/core/security/redaction.dart';
import 'package:hr_recruitment/core/storage/secure_store.dart';
import 'package:hr_recruitment/core/time/clock.dart';

void main() {
  group('AppConfig fail-closed validation', () {
    test('defaults to demo mode with no configuration error', () {
      const config = AppConfig(mode: AppMode.demo);
      expect(config.isDemo, isTrue);
      expect(config.isConnected, isFalse);
      expect(config.configurationError, isNull);
    });

    test('connected mode fails closed when URL or key missing', () {
      const missingKey = AppConfig(
        mode: AppMode.connected,
        supabaseUrl: 'https://demo.supabase.co',
      );
      expect(missingKey.hasValidConnectedConfig, isFalse);
      expect(missingKey.configurationError, isNotNull);

      const nonHttps = AppConfig(
        mode: AppMode.connected,
        supabaseUrl: 'http://evil.example.com',
        supabasePublishableKey: 'sb_publishable_demo',
      );
      expect(nonHttps.hasValidConnectedConfig, isFalse);
      expect(nonHttps.configurationError, isNotNull);
    });

    test('connected mode accepts valid HTTPS and local emulator loopback', () {
      const httpsCfg = AppConfig(
        mode: AppMode.connected,
        supabaseUrl: 'https://proj.supabase.co',
        supabasePublishableKey: 'sb_publishable_123',
      );
      expect(httpsCfg.hasValidConnectedConfig, isTrue);
      expect(httpsCfg.configurationError, isNull);

      const localCfg = AppConfig(
        mode: AppMode.connected,
        supabaseUrl: 'http://10.0.2.2:54321',
        supabasePublishableKey: 'local_anon_key',
      );
      expect(localCfg.hasValidConnectedConfig, isTrue);
    });
  });

  group('AppFailure and Result', () {
    test('maps HTTP statuses to canonical failure codes and retryability', () {
      expect(
        AppFailure.fromHttpStatus(400, message: 'Bad').code,
        FailureCode.validation,
      );
      expect(
        AppFailure.fromHttpStatus(401, message: 'Unauth').code,
        FailureCode.unauthorized,
      );
      expect(
        AppFailure.fromHttpStatus(403, message: 'Denied').code,
        FailureCode.forbidden,
      );
      expect(
        AppFailure.fromHttpStatus(404, message: 'Missing').code,
        FailureCode.notFound,
      );
      expect(
        AppFailure.fromHttpStatus(409, message: 'Stale').code,
        FailureCode.conflict,
      );
      expect(
        AppFailure.fromHttpStatus(410, message: 'Expired').code,
        FailureCode.expired,
      );
      final rateLimit = AppFailure.fromHttpStatus(
        429,
        message: 'Slow down',
        retryAfterSeconds: 15,
      );
      expect(rateLimit.code, FailureCode.rateLimited);
      expect(rateLimit.isRetryable, isTrue);
      expect(
        AppFailure.fromHttpStatus(503, message: 'Down').isRetryable,
        isTrue,
      );
      expect(
        AppFailure.fromHttpStatus(403, message: 'Denied').isRetryable,
        isFalse,
      );
    });

    test('AppFailure JSON round-trip preserves fields', () {
      const failure = AppFailure(
        code: FailureCode.conflict,
        message: 'Refresh and try again.',
        requestId: 'req_001',
        fieldErrors: <String, String>{'version': 'Stale revision'},
        retryAfterSeconds: 5,
      );
      expect(AppFailure.fromJson(failure.toJson()), equals(failure));
    });

    test('Result fold and map work for Success and Failure', () {
      const Result<int> ok = Success<int>(42);
      expect(ok.isSuccess, isTrue);
      expect(ok.valueOrNull, 42);
      expect(ok.map((v) => v * 2).valueOrNull, 84);

      const Result<int> err = Failure<int>(
        AppFailure(code: FailureCode.notFound, message: 'Missing'),
      );
      expect(err.isFailure, isTrue);
      expect(err.failureOrNull?.code, FailureCode.notFound);
      expect(
        err.fold(onSuccess: (_) => 'ok', onFailure: (f) => f.code.name),
        'notFound',
      );
    });
  });

  group('FakeClock and MonotonicDeadlineAnchor', () {
    test(
      'wall-clock tampering backward or forward does not reset deadline',
      () {
        final startUtc = DateTime.utc(2027, 1, 10, 10, 0, 0);
        final deadlineUtc = DateTime.utc(2027, 1, 10, 10, 1, 0);
        final clock = FakeClock(initialUtc: startUtc, initialMonotonicMs: 1000);

        final anchor = MonotonicDeadlineAnchor(
          authorityNowUtc: startUtc,
          receivedMonotonicMs: clock.monotonicMs(),
          roundTripUncertaintyMs: 200,
        );

        // Half RTT (100 ms) deducted conservatively.
        expect(anchor.remainingMs(deadlineUtc, clock), 59900);

        // User rewinds device wall clock by 2 hours — monotonic time unchanged!
        clock.jumpWallClock(const Duration(hours: -2));
        expect(anchor.remainingMs(deadlineUtc, clock), 59900);

        // Advance real time by 20s; remaining drops cleanly by 20s.
        clock.advance(const Duration(seconds: 20));
        expect(anchor.remainingMs(deadlineUtc, clock), 39900);

        // Advance past deadline — clamps to 0.
        clock.advance(const Duration(seconds: 50));
        expect(anchor.remainingMs(deadlineUtc, clock), 0);
      },
    );
  });

  group('IdGenerator, Redactor, and InMemorySecureStore', () {
    test('DeterministicIdGenerator yields predictable sequence', () {
      final gen = DeterministicIdGenerator();
      expect(gen.nextId('job'), 'job_0001');
      expect(gen.nextRequestId(), 'req_0002');
    });

    test('SecureIdGenerator produces unique prefixed opaque IDs', () {
      final gen = SecureIdGenerator();
      final a = gen.nextId('att');
      final b = gen.nextId('att');
      expect(a, startsWith('att_'));
      expect(a, isNot(equals(b)));
    });

    test('Redactor scrubs secrets, JWTs, emails, and query strings', () {
      const raw =
          'Authorization: Bearer abc.def.ghi email=jane.doe@example.com '
          'url=https://proj.supabase.co/storage/v1/object/sign/cv.pdf?token=secret123 '
          'key=sb_secret_xyz987 groq=gsk_abc12345';
      final scrubbed = Redactor.scrub(raw);
      expect(scrubbed, isNot(contains('abc.def.ghi')));
      expect(scrubbed, isNot(contains('jane.doe@example.com')));
      expect(scrubbed, isNot(contains('token=secret123')));
      expect(scrubbed, isNot(contains('sb_secret_xyz987')));
      expect(scrubbed, isNot(contains('gsk_abc12345')));
      expect(scrubbed, contains('[REDACTED]'));
      expect(scrubbed, contains('[REDACTED_EMAIL]'));
    });

    test('Redactor.sanitizeFilename blocks path traversal', () {
      expect(Redactor.sanitizeFilename('../../etc/passwd.pdf'), 'passwd.pdf');
      expect(
        Redactor.sanitizeFilename(r'C:\Users\me\my cv (1).pdf'),
        'my cv _1_.pdf',
      );
      expect(Redactor.sanitizeFilename('..'), 'document.pdf');
    });

    test('InMemorySecureStore reads, writes, deletes, and clears', () async {
      final store = InMemorySecureStore();
      await store.write('session', 'tok_1');
      expect(await store.read('session'), 'tok_1');
      await store.delete('session');
      expect(await store.read('session'), isNull);
      await store.write('a', '1');
      await store.clearAll();
      expect(await store.read('a'), isNull);
    });
  });
}
