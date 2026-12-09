import '../../../shared/domain/recruitment_models.dart';

/// Pure-Dart validator mirroring the server-side Groq CV evidence contract (A045).
///
/// Independently checks:
/// - Version match (discards stale output if CV was replaced)
/// - Schema validity and allowed finding statuses
/// - Verbatim excerpt presence on the exact cited 1-based page number
/// - Non-empty citation for `evidenced` / `mentioned` statuses
/// Returns `null` on any invalid or fabricated response so manual HR review stays safe.
abstract final class GroqEvidenceValidator {
  static CvInsight? validateAndBuild({
    required Map<String, Object?> rawResponse,
    required String expectedApplicationId,
    required String expectedDocumentId,
    required int expectedCvVersion,
    required Map<int, String> sourcePagesByNumber,
    required String modelVersion,
    required DateTime generatedAtUtc,
    required String insightId,
  }) {
    final responseCvVersion = (rawResponse['cvVersion'] as num?)?.toInt();
    if (responseCvVersion != expectedCvVersion) {
      // Stale response for superseded CV version -> discard safely.
      return null;
    }

    final rawFindings = rawResponse['requirementFindings'];
    if (rawFindings is! List<Object?> || rawFindings.isEmpty) {
      return null;
    }

    final normalizedPages = <int, String>{
      for (final entry in sourcePagesByNumber.entries)
        entry.key: entry.value.toLowerCase(),
    };

    final verifiedFindings = <RequirementFinding>[];
    for (final item in rawFindings) {
      if (item is! Map<Object?, Object?>) return null;
      final reqId = item['requirementId'] as String?;
      final reqLabel = (item['requirementLabel'] as String?) ?? reqId;
      final statusRaw = item['status'] as String?;
      final explanation = (item['explanation'] as String?)?.trim() ?? '';

      if (reqId == null || reqId.isEmpty || explanation.isEmpty) return null;
      final status = FindingStatus.values
          .where((s) => s.name == statusRaw)
          .firstOrNull;
      if (status == null) return null;

      final rawEvidence = item['evidence'];
      if (rawEvidence is! List<Object?>) return null;

      final verifiedRefs = <EvidenceReference>[];
      for (final ev in rawEvidence) {
        if (ev is! Map<Object?, Object?>) return null;
        final pageNum = (ev['pageNumber'] as num?)?.toInt();
        final excerpt = (ev['excerpt'] as String?)?.trim() ?? '';
        if (pageNum == null || excerpt.isEmpty) return null;

        final pageText = normalizedPages[pageNum];
        if (pageText == null || !pageText.contains(excerpt.toLowerCase())) {
          // Reject fabricated/hallucinated citation or wrong page reference!
          return null;
        }
        verifiedRefs.add(
          EvidenceReference(
            documentId: expectedDocumentId,
            cvVersion: expectedCvVersion,
            pageNumber: pageNum,
            excerpt: excerpt,
          ),
        );
      }

      if ((status == FindingStatus.evidenced ||
              status == FindingStatus.mentioned) &&
          verifiedRefs.isEmpty) {
        return null;
      }

      verifiedFindings.add(
        RequirementFinding(
          requirementId: reqId,
          requirementLabel: reqLabel ?? reqId,
          status: status,
          explanation: explanation,
          evidence: verifiedRefs,
        ),
      );
    }

    final unknowns = <String>[];
    final rawUnknowns = rawResponse['unknowns'];
    if (rawUnknowns is List<Object?>) {
      for (final u in rawUnknowns) {
        if (u is String && u.trim().isNotEmpty) unknowns.add(u.trim());
      }
    }

    return CvInsight(
      insightId: insightId,
      applicationId: expectedApplicationId,
      cvVersion: expectedCvVersion,
      requirementFindings: verifiedFindings,
      unknowns: unknowns,
      generatedAt: generatedAtUtc.toUtc(),
      modelVersion: modelVersion,
      source: InsightSource.remote,
    );
  }
}
