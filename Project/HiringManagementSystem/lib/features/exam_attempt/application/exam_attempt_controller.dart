import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/errors/failure.dart';
import '../../../core/errors/result.dart';
import '../../../core/ids/id_generator.dart';
import '../../../core/time/clock.dart';
import '../../../shared/domain/assessment_models.dart';
import '../../../shared/domain/auth_models.dart';
import '../../../shared/domain/proctoring_models.dart';
import '../../../shared/domain/repositories.dart';

enum AnswerSyncStatus { idle, saving, saved, unconfirmed, offline }

/// Immutable UI snapshot produced by [ExamAttemptController].
class ExamAttemptUiState {
  const ExamAttemptUiState({
    this.loading = true,
    this.snapshot,
    this.selectedOptionId,
    this.saveStatus = AnswerSyncStatus.idle,
    this.remainingExamMs = 0,
    this.remainingQuestionMs = 0,
    this.inFlightAdvance = false,
    this.isOffline = false,
    this.uncertainSubmit = false,
    this.errorMessage,
    this.submissionReceipt,
    this.healthSnapshot,
    this.monitoringPausedReason,
  });

  final bool loading;
  final AttemptSnapshot? snapshot;
  final String? selectedOptionId;
  final AnswerSyncStatus saveStatus;
  final int remainingExamMs;
  final int remainingQuestionMs;
  final bool inFlightAdvance;
  final bool isOffline;
  final bool uncertainSubmit;
  final String? errorMessage;
  final SubmissionReceipt? submissionReceipt;
  final NativeHealthSnapshot? healthSnapshot;
  final String? monitoringPausedReason;

  bool get isTerminal =>
      submissionReceipt != null ||
      (snapshot?.attempt.state.isTerminal ?? false);

  bool get inputEnabled =>
      !loading &&
      !isTerminal &&
      !inFlightAdvance &&
      remainingExamMs > 0 &&
      remainingQuestionMs > 0 &&
      monitoringPausedReason == null;

  ExamAttemptUiState copyWith({
    bool? loading,
    AttemptSnapshot? snapshot,
    String? selectedOptionId,
    bool clearSelectedOption = false,
    AnswerSyncStatus? saveStatus,
    int? remainingExamMs,
    int? remainingQuestionMs,
    bool? inFlightAdvance,
    bool? isOffline,
    bool? uncertainSubmit,
    String? errorMessage,
    bool clearError = false,
    SubmissionReceipt? submissionReceipt,
    NativeHealthSnapshot? healthSnapshot,
    String? monitoringPausedReason,
    bool clearMonitoringPaused = false,
  }) => ExamAttemptUiState(
    loading: loading ?? this.loading,
    snapshot: snapshot ?? this.snapshot,
    selectedOptionId: clearSelectedOption
        ? null
        : (selectedOptionId ?? this.selectedOptionId),
    saveStatus: saveStatus ?? this.saveStatus,
    remainingExamMs: remainingExamMs ?? this.remainingExamMs,
    remainingQuestionMs: remainingQuestionMs ?? this.remainingQuestionMs,
    inFlightAdvance: inFlightAdvance ?? this.inFlightAdvance,
    isOffline: isOffline ?? this.isOffline,
    uncertainSubmit: uncertainSubmit ?? this.uncertainSubmit,
    errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    submissionReceipt: submissionReceipt ?? this.submissionReceipt,
    healthSnapshot: healthSnapshot ?? this.healthSnapshot,
    monitoringPausedReason: clearMonitoringPaused
        ? null
        : (monitoringPausedReason ?? this.monitoringPausedReason),
  );
}

/// Coordinates timed MCQ execution, monotonic deadlines, single-flight advances,
/// idempotent answer durability, reconnect recovery, and proctoring lifecycle.
class ExamAttemptController extends ChangeNotifier {
  ExamAttemptController({
    required this.attemptId,
    required this.session,
    required this.examRepository,
    required this.incidentRepository,
    required this.proctoringPort,
    required this.clock,
    required this.ids,
    this.policy = const MonitoringPolicy(
      policyId: 'pol_standard_v1',
      version: 1,
      cameraRequired: false,
      micRequired: false,
      visionEnabled: false,
      vadEnabled: false,
    ),
    this.tickInterval = const Duration(milliseconds: 500),
  }) : _sessionId = ids.nextId('sess');

  final String attemptId;
  final UserSession session;
  final ExamRepository examRepository;
  final IncidentRepository incidentRepository;
  final ProctoringPort proctoringPort;
  final Clock clock;
  final IdGenerator ids;
  final MonitoringPolicy policy;
  final Duration tickInterval;

  final String _sessionId;
  ExamAttemptUiState _state = const ExamAttemptUiState();
  ExamAttemptUiState get state => _state;

  MonotonicDeadlineAnchor? _anchor;
  Timer? _uiTickTimer;
  StreamSubscription<NativeEvent>? _nativeEventSub;

  int _generation = 0;
  int _answerSequence = 0;
  int _incidentSequence = 0;
  int? _startedMonotonicMs;
  int? _backgroundedAtMonotonicMs;

  String? _pendingSaveRequestId;
  int? _pendingSaveSequence;
  String? _pendingSaveOptionId;
  String? _pendingSubmitRequestId;
  bool _disposed = false;

  void _emit(ExamAttemptUiState next) {
    if (_disposed) return;
    _state = next;
    notifyListeners();
  }

  /// Loads current authoritative attempt snapshot, anchors monotonic time,
  /// enables secure window / disclosed monitoring, and starts UI repaint timer.
  Future<void> initialize() async {
    _startedMonotonicMs ??= clock.monotonicMs();
    await _reconcileFromAuthority();
    if (_disposed) return;

    if (!_state.isTerminal) {
      await _startNativeMonitoring();
      _uiTickTimer?.cancel();
      _uiTickTimer = Timer.periodic(tickInterval, (_) => tickNow());
    }
  }

  Future<void> _startNativeMonitoring() async {
    try {
      await proctoringPort.setSecureWindow(
        enabled: true,
        sessionId: _sessionId,
      );
      final health = await proctoringPort.startMonitoring(
        ProctoringSessionConfig(
          sessionId: _sessionId,
          attemptId: attemptId,
          policy: policy,
        ),
      );
      if (_disposed) {
        await _cleanupNative();
        return;
      }
      _emit(_state.copyWith(healthSnapshot: health));
      await _nativeEventSub?.cancel();
      _nativeEventSub = proctoringPort.events.listen(_handleNativeEvent);
    } catch (_) {
      // Never crash exam on native error; surface degraded state clearly.
      _emit(
        _state.copyWith(
          healthSnapshot: NativeHealthSnapshot(
            sessionId: _sessionId,
            state: 'degraded',
            cameraActive: false,
            micActive: false,
            secureWindowActive: false,
            inMultiWindow: false,
            inferenceStatus: 'unavailable',
            queuedEvents: 0,
            droppedEvents: 0,
            simulated: true,
          ),
        ),
      );
    }
  }

  void _handleNativeEvent(NativeEvent event) {
    if (_disposed || event.sessionId != _sessionId || _state.isTerminal) return;
    if (event.kind == NativeEventKind.incident ||
        event.kind == NativeEventKind.lifecycle) {
      final rawType = event.payload['type'] as String? ?? 'monitoringDegraded';
      final eventType = IntegrityEventType.values.firstWhere(
        (t) => t.name == rawType,
        orElse: () => IntegrityEventType.monitoringDegraded,
      );
      final elapsed =
          clock.monotonicMs() - (_startedMonotonicMs ?? clock.monotonicMs());
      _incidentSequence++;
      final integrityEvent = IntegrityEvent(
        eventId: ids.nextId('evt'),
        sessionId: _sessionId,
        attemptId: attemptId,
        sequence: _incidentSequence,
        type: eventType,
        elapsedMs: elapsed < 0 ? 0 : elapsed,
        occurredAtUtc: clock.nowUtc(),
        durationMs: (event.payload['durationMs'] as num?)?.toInt(),
        confidence: (event.payload['confidence'] as num?)?.toDouble(),
        modelVersion: event.payload['modelVersion'] as String?,
        policyVersion: policy.version,
        source: (event.payload['source'] as String?) == 'native'
            ? EventSource.native
            : EventSource.simulated,
        detail: event.payload['detail'] as String?,
      );
      unawaited(
        incidentRepository.recordEvents(session, <IntegrityEvent>[
          integrityEvent,
        ]),
      );

      if ((eventType == IntegrityEventType.cameraUnavailable &&
              policy.cameraRequired) ||
          (eventType == IntegrityEventType.microphoneUnavailable &&
              policy.micRequired)) {
        _emit(
          _state.copyWith(
            monitoringPausedReason:
                'Required sensor became unavailable. Restore permission or '
                'request HR accommodation; exam deadline continues.',
          ),
        );
      } else if (eventType == IntegrityEventType.monitoringRestored) {
        _emit(_state.copyWith(clearMonitoringPaused: true));
      }
    }
  }

  /// Called on Android lifecycle backgrounding: stops sensors immediately and
  /// logs a non-punitive technical lifecycle event.
  Future<void> onAppBackgrounded() async {
    if (_disposed || _state.isTerminal) return;
    _backgroundedAtMonotonicMs = clock.monotonicMs();
    await proctoringPort.stopMonitoring(_sessionId);
  }

  /// Called on Android foreground return: records interruption duration,
  /// reconciles authoritative deadlines, and resumes disclosed monitoring.
  Future<void> onAppResumed() async {
    if (_disposed || _state.isTerminal) return;
    final bgStart = _backgroundedAtMonotonicMs;
    _backgroundedAtMonotonicMs = null;
    if (bgStart != null) {
      final durationMs = clock.monotonicMs() - bgStart;
      final elapsedMs =
          clock.monotonicMs() - (_startedMonotonicMs ?? clock.monotonicMs());
      _incidentSequence++;
      await incidentRepository.recordEvents(session, <IntegrityEvent>[
        IntegrityEvent(
          eventId: ids.nextId('evt'),
          sessionId: _sessionId,
          attemptId: attemptId,
          sequence: _incidentSequence,
          type: IntegrityEventType.appBackgrounded,
          elapsedMs: elapsedMs < 0 ? 0 : elapsedMs,
          occurredAtUtc: clock.nowUtc(),
          durationMs: durationMs < 0 ? 0 : durationMs,
          policyVersion: policy.version,
          source: EventSource.native,
          detail: 'App left foreground and returned.',
        ),
      ]);
    }
    await reconcileAndRetryPending();
    if (!_disposed && !_state.isTerminal) {
      await _startNativeMonitoring();
    }
  }

  /// Updates derived monotonic countdowns (never decrements authority time) and
  /// fires single-flight timeout transition if a deadline reaches zero.
  void tickNow() {
    if (_disposed || _state.isTerminal) return;
    final snap = _state.snapshot;
    final anchor = _anchor;
    if (snap == null || anchor == null) return;

    final remExam = anchor.remainingMs(snap.attempt.examDeadlineUtc, clock);
    final qDeadline =
        snap.attempt.questionDeadlineUtc ?? snap.attempt.examDeadlineUtc;
    final remQRaw = anchor.remainingMs(qDeadline, clock);
    final remQ = remQRaw < remExam ? remQRaw : remExam;

    _emit(_state.copyWith(remainingExamMs: remExam, remainingQuestionMs: remQ));

    if (_state.inFlightAdvance) return;
    if (remExam <= 0) {
      unawaited(submitExam(timedOut: true));
    } else if (remQ <= 0) {
      unawaited(advanceToNext(timedOut: true));
    }
  }

  /// Optimistically selects an option locally and saves it with monotonic sequence
  /// and stable idempotency request ID.
  Future<void> selectOption(String optionId) async {
    if (_disposed || !_state.inputEnabled) return;
    final snap = _state.snapshot;
    final q = snap?.currentQuestion;
    if (snap == null || q == null) return;

    final gen = _generation;
    _answerSequence++;
    final seq = _answerSequence;
    final reqId = ids.nextRequestId();
    _pendingSaveRequestId = reqId;
    _pendingSaveSequence = seq;
    _pendingSaveOptionId = optionId;

    _emit(
      _state.copyWith(
        selectedOptionId: optionId,
        saveStatus: AnswerSyncStatus.saving,
        clearError: true,
      ),
    );

    final res = await examRepository.saveAnswer(
      session,
      AnswerCommand(
        attemptId: attemptId,
        attemptQuestionId: q.attemptQuestionId,
        optionId: optionId,
        sequence: seq,
        expectedRevision: snap.attempt.revision,
        requestId: reqId,
      ),
    );
    if (_disposed || gen != _generation) return;

    switch (res) {
      case Success<AnswerReceipt>(:final value):
        if (value.disposition == AnswerDisposition.accepted) {
          _pendingSaveRequestId = null;
          _pendingSaveSequence = null;
          _pendingSaveOptionId = null;
          _emit(
            _state.copyWith(
              saveStatus: AnswerSyncStatus.saved,
              isOffline: false,
            ),
          );
        } else if (value.disposition == AnswerDisposition.rejectedExpired) {
          _pendingSaveRequestId = null;
          await _reconcileFromAuthority();
        } else {
          // Stale revision or sequence — reconcile from authority cleanly.
          await _reconcileFromAuthority();
        }
      case Failure<AnswerReceipt>(:final failure):
        if (failure.code == FailureCode.network) {
          _emit(
            _state.copyWith(
              saveStatus: AnswerSyncStatus.offline,
              isOffline: true,
              errorMessage: failure.message,
            ),
          );
        } else if (failure.code == FailureCode.uncertainOutcome) {
          _emit(
            _state.copyWith(
              saveStatus: AnswerSyncStatus.unconfirmed,
              errorMessage: failure.message,
            ),
          );
        } else {
          _emit(
            _state.copyWith(
              saveStatus: AnswerSyncStatus.unconfirmed,
              errorMessage: failure.message,
            ),
          );
        }
    }
  }

  /// Single-flight advance to next question (or submit on last question).
  ///
  /// Guards against exact-expiry + manual-tap races using [_state.inFlightAdvance]
  /// and authoritative revision checks.
  Future<void> advanceToNext({bool timedOut = false}) async {
    if (_disposed || _state.inFlightAdvance || _state.isTerminal) return;
    final snap = _state.snapshot;
    final q = snap?.currentQuestion;
    if (snap == null || q == null) return;

    _emit(_state.copyWith(inFlightAdvance: true, clearError: true));
    final reqId = ids.nextRequestId();
    final res = await examRepository.advanceQuestion(
      session,
      AdvanceCommand(
        attemptId: attemptId,
        attemptQuestionId: q.attemptQuestionId,
        finalOptionId: timedOut ? null : _state.selectedOptionId,
        expectedRevision: snap.attempt.revision,
        requestId: reqId,
        timedOut: timedOut,
      ),
    );
    if (_disposed) return;

    switch (res) {
      case Success<AttemptSnapshot>(:final value):
        _applySnapshot(value);
        if (value.attempt.state.isTerminal) {
          await _cleanupNative();
        }
      case Failure<AttemptSnapshot>(:final failure):
        _emit(
          _state.copyWith(
            inFlightAdvance: false,
            isOffline: failure.code == FailureCode.network,
            errorMessage: failure.message,
          ),
        );
        if (failure.code == FailureCode.conflict) {
          await _reconcileFromAuthority();
        }
    }
  }

  /// Single-flight idempotent final submission (manual or deadline expiry).
  Future<SubmissionReceipt?> submitExam({bool timedOut = false}) async {
    if (_disposed || _state.inFlightAdvance) return _state.submissionReceipt;
    if (_state.submissionReceipt != null) return _state.submissionReceipt;
    final snap = _state.snapshot;
    if (snap == null) return null;

    _emit(
      _state.copyWith(
        inFlightAdvance: true,
        uncertainSubmit: false,
        clearError: true,
      ),
    );

    _pendingSubmitRequestId ??= ids.nextRequestId();
    final res = await examRepository.submitAttempt(
      session,
      SubmitCommand(
        attemptId: attemptId,
        expectedRevision: snap.attempt.revision,
        requestId: _pendingSubmitRequestId!,
        timedOut: timedOut,
      ),
    );
    if (_disposed) return null;

    switch (res) {
      case Success<SubmissionReceipt>(:final value):
        _pendingSubmitRequestId = null;
        _uiTickTimer?.cancel();
        await _cleanupNative();
        _emit(
          _state.copyWith(
            inFlightAdvance: false,
            uncertainSubmit: false,
            isOffline: false,
            submissionReceipt: value,
          ),
        );
        return value;
      case Failure<SubmissionReceipt>(:final failure):
        _emit(
          _state.copyWith(
            inFlightAdvance: false,
            isOffline: failure.code == FailureCode.network,
            uncertainSubmit: failure.code == FailureCode.uncertainOutcome,
            errorMessage: failure.message,
          ),
        );
        return null;
    }
  }

  /// Reconnects and retries pending save/submit with the exact same request ID,
  /// then reconciles the authoritative snapshot.
  Future<void> reconcileAndRetryPending() async {
    if (_disposed) return;

    if (_state.uncertainSubmit && _pendingSubmitRequestId != null) {
      await submitExam();
      if (_state.submissionReceipt != null) return;
    }

    if (_pendingSaveRequestId != null &&
        _pendingSaveSequence != null &&
        _state.snapshot?.currentQuestion != null) {
      final snap = _state.snapshot!;
      final res = await examRepository.saveAnswer(
        session,
        AnswerCommand(
          attemptId: attemptId,
          attemptQuestionId: snap.currentQuestion!.attemptQuestionId,
          optionId: _pendingSaveOptionId,
          sequence: _pendingSaveSequence!,
          expectedRevision: snap.attempt.revision,
          requestId: _pendingSaveRequestId!,
        ),
      );
      if (res is Success<AnswerReceipt>) {
        _pendingSaveRequestId = null;
        _emit(
          _state.copyWith(
            saveStatus: AnswerSyncStatus.saved,
            isOffline: false,
            clearError: true,
          ),
        );
      }
    }

    await _reconcileFromAuthority();
  }

  Future<void> _reconcileFromAuthority() async {
    final beforeMs = clock.monotonicMs();
    final res = await examRepository.resumeAttempt(session, attemptId);
    final afterMs = clock.monotonicMs();
    if (_disposed) return;

    switch (res) {
      case Success<AttemptSnapshot>(:final value):
        final rttMs = afterMs - beforeMs;
        _applySnapshot(value, rttMs: rttMs < 0 ? 0 : rttMs);
        if (value.attempt.state.isTerminal) {
          _uiTickTimer?.cancel();
          await _cleanupNative();
        }
      case Failure<AttemptSnapshot>(:final failure):
        _emit(
          _state.copyWith(
            loading: false,
            inFlightAdvance: false,
            isOffline: failure.code == FailureCode.network,
            errorMessage: failure.message,
          ),
        );
    }
  }

  void _applySnapshot(AttemptSnapshot snapshot, {int rttMs = 0}) {
    final prevQuestionId = _state.snapshot?.currentQuestion?.attemptQuestionId;
    final nextQuestionId = snapshot.currentQuestion?.attemptQuestionId;
    if (prevQuestionId != nextQuestionId) {
      _generation++;
      _answerSequence = snapshot.attempt.lastAckSequence;
      _pendingSaveRequestId = null;
      _pendingSaveSequence = null;
      _pendingSaveOptionId = null;
    }

    _anchor = MonotonicDeadlineAnchor(
      authorityNowUtc: snapshot.serverNowUtc,
      receivedMonotonicMs: clock.monotonicMs(),
      roundTripUncertaintyMs: rttMs,
    );

    final remExam = _anchor!.remainingMs(
      snapshot.attempt.examDeadlineUtc,
      clock,
    );
    final qDeadline =
        snapshot.attempt.questionDeadlineUtc ??
        snapshot.attempt.examDeadlineUtc;
    final remQRaw = _anchor!.remainingMs(qDeadline, clock);
    final remQ = remQRaw < remExam ? remQRaw : remExam;

    SubmissionReceipt? terminalReceipt = _state.submissionReceipt;
    if (snapshot.attempt.state.isTerminal && terminalReceipt == null) {
      terminalReceipt = SubmissionReceipt(
        receiptId: 'rcpt_${snapshot.attempt.attemptId}',
        attemptId: snapshot.attempt.attemptId,
        finalState: snapshot.attempt.state,
        submittedAtUtc:
            snapshot.attempt.submittedAtUtc ?? snapshot.serverNowUtc,
        answeredCount: 0,
        totalQuestions: snapshot.attempt.totalQuestions,
      );
    }

    _emit(
      _state.copyWith(
        loading: false,
        snapshot: snapshot,
        selectedOptionId: snapshot.acceptedOptionId,
        clearSelectedOption: snapshot.acceptedOptionId == null,
        saveStatus: snapshot.acceptedOptionId != null
            ? AnswerSyncStatus.saved
            : AnswerSyncStatus.idle,
        remainingExamMs: remExam,
        remainingQuestionMs: remQ,
        inFlightAdvance: false,
        isOffline: false,
        clearError: true,
        submissionReceipt: terminalReceipt,
      ),
    );
  }

  Future<void> _cleanupNative() async {
    await _nativeEventSub?.cancel();
    _nativeEventSub = null;
    try {
      await proctoringPort.stopMonitoring(_sessionId);
    } finally {
      await proctoringPort.setSecureWindow(
        enabled: false,
        sessionId: _sessionId,
      );
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _uiTickTimer?.cancel();
    unawaited(_cleanupNative());
    super.dispose();
  }
}
