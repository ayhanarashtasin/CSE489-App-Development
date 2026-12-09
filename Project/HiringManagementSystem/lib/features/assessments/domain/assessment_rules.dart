import '../../../shared/domain/assessment_models.dart';

/// Pure-Dart assessment validation and exact integer grading rules
/// (exam-engine.md sections 1 & 6).
abstract final class AssessmentRules {
  static const int minQuestions = 1;
  static const int maxQuestions = 100;
  static const int minDurationMs = 5 * 60 * 1000;
  static const int maxDurationMs = 120 * 60 * 1000;
  static const int minQuestionTimeMs = 15 * 1000;
  static const int maxQuestionTimeMs = 300 * 1000;

  /// Validates an HR question draft before saving.
  static Map<String, String> validateQuestion(QuestionDraft q) {
    final errors = <String, String>{};
    if (q.prompt.trim().length < 5) {
      errors['prompt'] = 'Question prompt must be at least 5 characters.';
    }
    if (q.options.length < 2 || q.options.length > 6) {
      errors['options'] = 'Provide between 2 and 6 options.';
    } else {
      final ids = <String>{};
      final texts = <String>{};
      for (final opt in q.options) {
        if (opt.id.trim().isEmpty || opt.text.trim().isEmpty) {
          errors['options'] = 'All option IDs and labels must be non-empty.';
          break;
        }
        if (!ids.add(opt.id) || !texts.add(opt.text.trim().toLowerCase())) {
          errors['options'] = 'Options must have unique IDs and text.';
          break;
        }
      }
      if (!errors.containsKey('options') && !ids.contains(q.correctOptionId)) {
        errors['correctOptionId'] =
            'Correct option must match one of the available options.';
      }
    }
    if (q.pointsUnits <= 0) {
      errors['pointsUnits'] = 'Points must be positive.';
    }
    if (q.penaltyUnits < 0 || q.penaltyUnits > q.pointsUnits) {
      errors['penaltyUnits'] = 'Penalty must be between 0 and question points.';
    }
    if (q.timeLimitMs != null &&
        (q.timeLimitMs! < minQuestionTimeMs ||
            q.timeLimitMs! > maxQuestionTimeMs)) {
      errors['timeLimitMs'] =
          'Per-question time limit must be between 15 and 300 seconds.';
    }
    return errors;
  }

  /// Validates an assessment configuration before publishing an immutable version.
  static ({Map<String, String> errors, List<String> warnings})
  validateAssessmentForPublish(
    Assessment assessment,
    Map<String, QuestionDraft> bankById,
  ) {
    final errors = <String, String>{};
    final warnings = <String>[];

    if (assessment.title.trim().length < 3) {
      errors['title'] = 'Assessment title must be at least 3 characters.';
    }
    if (assessment.questionIds.length < minQuestions ||
        assessment.questionIds.length > maxQuestions) {
      errors['questionIds'] =
          'Assessment must include between $minQuestions and $maxQuestions questions.';
    }
    if (assessment.questionIds.toSet().length !=
        assessment.questionIds.length) {
      errors['questionIds'] = 'Duplicate questions are not allowed.';
    }
    if (assessment.durationMs < minDurationMs ||
        assessment.durationMs > maxDurationMs) {
      errors['durationMs'] =
          'Overall duration must be between 5 and 120 minutes.';
    }
    if (assessment.passPercent < 0 || assessment.passPercent > 100) {
      errors['passPercent'] = 'Pass mark must be between 0% and 100%.';
    }
    if (assessment.perQuestionTimerEnabled &&
        assessment.defaultQuestionTimeMs != null) {
      final t = assessment.defaultQuestionTimeMs!;
      if (t < minQuestionTimeMs || t > maxQuestionTimeMs) {
        errors['defaultQuestionTimeMs'] =
            'Default per-question timer must be 15–300 seconds.';
      }
    }

    var totalMaxUnits = 0;
    var sumQuestionTimeMs = 0;
    for (final qId in assessment.questionIds) {
      final q = bankById[qId];
      if (q == null) {
        errors['questionIds'] = 'Referenced question $qId not found in bank.';
        break;
      }
      final qErrors = validateQuestion(q);
      if (qErrors.isNotEmpty) {
        errors['questionIds'] =
            'Question $qId is invalid: ${qErrors.values.first}';
        break;
      }
      totalMaxUnits += q.pointsUnits;
      if (assessment.perQuestionTimerEnabled) {
        final qLimit = q.timeLimitMs ?? assessment.defaultQuestionTimeMs;
        if (qLimit == null) {
          errors['defaultQuestionTimeMs'] = 'Set a default per-question timer when per-question timing is enabled.';
          break;
        }
        sumQuestionTimeMs += qLimit;
      }
    }

    if (!errors.containsKey('questionIds') && totalMaxUnits <= 0) {
      errors['questionIds'] = 'Total maximum points must be greater than zero.';
    }

    if (assessment.perQuestionTimerEnabled &&
        sumQuestionTimeMs > assessment.durationMs) {
      warnings.add(
        'Sum of per-question timers (${sumQuestionTimeMs ~/ 1000}s) exceeds '
        'overall duration (${assessment.durationMs ~/ 1000}s); overall deadline '
        'may end the exam before all questions are reached.',
      );
    }

    return (errors: errors, warnings: warnings);
  }

  /// Exact integer grading computation (exam-engine.md section 6).
  ///
  /// Never uses floating-point equality for pass/fail or totals.
  static ExamResult gradeAttempt({
    required String attemptId,
    required String applicationId,
    required String candidateId,
    required String candidateName,
    required String assessmentId,
    required int assessmentVersion,
    required int passPercent,
    required List<QuestionDraft> pinnedQuestions,
    required Map<String, String?> acceptedOptionByQuestionId,
    required DateTime gradedAtUtc,
  }) {
    if (pinnedQuestions.isEmpty) {
      throw ArgumentError('Cannot grade an assessment with zero questions.');
    }

    var rawUnits = 0;
    var maxUnits = 0;
    var correctCount = 0;
    var wrongCount = 0;
    var unansweredCount = 0;

    final sectionAcc = <String, _SectionAccumulator>{};

    for (final q in pinnedQuestions) {
      maxUnits += q.pointsUnits;
      final acc = sectionAcc.putIfAbsent(
        q.section,
        () => _SectionAccumulator(q.section),
      );
      acc.maxUnits += q.pointsUnits;

      final chosen = acceptedOptionByQuestionId[q.questionId];
      if (chosen == null || chosen.isEmpty) {
        unansweredCount++;
        acc.unansweredCount++;
      } else if (chosen == q.correctOptionId) {
        rawUnits += q.pointsUnits;
        correctCount++;
        acc.rawUnits += q.pointsUnits;
        acc.correctCount++;
      } else {
        rawUnits -= q.penaltyUnits;
        wrongCount++;
        acc.rawUnits -= q.penaltyUnits;
        acc.wrongCount++;
      }
    }

    if (maxUnits <= 0) {
      throw StateError('Total assessment maxUnits must be positive.');
    }

    final earnedUnits = rawUnits < 0 ? 0 : rawUnits;
    final passed = (earnedUnits * 100) >= (passPercent * maxUnits);

    final sections = sectionAcc.values
        .map(
          (a) => SectionScore(
            section: a.section,
            rawUnits: a.rawUnits,
            maxUnits: a.maxUnits,
            correctCount: a.correctCount,
            wrongCount: a.wrongCount,
            unansweredCount: a.unansweredCount,
          ),
        )
        .toList();

    return ExamResult(
      attemptId: attemptId,
      applicationId: applicationId,
      candidateId: candidateId,
      candidateName: candidateName,
      assessmentId: assessmentId,
      assessmentVersion: assessmentVersion,
      rawUnits: rawUnits,
      earnedUnits: earnedUnits,
      maxUnits: maxUnits,
      passPercent: passPercent,
      correctCount: correctCount,
      wrongCount: wrongCount,
      unansweredCount: unansweredCount,
      sectionScores: sections,
      passed: passed,
      publicationStatus: ResultPublicationStatus.withheld,
      gradedAtUtc: gradedAtUtc.toUtc(),
    );
  }

  /// Computes tied competition ranks (1, 1, 3, ...) sorted descending by exact ratio.
  static List<RankedExamResult> rankResults(List<ExamResult> results) {
    final sorted = List<ExamResult>.of(results)
      ..sort((a, b) {
        final scoreCmp = b.compareScoreRatioTo(a);
        if (scoreCmp != 0) return scoreCmp;
        return a.attemptId.compareTo(b.attemptId);
      });

    final ranked = <RankedExamResult>[];
    var currentRank = 0;
    for (var i = 0; i < sorted.length; i++) {
      if (i == 0 || sorted[i].compareScoreRatioTo(sorted[i - 1]) != 0) {
        currentRank = i + 1;
      }
      ranked.add(RankedExamResult(rank: currentRank, result: sorted[i]));
    }
    return ranked;
  }
}

class RankedExamResult {
  const RankedExamResult({required this.rank, required this.result});

  final int rank;
  final ExamResult result;
}

class _SectionAccumulator {
  _SectionAccumulator(this.section);

  final String section;
  int rawUnits = 0;
  int maxUnits = 0;
  int correctCount = 0;
  int wrongCount = 0;
  int unansweredCount = 0;
}
