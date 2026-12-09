import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers/repository_providers.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/errors/result.dart';
import '../../../core/storage/synthetic_pdf_builder.dart';
import '../../../core/ui/app_components.dart';
import '../../../core/ui/async_state_view.dart';
import '../../../core/ui/status_chip.dart';
import '../../../shared/domain/recruitment_models.dart';
import '../../auth/application/session_controller.dart';

/// H07 Safe Original CV PDF Viewer with evidence page jump (`?page=N`).
///
/// Renders page-indexed synthetic PDF content and verified file metadata
/// without executing external links or embedded PDF scripts.
class CvViewerScreen extends ConsumerStatefulWidget {
  const CvViewerScreen({
    required this.applicationId,
    this.initialPage = 1,
    super.key,
  });

  final String applicationId;
  final int initialPage;

  @override
  ConsumerState<CvViewerScreen> createState() => _CvViewerScreenState();
}

class _CvViewerScreenState extends ConsumerState<CvViewerScreen> {
  bool _loading = true;
  String? _error;
  Application? _app;
  CvDocument? _doc;
  late int _currentPage;
  List<List<String>> _pages = const <List<String>>[];

  @override
  void initState() {
    super.initState();
    _currentPage = widget.initialPage < 1 ? 1 : widget.initialPage;
    Future<void>.microtask(_load);
  }

  Future<void> _load() async {
    final session = ref.read(sessionControllerProvider).session;
    if (session == null) return;
    setState(() {
      _loading = true;
      _error = null;
    });

    final repo = ref.read(recruitmentRepositoryProvider);
    final appRes = await repo.getApplication(session, widget.applicationId);
    final docRes = await repo.getCvDocument(session, widget.applicationId);
    if (!mounted) return;

    if (appRes is Failure<Application>) {
      setState(() {
        _loading = false;
        _error = appRes.failure.message;
      });
      return;
    }
    final app = (appRes as Success<Application>).value;
    final doc = docRes.valueOrNull;
    final pages = SyntheticPdfBuilder.demoCandidateCvPages(
      candidateName: app.candidateName,
      email: app.candidateEmail,
    );
    if (_currentPage > pages.length) {
      _currentPage = pages.length;
    }

    setState(() {
      _loading = false;
      _app = app;
      _doc = doc;
      _pages = pages;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Original CV Viewer')),
      body: AsyncStateView<CvDocument>(
        isLoading: _loading,
        data: _doc,
        errorMessage: _error,
        onRetry: _load,
        emptyTitle: 'No CV attached',
        emptySubtitle: 'No readable PDF file is linked to this application.',
        builder: (context, doc) {
          final lines = _pages[_currentPage - 1];
          return ListView(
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
                          const Icon(Icons.picture_as_pdf_outlined),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Text(
                              doc.filename,
                              style: theme.textTheme.titleMedium,
                            ),
                          ),
                          StatusChip(
                            label: 'v${doc.version}',
                            tone: StatusTone.info,
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      KeyValueRow(
                        label: 'Candidate',
                        value: _app?.candidateName ?? '-',
                      ),
                      KeyValueRow(
                        label: 'Size',
                        value:
                            '${(doc.sizeBytes / 1024).toStringAsFixed(1)} KB',
                      ),
                      KeyValueRow(
                        label: 'Extraction state',
                        value: doc.processingState.name,
                      ),
                      if (doc.sha256 != null && doc.sha256!.length >= 16)
                        KeyValueRow(
                          label: 'SHA-256 prefix',
                          value: doc.sha256!.substring(0, 16),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  OutlinedButton.icon(
                    onPressed: _currentPage > 1
                        ? () => setState(() => _currentPage--)
                        : null,
                    icon: const Icon(Icons.chevron_left),
                    label: const Text('Prev'),
                  ),
                  Text(
                    'Page $_currentPage of ${_pages.length}',
                    style: theme.textTheme.titleMedium,
                  ),
                  OutlinedButton.icon(
                    onPressed: _currentPage < _pages.length
                        ? () => setState(() => _currentPage++)
                        : null,
                    icon: const Icon(Icons.chevron_right),
                    label: const Text('Next'),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: lines
                        .map(
                          (line) => Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Text(
                              line.isEmpty ? ' ' : line,
                              style: theme.textTheme.bodyLarge,
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
