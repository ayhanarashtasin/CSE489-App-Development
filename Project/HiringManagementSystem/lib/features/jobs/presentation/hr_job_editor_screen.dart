import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers/repository_providers.dart';
import '../../../shared/domain/recruitment_models.dart';
import '../../auth/application/session_controller.dart';
import 'job_editor_screen.dart';

class HrJobEditorScreen extends ConsumerWidget {
  const HrJobEditorScreen({this.jobId, super.key});

  final String? jobId;

  @override
  Widget build(BuildContext context, WidgetRef ref) => JobEditorScreen(
    repository: ref.watch(recruitmentRepositoryProvider),
    session: ref.watch(sessionControllerProvider).session,
    jobId: jobId,
    initialRequirements: const [
      JobRequirement(
        requirementId: 'req_primary',
        label: 'Core Role Skill',
        type: RequirementType.required,
        rubric: 'Demonstrated hands-on project or coursework.',
        order: 1,
      ),
    ],
    onSaved: () {
      ref.read(dataRevisionProvider.notifier).bump();
      context.pop();
    },
  );
}
