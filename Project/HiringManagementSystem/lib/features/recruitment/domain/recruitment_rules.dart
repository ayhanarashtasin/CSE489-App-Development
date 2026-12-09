import '../../../shared/domain/recruitment_models.dart';
import '../../../shared/domain/repositories.dart';

/// Pure-Dart recruitment validation and application state machine rules
/// (recruitment.md sections 1 & 4).
abstract final class RecruitmentRules {
  /// Validates a job draft before publication. Returns map of field errors.
  static Map<String, String> validateJobForPublish(
    JobDraftInput input, {
    required DateTime nowUtc,
  }) {
    final errors = <String, String>{};
    final title = input.title.trim();
    if (title.length < 3 || title.length > 100) {
      errors['title'] = 'Title must be between 3 and 100 characters.';
    }
    if (input.description.trim().isEmpty) {
      errors['description'] = 'Job description is required.';
    }
    if (!input.applicationDeadlineUtc.toUtc().isAfter(nowUtc.toUtc())) {
      errors['applicationDeadlineUtc'] =
          'Application deadline must be in the future to publish.';
    }
    if (input.requirements.isEmpty) {
      errors['requirements'] =
          'Add at least one job requirement before publishing.';
    } else {
      final reqIds = <String>{};
      for (final req in input.requirements) {
        if (req.label.trim().isEmpty || req.rubric.trim().isEmpty) {
          errors['requirements'] =
              'Every requirement needs both a label and rubric.';
          break;
        }
        if (!reqIds.add(req.requirementId)) {
          errors['requirements'] = 'Requirement IDs must be unique.';
          break;
        }
      }
    }

    final fieldIds = <String>{};
    for (final field in input.formFields) {
      if (field.fieldId.trim().isEmpty || field.prompt.trim().isEmpty) {
        errors['formFields'] = 'Every form question requires an ID and prompt.';
        break;
      }
      if (!fieldIds.add(field.fieldId)) {
        errors['formFields'] = 'Form field IDs must be unique.';
        break;
      }
      if (field.type == FormFieldType.singleSelect) {
        final distinctOptions = field.options
            .map((o) => o.trim())
            .where((o) => o.isNotEmpty)
            .toSet();
        if (distinctOptions.length < 2) {
          errors['formFields'] =
              'Single-select fields require at least two distinct options.';
          break;
        }
      }
    }
    return errors;
  }

  /// Validates required job custom fields on candidate application submission.
  static Map<String, String> validateApplicationResponses(
    Job job,
    Map<String, String> responses,
  ) {
    final errors = <String, String>{};
    for (final field in job.formFields) {
      final raw = (responses[field.fieldId] ?? '').trim();
      if (field.required && raw.isEmpty) {
        errors[field.fieldId] = 'This field is required.';
        continue;
      }
      if (raw.isNotEmpty && field.type == FormFieldType.singleSelect) {
        if (!field.options.contains(raw)) {
          errors[field.fieldId] = 'Select a valid option.';
        }
      }
      if (raw.isNotEmpty &&
          field.type == FormFieldType.boolean &&
          raw != 'true' &&
          raw != 'false') {
        errors[field.fieldId] = 'Answer must be yes or no.';
      }
    }
    return errors;
  }

  /// Enforces canonical transitions from recruitment.md section 4.
  static ApplicationStatus? nextStatusForDecision({
    required ApplicationStatus current,
    required DecisionAction action,
  }) {
    return switch ((current, action)) {
      (ApplicationStatus.pendingReview, DecisionAction.requestClarification) =>
        ApplicationStatus.clarificationRequested,
      (ApplicationStatus.pendingReview, DecisionAction.approve) =>
        ApplicationStatus.approved,
      (ApplicationStatus.pendingReview, DecisionAction.decline) =>
        ApplicationStatus.declined,
      (ApplicationStatus.resultsReady, DecisionAction.shortlistForInterview) =>
        ApplicationStatus.interviewShortlisted,
      (ApplicationStatus.resultsReady, DecisionAction.markNotSelected) =>
        ApplicationStatus.notSelected,
      (ApplicationStatus.interviewCompleted, DecisionAction.markSelected) =>
        ApplicationStatus.selected,
      (ApplicationStatus.interviewCompleted, DecisionAction.markNotSelected) =>
        ApplicationStatus.notSelected,
      _ => null,
    };
  }
}
