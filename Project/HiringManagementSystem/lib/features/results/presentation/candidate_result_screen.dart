import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers/repository_providers.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/errors/failure.dart';
import '../../../core/errors/result.dart';
import '../../../core/ui/app_components.dart';
import '../../../core/ui/async_state_view.dart';
import '../../../core/ui/status_chip.dart';
import '../../../shared/domain/assessment_models.dart';
import '../../auth/application/session_controller.dart';

/// S15 Candidate Released Results screen.
///
/// Withheld results display a calm pending notice; released results show exact
/// marks, pass status, and floored section breakdown.
class CandidateResultScreen extends ConsumerStatefulWidget {
  const CandidateResultScreen({required this.attemptId, super.key});

  final String attemptId;

  @override
  ConsumerState<CandidateResultScreen> createState() =>
      _CandidateResultScreenState();
}

class _CandidateResultScreenState extends ConsumerState<CandidateResultScreen> {
  bool _loading = true;
  bool _withheld = false;
  String? _error;
  ExamResult? _result;

  @override
  void initState() {
    super.initState();
    Future<void>.microtask(_load);
  }

  Future<void> _load() async {
    final session = ref.read(sessionControllerProvider).session;
    if (session == null) return;
    setState(() {
      _loading = true;
      _withheld = false;
      _error = null;
    });
    final res = await ref
        .read(examRepositoryProvider)
        .getResultForCandidate(session, widget.attemptId);
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (res is Success<ExamResult>) {
        _result = res.value;
      } else if (res is Failure<ExamResult>) {
        if (res.failure.code == FailureCode.forbidden &&
            res.failure.message.contains('pending')) {
          _withheld = true;
        } else {
          _error = res.failure.message;
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Assessment Result')),
      body: _withheld
          ? Padding(
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const InfoBanner(
                    title: 'Result Pending HR Release',
                    message:
                        'Your attempt was submitted and graded, and will appear '
                        'here as soon as HR publishes results.',
                    tone: StatusTone.info,
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  OutlinedButton.icon(
                    onPressed: _load,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Refresh'),
                  ),
                ],
              ),
            )
          : AsyncStateView<ExamResult>(
              isLoading: _loading,
              data: _result,
              errorMessage: _error,
              onRetry: _load,
              builder: (context, r) => ListView(
                padding: const EdgeInsets.all(AppSpacing.lg),
                children: <Widget>[
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Row(
                            children: <Widget>[
                              Expanded(
                                child: Text(
                                  '${r.displayPercentage.toStringAsFixed(1)}%',
                                  style: theme.textTheme.displaySmall,
                                ),
                              ),
                              StatusChip(
                                label: r.passed ? 'Passed' : 'Below Pass Mark',
                                tone: r.passed
                                    ? StatusTone.success
                                    : StatusTone.error,
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          KeyValueRow(
                            label: 'Score',
                            value:
                                '${(r.earnedUnits / 100).toStringAsFixed(2)} / '
                                '${(r.maxUnits / 100).toStringAsFixed(2)} '
                                '(Pass mark ${r.passPercent}%)',
                          ),
                          KeyValueRow(
                            label: 'Summary',
                            value:
                                '${r.correctCount} correct • ${r.wrongCount} wrong • '
                                '${r.unansweredCount} unanswered',
                          ),
                          KeyValueRow(
                            label: 'Assessment version',
                            value: 'v${r.assessmentVersion}',
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Text('Section Breakdown', style: theme.textTheme.titleLarge),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Individual sections floor display at 0; overall total is '
                    'computed from raw question sum before flooring.',
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  ...r.sectionScores.map(
                    (s) => Card(
                      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                      child: ListTile(
                        title: Text(s.section),
                        subtitle: Text(
                          '${(s.displayEarnedUnits / 100).toStringAsFixed(2)} / '
                          '${(s.maxUnits / 100).toStringAsFixed(2)} • '
                          '${s.correctCount}C / ${s.wrongCount}W / ${s.unansweredCount}U',
                        ),
                        trailing: StatusChip(
                          label: '${s.displayPercentage.toStringAsFixed(0)}%',
                          tone: StatusTone.info,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}
