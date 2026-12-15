import 'dart:convert';

import 'hiring_models.dart';

/// Pure-Dart CSV/JSON bulk MCQ importer (zero extra package dependencies).
///
/// Supported formats:
///   1. JSON array, `{"questions": [...]}`, `{"mcqs": [...]}`, or `{"items": [...]}`.
///      Accepts `prompt`/`question`/`title`, `options`/`choices` (list of strings,
///      list of `{text}` maps, map `{"A": ...}`, or flat `option1..6`/`a..f` keys),
///      and `correct_index`/`correctIndex`/`correct`/`answer` (0-based int, letter
///      `A`-`F`, 1-based string, or exact option text match).
///   2. CSV (comma or semicolon delimited, optional UTF-8 BOM, header-aware or
///      positional): `prompt,option1..option6,correct,points,section,difficulty,explanation`.
class McqBulkParser {
  static List<QuestionInput> parse(String raw) {
    final text = raw.replaceFirst('\uFEFF', '').trim();
    if (text.isEmpty) {
      throw const FormatException('The uploaded file is empty.');
    }
    if (text.startsWith('[') || text.startsWith('{')) {
      return _parseJson(text);
    }
    return _parseCsv(text);
  }

  static List<QuestionInput> _parseJson(String text) {
    final dynamic decoded = jsonDecode(text);
    final List<dynamic> list;
    if (decoded is List<dynamic>) {
      list = decoded;
    } else if (decoded is Map<String, dynamic>) {
      final candidate =
          decoded['questions'] ?? decoded['mcqs'] ?? decoded['items'];
      if (candidate is! List<dynamic>) {
        throw const FormatException(
          'JSON must be a list of questions or {"questions": [...]}.',
        );
      }
      list = candidate;
    } else {
      throw const FormatException(
        'JSON must be a list of questions or {"questions": [...]}.',
      );
    }

    final out = <QuestionInput>[];
    for (final item in list) {
      if (out.length >= 100) break;
      if (item is! Map<String, dynamic>) continue;
      final q = _questionFromJsonMap(item);
      if (q != null) out.add(q);
    }
    if (out.isEmpty) {
      throw const FormatException(
        'No valid MCQ rows found. Each needs a prompt/question, 2-6 options, and a correct answer.',
      );
    }
    return out;
  }

  static QuestionInput? _questionFromJsonMap(Map<String, dynamic> item) {
    final prompt = _firstString(item, const [
      'prompt',
      'question',
      'title',
      'text',
    ]);
    if (prompt.length < 3) return null;

    final options = _extractJsonOptions(item);
    if (options.length < 2 || options.length > 6) return null;

    final rawCorrect =
        item['correct_index'] ??
        item['correctIndex'] ??
        item['answer_index'] ??
        item['answerIndex'] ??
        item['correct_option'] ??
        item['correctOption'] ??
        item['correct'] ??
        item['answer'];
    final correctIdx = _resolveCorrectIndex(
      rawCorrect,
      options,
      preferZeroBasedInt:
          item.containsKey('correct_index') ||
          item.containsKey('correctIndex') ||
          item.containsKey('answer_index') ||
          item.containsKey('answerIndex'),
    );

    final points =
        (_toInt(item['points'] ?? item['marks'] ?? item['score']) ?? 1).clamp(
          1,
          100,
        );
    final section = _firstString(item, const [
      'section',
      'topic',
      'category',
    ], fallback: 'General');
    final rawDiff = _firstString(item, const [
      'difficulty',
      'level',
    ], fallback: 'medium').toLowerCase();
    final difficulty = const {'easy', 'medium', 'hard'}.contains(rawDiff)
        ? rawDiff
        : 'medium';
    final explanation = _firstString(item, const ['explanation', 'rationale']);

    return QuestionInput(
      prompt: prompt,
      options: options,
      correctIndex: correctIdx,
      points: points,
      section: section,
      difficulty: difficulty,
      explanation: explanation,
    );
  }

  static List<String> _extractJsonOptions(Map<String, dynamic> item) {
    final raw = item['options'] ?? item['choices'];
    if (raw is List<dynamic>) {
      final out = <String>[];
      for (final entry in raw) {
        if (entry is String && entry.trim().isNotEmpty) {
          out.add(entry.trim());
        } else if (entry is Map<String, dynamic>) {
          final t = _firstString(entry, const ['text', 'label', 'value']);
          if (t.isNotEmpty) out.add(t);
        } else if (entry != null && entry.toString().trim().isNotEmpty) {
          out.add(entry.toString().trim());
        }
      }
      if (out.isNotEmpty) return out.take(6).toList(growable: false);
    } else if (raw is Map<String, dynamic>) {
      final keys = raw.keys.toList()..sort();
      final out = <String>[
        for (final k in keys)
          if (raw[k] != null && raw[k].toString().trim().isNotEmpty)
            raw[k].toString().trim(),
      ];
      if (out.isNotEmpty) return out.take(6).toList(growable: false);
    }

    // Flat option keys: option1..6, optionA..F, option_a..f, a..f
    const flatGroups = [
      ['option1', 'option2', 'option3', 'option4', 'option5', 'option6'],
      ['option_1', 'option_2', 'option_3', 'option_4', 'option_5', 'option_6'],
      ['optionA', 'optionB', 'optionC', 'optionD', 'optionE', 'optionF'],
      ['option_a', 'option_b', 'option_c', 'option_d', 'option_e', 'option_f'],
      ['a', 'b', 'c', 'd', 'e', 'f'],
      ['A', 'B', 'C', 'D', 'E', 'F'],
    ];
    for (final group in flatGroups) {
      final found = <String>[
        for (final k in group)
          if (item[k] != null && item[k].toString().trim().isNotEmpty)
            item[k].toString().trim(),
      ];
      if (found.length >= 2) return found;
    }
    return const [];
  }

  static List<QuestionInput> _parseCsv(String text) {
    final delimiter = _detectDelimiter(text);
    final rows = _splitCsvRows(text, delimiter: delimiter);
    if (rows.isEmpty) {
      throw const FormatException('No rows found in CSV.');
    }

    final headerMap = _parseHeaderMap(rows.first);
    final start = headerMap != null ? 1 : 0;
    final out = <QuestionInput>[];

    for (var i = start; i < rows.length && out.length < 100; i++) {
      final row = rows[i];
      if (row.every((c) => c.trim().isEmpty)) continue;

      final q = headerMap != null
          ? _parseHeaderCsvRow(row, headerMap)
          : _parsePositionalCsvRow(row);
      if (q != null) out.add(q);
    }
    if (out.isEmpty) {
      throw const FormatException(
        'No valid MCQ rows found. Format: prompt,optionA,optionB,optionC,optionD,correct(A-D or 1-4),points',
      );
    }
    return out;
  }

  static String _detectDelimiter(String text) {
    final firstLine = text.split('\n').first;
    final commas = ','.allMatches(firstLine).length;
    final semis = ';'.allMatches(firstLine).length;
    return semis > commas && semis >= 3 ? ';' : ',';
  }

  static _CsvHeaderMap? _parseHeaderMap(List<String> firstRow) {
    final norm = firstRow
        .map(
          (c) => c
              .replaceFirst('\uFEFF', '')
              .trim()
              .toLowerCase()
              .replaceAll(RegExp(r'[\s\-]+'), '_'),
        )
        .toList();

    int? promptIdx;
    final optionIdxs = <int>[];
    int? correctIdx;
    bool zeroBasedHeader = false;
    int? pointsIdx;
    int? sectionIdx;
    int? diffIdx;
    int? explIdx;

    for (var i = 0; i < norm.length; i++) {
      final h = norm[i];
      if (promptIdx == null &&
          const {'prompt', 'question', 'q', 'title', 'text'}.contains(h)) {
        promptIdx = i;
      } else if (RegExp(r'^(option|opt|choice)_?([1-6]|[a-f])$').hasMatch(h) ||
          const {'a', 'b', 'c', 'd', 'e', 'f'}.contains(h)) {
        optionIdxs.add(i);
      } else if (correctIdx == null &&
          const {
            'correct',
            'answer',
            'correct_answer',
            'correct_option',
            'correct_index',
            'answer_index',
            'key',
          }.contains(h)) {
        correctIdx = i;
        zeroBasedHeader = h == 'correct_index' || h == 'answer_index';
      } else if (pointsIdx == null &&
          const {'points', 'point', 'marks', 'mark', 'score'}.contains(h)) {
        pointsIdx = i;
      } else if (sectionIdx == null &&
          const {'section', 'topic', 'category', 'subject'}.contains(h)) {
        sectionIdx = i;
      } else if (diffIdx == null && const {'difficulty', 'level'}.contains(h)) {
        diffIdx = i;
      } else if (explIdx == null &&
          const {'explanation', 'rationale', 'note'}.contains(h)) {
        explIdx = i;
      }
    }

    if (promptIdx == null) return null;
    return _CsvHeaderMap(
      promptIdx: promptIdx,
      optionIdxs: optionIdxs,
      correctIdx: correctIdx,
      zeroBasedHeader: zeroBasedHeader,
      pointsIdx: pointsIdx,
      sectionIdx: sectionIdx,
      diffIdx: diffIdx,
      explIdx: explIdx,
    );
  }

  static QuestionInput? _parseHeaderCsvRow(List<String> row, _CsvHeaderMap h) {
    if (h.optionIdxs.length < 2) return _parsePositionalCsvRow(row);
    String cell(int? idx) =>
        idx != null && idx >= 0 && idx < row.length ? row[idx].trim() : '';

    final prompt = cell(h.promptIdx);
    final options = <String>[
      for (final idx in h.optionIdxs.take(6))
        if (cell(idx).isNotEmpty) cell(idx),
    ];
    if (prompt.length < 3 || options.length < 2) return null;

    final rawCorrect = cell(h.correctIdx);
    final correctIdx = _resolveCorrectIndex(
      rawCorrect,
      options,
      preferZeroBasedInt: h.zeroBasedHeader,
    );
    final points = (int.tryParse(cell(h.pointsIdx)) ?? 1).clamp(1, 100);
    final section = cell(h.sectionIdx).isNotEmpty
        ? cell(h.sectionIdx)
        : 'General';
    final rawDiff = cell(h.diffIdx).toLowerCase();
    final difficulty = const {'easy', 'medium', 'hard'}.contains(rawDiff)
        ? rawDiff
        : 'medium';
    final explanation = cell(h.explIdx);

    return QuestionInput(
      prompt: prompt,
      options: options,
      correctIndex: correctIdx,
      points: points,
      section: section,
      difficulty: difficulty,
      explanation: explanation,
    );
  }

  static QuestionInput? _parsePositionalCsvRow(List<String> row) {
    if (row.length < 4) return null;
    final prompt = row[0].trim();
    final rawOptions = <String>[];
    var correctCol = 5;
    if (row.length >= 6) {
      for (var c = 1; c <= 4; c++) {
        final v = row[c].trim();
        if (v.isNotEmpty) rawOptions.add(v);
      }
      correctCol = 5;
    } else {
      for (var c = 1; c < row.length - 1; c++) {
        final v = row[c].trim();
        if (v.isNotEmpty) rawOptions.add(v);
      }
      correctCol = row.length - 1;
    }
    if (prompt.length < 3 || rawOptions.length < 2) return null;
    final correctIdx = _resolveCorrectIndex(
      row[correctCol].trim(),
      rawOptions,
      preferZeroBasedInt: false,
    );
    final points = row.length > correctCol + 1
        ? (int.tryParse(row[correctCol + 1].trim()) ?? 1).clamp(1, 100)
        : 1;
    final section =
        row.length > correctCol + 2 && row[correctCol + 2].trim().isNotEmpty
        ? row[correctCol + 2].trim()
        : 'General';
    final rawDiff = row.length > correctCol + 3
        ? row[correctCol + 3].trim().toLowerCase()
        : 'medium';
    final difficulty = const {'easy', 'medium', 'hard'}.contains(rawDiff)
        ? rawDiff
        : 'medium';

    return QuestionInput(
      prompt: prompt,
      options: rawOptions,
      correctIndex: correctIdx,
      points: points,
      section: section,
      difficulty: difficulty,
    );
  }

  static int _resolveCorrectIndex(
    Object? raw,
    List<String> options, {
    required bool preferZeroBasedInt,
  }) {
    if (raw == null) return 0;
    if (raw is num) {
      final n = raw.toInt();
      if (preferZeroBasedInt && n >= 0 && n < options.length) return n;
      if (n == 0) return 0;
      if (n >= 1 && n <= options.length) return n - 1;
      return 0;
    }
    final str = raw.toString().trim();
    if (str.isEmpty) return 0;
    final upper = str.toUpperCase();
    // Single letter A-F (or "Option B" / "B)" / "B.")
    final letterMatch = RegExp(r'^(?:OPTION\s+)?([A-F])[).]?$')
        .firstMatch(upper);
    if (letterMatch != null) {
      final code = letterMatch.group(1)!.codeUnitAt(0) - 'A'.codeUnitAt(0);
      if (code >= 0 && code < options.length) return code;
    }
    // Exact option text match (checked before numeric fallback if text matches an option verbatim!)
    for (var i = 0; i < options.length; i++) {
      if (options[i].trim().toLowerCase() == str.toLowerCase()) {
        // Only prefer exact text match over numeric index when the string isn't a small 1-based index
        // OR when preferZeroBasedInt is false and the value is clearly non-index text.
        if (int.tryParse(str) == null) return i;
      }
    }
    final numVal = int.tryParse(upper);
    if (numVal != null) {
      if (preferZeroBasedInt && numVal >= 0 && numVal < options.length) {
        return numVal;
      }
      if (numVal == 0) return 0;
      if (numVal >= 1 && numVal <= options.length) return numVal - 1;
    }
    // Final exact text match even for numeric options like "4" if out of 1..N range
    for (var i = 0; i < options.length; i++) {
      if (options[i].trim().toLowerCase() == str.toLowerCase()) return i;
    }
    return 0;
  }

  static String _firstString(
    Map<String, dynamic> map,
    List<String> keys, {
    String fallback = '',
  }) {
    for (final k in keys) {
      final v = map[k];
      if (v is String && v.trim().isNotEmpty) return v.trim();
    }
    return fallback;
  }

  static int? _toInt(Object? value) => switch (value) {
    final int i => i,
    final num n => n.toInt(),
    final String s => int.tryParse(s.trim()),
    _ => null,
  };

  static List<List<String>> _splitCsvRows(
    String input, {
    required String delimiter,
  }) {
    final rows = <List<String>>[];
    var row = <String>[];
    final buf = StringBuffer();
    var inQuotes = false;

    for (var i = 0; i < input.length; i++) {
      final ch = input[i];
      if (inQuotes) {
        if (ch == '"') {
          if (i + 1 < input.length && input[i + 1] == '"') {
            buf.write('"');
            i++;
          } else {
            inQuotes = false;
          }
        } else {
          buf.write(ch);
        }
      } else {
        if (ch == '"') {
          inQuotes = true;
        } else if (ch == delimiter) {
          row.add(buf.toString());
          buf.clear();
        } else if (ch == '\r') {
          // handled with \n
        } else if (ch == '\n') {
          row.add(buf.toString());
          buf.clear();
          rows.add(row);
          row = <String>[];
        } else {
          buf.write(ch);
        }
      }
    }
    if (buf.isNotEmpty || row.isNotEmpty) {
      row.add(buf.toString());
      rows.add(row);
    }
    return rows;
  }
}

class _CsvHeaderMap {
  const _CsvHeaderMap({
    required this.promptIdx,
    required this.optionIdxs,
    required this.correctIdx,
    required this.zeroBasedHeader,
    required this.pointsIdx,
    required this.sectionIdx,
    required this.diffIdx,
    required this.explIdx,
  });

  final int promptIdx;
  final List<int> optionIdxs;
  final int? correctIdx;
  final bool zeroBasedHeader;
  final int? pointsIdx;
  final int? sectionIdx;
  final int? diffIdx;
  final int? explIdx;
}
