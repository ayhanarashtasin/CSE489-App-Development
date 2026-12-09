import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../app/theme/app_theme.dart';

/// Renders a CV with Android's PdfRenderer (image-only, no scripts or links).
///
/// The PDF is written to the app cache for rendering and deleted when the
/// screen closes.
class CvPdfViewerScreen extends StatefulWidget {
  const CvPdfViewerScreen({
    required this.title,
    required this.loadBytes,
    super.key,
  });

  final String title;
  final Future<Uint8List> Function() loadBytes;

  @override
  State<CvPdfViewerScreen> createState() => _CvPdfViewerScreenState();
}

class _CvPdfViewerScreenState extends State<CvPdfViewerScreen> {
  static const _channel = MethodChannel('hr_recruitment/pdf_renderer');
  File? _file;
  int? _pageCount;
  String? _error;
  final _pages = <int, Future<Uint8List>>{};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _error = null;
      _pageCount = null;
    });
    try {
      final bytes = await widget.loadBytes();
      final dir = await getTemporaryDirectory();
      final file = File(
        p.join(
          dir.path,
          'cv_view_${DateTime.now().microsecondsSinceEpoch}.pdf',
        ),
      );
      await file.writeAsBytes(bytes, flush: true);
      final count = await _channel.invokeMethod<int>('pageCount', {
        'path': file.path,
      });
      if (!mounted) {
        await file.delete();
        return;
      }
      setState(() {
        _file = file;
        _pageCount = count ?? 0;
      });
    } catch (_) {
      if (mounted) setState(() => _error = 'The CV could not be opened.');
    }
  }

  Future<Uint8List> _render(int index, int width) => _pages.putIfAbsent(
    index,
    () async =>
        await _channel.invokeMethod<Uint8List>('renderPage', {
          'path': _file!.path,
          'index': index,
          'width': width,
        }) ??
        Uint8List(0),
  );

  @override
  void dispose() {
    final file = _file;
    if (file != null) {
      file.delete().ignore();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: SafeArea(
        child: switch ((_error, _pageCount)) {
          (final String error, _) => Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(error),
                const SizedBox(height: AppSpacing.md),
                FilledButton(onPressed: _load, child: const Text('Retry')),
              ],
            ),
          ),
          (_, null) => const Center(
            child: CircularProgressIndicator(semanticsLabel: 'Loading CV'),
          ),
          (_, final int count) => LayoutBuilder(
            builder: (context, constraints) {
              final width =
                  (constraints.maxWidth *
                          MediaQuery.devicePixelRatioOf(context))
                      .round();
              return InteractiveViewer(
                maxScale: 4,
                child: ListView.separated(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  itemCount: count,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: AppSpacing.sm),
                  itemBuilder: (context, index) => FutureBuilder<Uint8List>(
                    future: _render(index, width),
                    builder: (context, snapshot) {
                      final data = snapshot.data;
                      if (data == null || data.isEmpty) {
                        return AspectRatio(
                          aspectRatio: 1 / 1.414,
                          child: Center(
                            child: snapshot.hasError
                                ? const Text('Page could not be displayed.')
                                : const CircularProgressIndicator(),
                          ),
                        );
                      }
                      return Semantics(
                        label: 'CV page ${index + 1} of $count',
                        image: true,
                        child: Image.memory(data, gaplessPlayback: true),
                      );
                    },
                  ),
                ),
              );
            },
          ),
        },
      ),
    );
  }
}
