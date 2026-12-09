import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

/// Builds minimal valid multi-page synthetic PDF 1.4 documents in memory.
///
/// Used exclusively for fictional demo CV fixtures and PDF validation tests —
/// contains zero real personal data and no external binary assets.
abstract final class SyntheticPdfBuilder {
  /// Maximum allowed CV PDF size (10 MiB per recruitment.md).
  static const int maxPdfSizeBytes = 10 * 1024 * 1024;

  /// Generates a valid PDF 1.4 byte buffer containing [pages] of plain text lines.
  static Uint8List buildPdf(List<List<String>> pages) {
    final safePages = pages.isEmpty
        ? const <List<String>>[
            <String>['Synthetic Demo CV'],
          ]
        : pages;

    final objects = <String>[];
    // 1: Catalog
    objects.add('<< /Type /Catalog /Pages 2 0 R >>');

    // Object numbering:
    // 2: Pages
    // 3: Font Helvetica
    // For each page i (0-based): pageObj = 4 + 2*i, contentObj = 5 + 2*i
    final kidRefs = <String>[];
    for (var i = 0; i < safePages.length; i++) {
      kidRefs.add('${4 + (i * 2)} 0 R');
    }
    objects.add(
      '<< /Type /Pages /Kids [${kidRefs.join(' ')}] /Count ${safePages.length} >>',
    );
    objects.add('<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>');

    for (var i = 0; i < safePages.length; i++) {
      final contentObjNum = 5 + (i * 2);
      objects.add(
        '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] '
        '/Resources << /Font << /F1 3 0 R >> >> '
        '/Contents $contentObjNum 0 R >>',
      );

      final streamBuf = StringBuffer()
        ..writeln('BT')
        ..writeln('/F1 12 Tf')
        ..writeln('50 740 Td');
      for (var lineIdx = 0; lineIdx < safePages[i].length; lineIdx++) {
        final escaped = _escapePdfText(safePages[i][lineIdx]);
        if (lineIdx > 0) streamBuf.writeln('0 -18 Td');
        streamBuf.writeln('($escaped) Tj');
      }
      streamBuf.writeln('ET');
      final streamText = streamBuf.toString();
      final streamLen = utf8.encode(streamText).length;
      objects.add('<< /Length $streamLen >>\nstream\n$streamText\nendstream');
    }

    final out = BytesBuilder();
    void writeAscii(String s) => out.add(latin1.encode(s));

    writeAscii('%PDF-1.4\n');
    final offsets = <int>[0];
    for (var i = 0; i < objects.length; i++) {
      offsets.add(out.length);
      writeAscii('${i + 1} 0 obj\n${objects[i]}\nendobj\n');
    }
    final xrefOffset = out.length;
    writeAscii('xref\n0 ${objects.length + 1}\n');
    writeAscii('0000000000 65535 f \n');
    for (var i = 1; i < offsets.length; i++) {
      writeAscii('${offsets[i].toString().padLeft(10, '0')} 00000 n \n');
    }
    writeAscii(
      'trailer\n<< /Size ${objects.length + 1} /Root 1 0 R >>\n'
      'startxref\n$xrefOffset\n%%EOF\n',
    );
    return out.toBytes();
  }

  /// Validates PDF magic header, EOF trailer, non-encrypted status, and size cap.
  static PdfValidationResult validatePdfBytes(Uint8List bytes) {
    if (bytes.isEmpty) {
      return const PdfValidationResult.invalid('Selected PDF file is empty.');
    }
    if (bytes.length > maxPdfSizeBytes) {
      return const PdfValidationResult.invalid(
        'PDF exceeds the 10 MiB size limit.',
      );
    }
    if (bytes.length < 16) {
      return const PdfValidationResult.invalid(
        'File is too small to be a valid PDF.',
      );
    }
    final header = latin1.decode(bytes.sublist(0, 5), allowInvalid: true);
    if (header != '%PDF-') {
      return const PdfValidationResult.invalid(
        'File is not a valid PDF document (invalid header).',
      );
    }
    final tailStart = bytes.length > 1024 ? bytes.length - 1024 : 0;
    final tail = latin1.decode(bytes.sublist(tailStart), allowInvalid: true);
    if (!tail.contains('%%EOF')) {
      return const PdfValidationResult.invalid(
        'PDF appears truncated or corrupted (missing EOF marker).',
      );
    }
    final fullText = latin1.decode(bytes, allowInvalid: true);
    if (fullText.contains('/Encrypt')) {
      return const PdfValidationResult.invalid(
        'Password-protected or encrypted PDFs are not supported. '
        'Upload a readable PDF or request manual review.',
      );
    }
    final pageMatches = RegExp(r'/Type\s*/Page\b').allMatches(fullText).length;
    final pageCount = pageMatches > 0 ? pageMatches : 1;
    final digest = sha256.convert(bytes).toString();
    return PdfValidationResult.valid(
      sizeBytes: bytes.length,
      pageCount: pageCount,
      sha256Hex: digest,
    );
  }

  /// Returns fictional 2-page demo CV content matching [ins_demo_01] page citations.
  static List<List<String>> demoCandidateCvPages({
    required String candidateName,
    required String email,
  }) {
    return <List<String>>[
      <String>[
        '$candidateName — Synthetic Demo Resume (Page 1 of 2)',
        'Contact: $email (Fictional demo identity)',
        'Education: BSc Computer Science, Demo State University (2026)',
        '',
        'Projects:',
        '1. Offline Campus Tracker (Flutter & Dart)',
        '   Built an Android Flutter application using Riverpod and SQLite.',
        '2. Classroom Inventory REST API (Python)',
        '   Implemented structured Python API endpoints with unit tests.',
      ],
      <String>[
        '$candidateName — Synthetic Demo Resume (Page 2 of 2)',
        '',
        'Technical Skills:',
        '- Languages: Dart, Python, SQL, Kotlin basics',
        '- Databases: SQLite schema design and SQL joins',
        '- Testing: Unit tests, widget tests, Git version control',
        '',
        'Note: Synthetic fixture document generated for offline demo only.',
      ],
    ];
  }

  static String _escapePdfText(String input) {
    return input
        .replaceAll(r'\', r'\\')
        .replaceAll('(', r'\(')
        .replaceAll(')', r'\)')
        .replaceAll(RegExp(r'[^\x20-\x7E]'), ' ');
  }
}

class PdfValidationResult {
  const PdfValidationResult._({
    required this.isValid,
    this.errorMessage,
    this.sizeBytes = 0,
    this.pageCount = 0,
    this.sha256Hex,
  });

  const PdfValidationResult.valid({
    required int sizeBytes,
    required int pageCount,
    required String sha256Hex,
  }) : this._(
         isValid: true,
         sizeBytes: sizeBytes,
         pageCount: pageCount,
         sha256Hex: sha256Hex,
       );

  const PdfValidationResult.invalid(String message)
    : this._(isValid: false, errorMessage: message);

  final bool isValid;
  final String? errorMessage;
  final int sizeBytes;
  final int pageCount;
  final String? sha256Hex;
}
