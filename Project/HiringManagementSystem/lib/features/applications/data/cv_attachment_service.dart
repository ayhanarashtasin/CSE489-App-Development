import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../core/errors/failure.dart';
import '../../../core/errors/result.dart';
import '../../../core/security/redaction.dart';
import '../../../core/storage/synthetic_pdf_builder.dart';

class PickedPdfAttachment {
  const PickedPdfAttachment({
    required this.filename,
    required this.sizeBytes,
    required this.pageCount,
    required this.sha256,
    this.tempPath,
  });

  final String filename;
  final int sizeBytes;
  final int pageCount;
  final String sha256;
  final String? tempPath;
}

/// Port for selecting, validating, copying, and cleaning up temporary CV PDFs.
abstract interface class CvAttachmentService {
  /// Opens Android system file picker for PDF selection.
  /// Returns `Success(null)` when user cancels the picker (not an error!).
  Future<Result<PickedPdfAttachment?>> pickPdfFromDevice();

  /// Generates a valid synthetic 2-page demo PDF (zero PII) into app-private temp storage.
  Future<Result<PickedPdfAttachment>> generateSyntheticDemoPdf({
    required String candidateName,
    required String email,
  });

  /// Validates raw PDF bytes directly (useful for unit tests and manual imports).
  Future<Result<PickedPdfAttachment>> validateAndStageBytes({
    required String rawFilename,
    required Uint8List bytes,
  });

  /// Deletes a staged temporary CV file safely if it exists.
  Future<void> removeTempFile(String? tempPath);

  /// Purges all temporary CV files inside the app-private `cv_temp` directory.
  Future<void> cleanupAllTempFiles();
}

class LocalCvAttachmentService implements CvAttachmentService {
  LocalCvAttachmentService({Future<Directory> Function()? tempDirProvider})
    : _tempDirProvider = tempDirProvider ?? getTemporaryDirectory;

  final Future<Directory> Function() _tempDirProvider;

  @override
  Future<Result<PickedPdfAttachment?>> pickPdfFromDevice() async {
    try {
      final picked = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: const <String>['pdf'],
      );
      if (picked == null) {
        // Canceled picker preserves state and is NOT an error.
        return const Success<PickedPdfAttachment?>(null);
      }
      final knownLength = await picked.length();
      if (knownLength != null &&
          knownLength > SyntheticPdfBuilder.maxPdfSizeBytes) {
        return const Failure<PickedPdfAttachment?>(
          AppFailure(
            code: FailureCode.validation,
            message: 'PDF exceeds the 10 MiB size limit.',
          ),
        );
      }
      final builder = BytesBuilder(copy: false);
      await for (final chunk in picked.readAsByteStream()) {
        builder.add(chunk);
        if (builder.length > SyntheticPdfBuilder.maxPdfSizeBytes) {
          return const Failure<PickedPdfAttachment?>(
            AppFailure(
              code: FailureCode.validation,
              message: 'PDF exceeds the 10 MiB size limit.',
            ),
          );
        }
      }
      final bytes = builder.takeBytes();
      final staged = await validateAndStageBytes(
        rawFilename: picked.name,
        bytes: bytes,
      );
      return switch (staged) {
        Success<PickedPdfAttachment>(:final value) =>
          Success<PickedPdfAttachment?>(value),
        Failure<PickedPdfAttachment>(:final failure) =>
          Failure<PickedPdfAttachment?>(failure),
      };
    } catch (_) {
      return const Failure<PickedPdfAttachment?>(
        AppFailure(
          code: FailureCode.storage,
          message: 'Unable to open PDF picker. Try again or use a synthetic demo CV.',
        ),
      );
    }
  }

  @override
  Future<Result<PickedPdfAttachment>> generateSyntheticDemoPdf({
    required String candidateName,
    required String email,
  }) async {
    final bytes = SyntheticPdfBuilder.buildPdf(
      SyntheticPdfBuilder.demoCandidateCvPages(
        candidateName: candidateName,
        email: email,
      ),
    );
    final safeBase = Redactor.sanitizeFilename(
      '${candidateName.toLowerCase().replaceAll(' ', '_')}_demo_cv.pdf',
    );
    return validateAndStageBytes(rawFilename: safeBase, bytes: bytes);
  }

  @override
  Future<Result<PickedPdfAttachment>> validateAndStageBytes({
    required String rawFilename,
    required Uint8List bytes,
  }) async {
    final validation = SyntheticPdfBuilder.validatePdfBytes(bytes);
    if (!validation.isValid) {
      return Failure<PickedPdfAttachment>(
        AppFailure(
          code: FailureCode.validation,
          message: validation.errorMessage ?? 'Invalid PDF file.',
        ),
      );
    }
    final safeName = Redactor.sanitizeFilename(rawFilename);
    String? stagedPath;
    try {
      final rootTemp = await _tempDirProvider();
      final cvDir = Directory(p.join(rootTemp.path, 'cv_temp'));
      if (!await cvDir.exists()) {
        await cvDir.create(recursive: true);
      }
      final internalFile = File(
        p.join(cvDir.path, 'cv_${validation.sha256Hex!.substring(0, 16)}.pdf'),
      );
      await internalFile.writeAsBytes(bytes, flush: true);
      stagedPath = internalFile.path;
    } catch (_) {
      // Fallback safely without crashing in environments lacking temp filesystem.
      stagedPath = null;
    }
    return Success<PickedPdfAttachment>(
      PickedPdfAttachment(
        filename: safeName,
        sizeBytes: validation.sizeBytes,
        pageCount: validation.pageCount,
        sha256: validation.sha256Hex!,
        tempPath: stagedPath,
      ),
    );
  }

  @override
  Future<void> removeTempFile(String? tempPath) async {
    if (tempPath == null || tempPath.isEmpty) return;
    try {
      final file = File(tempPath);
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {
      // Ignore cleanup race.
    }
  }

  @override
  Future<void> cleanupAllTempFiles() async {
    try {
      final rootTemp = await _tempDirProvider();
      final cvDir = Directory(p.join(rootTemp.path, 'cv_temp'));
      if (await cvDir.exists()) {
        await cvDir.delete(recursive: true);
      }
    } catch (_) {
      // Ignore cleanup race.
    }
  }
}

final cvAttachmentServiceProvider = Provider<CvAttachmentService>(
  (ref) => LocalCvAttachmentService(),
);
