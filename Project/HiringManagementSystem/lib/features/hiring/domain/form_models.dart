// Application forms, screening rules and AI screening results (D024-D027).

int? _int(Object? value) => value is num ? value.toInt() : null;
double? _double(Object? value) => value is num ? value.toDouble() : null;

enum FieldKind {
  text('text', 'Short answer'),
  longText('longText', 'Long answer'),
  email('email', 'Email'),
  number('number', 'Number'),
  select('select', 'Dropdown'),
  yesNo('yesNo', 'Yes / No'),
  url('url', 'Link');

  const FieldKind(this.wire, this.label);
  final String wire;
  final String label;

  static FieldKind parse(Object? value) => FieldKind.values.firstWhere(
    (kind) => kind.wire == value,
    orElse: () => FieldKind.text,
  );
}

/// Questions HR can attach a meaning to, so rules and AI can use them.
enum FieldSemantic {
  university('university', 'University'),
  cgpa('cgpa', 'CGPA'),
  degree('degree', 'Degree / department'),
  graduationYear('graduationYear', 'Graduation year'),
  linkedin('linkedin', 'LinkedIn profile'),
  github('github', 'GitHub profile'),
  portfolio('portfolio', 'Portfolio link'),
  coverNote('coverNote', 'Cover note');

  const FieldSemantic(this.wire, this.label);
  final String wire;
  final String label;

  static FieldSemantic? parse(Object? value) {
    for (final item in FieldSemantic.values) {
      if (item.wire == value) return item;
    }
    return null;
  }
}

class FormFieldDef {
  const FormFieldDef({
    required this.fieldId,
    required this.kind,
    required this.label,
    this.required = false,
    this.options = const [],
    this.min,
    this.max,
    this.semantic,
    this.help,
  });

  factory FormFieldDef.fromJson(Map<String, dynamic> json) => FormFieldDef(
    fieldId: json['fieldId'] as String,
    kind: FieldKind.parse(json['kind']),
    label: json['label'] as String? ?? '',
    required: json['required'] == true,
    options: (json['options'] as List<dynamic>? ?? const [])
        .whereType<String>()
        .toList(growable: false),
    min: _double(json['min']),
    max: _double(json['max']),
    semantic: FieldSemantic.parse(json['semantic']),
    help: json['help'] as String?,
  );

  final String fieldId;
  final FieldKind kind;
  final String label;
  final bool required;
  final List<String> options;
  final double? min;
  final double? max;
  final FieldSemantic? semantic;
  final String? help;

  FormFieldDef copyWith({
    String? label,
    bool? required,
    List<String>? options,
    double? min,
    double? max,
    String? help,
    bool clearHelp = false,
  }) => FormFieldDef(
    fieldId: fieldId,
    kind: kind,
    label: label ?? this.label,
    required: required ?? this.required,
    options: options ?? this.options,
    min: min ?? this.min,
    max: max ?? this.max,
    semantic: semantic,
    help: clearHelp ? null : (help ?? this.help),
  );

  Map<String, Object?> toJson() => {
    'fieldId': fieldId,
    'kind': kind.wire,
    'label': label,
    'required': required,
    if (kind == FieldKind.select) 'options': options,
    if (kind == FieldKind.number && min != null) 'min': min,
    if (kind == FieldKind.number && max != null) 'max': max,
    if (semantic != null) 'semantic': semantic!.wire,
    if (help != null && help!.isNotEmpty) 'help': help,
  };

  /// A new question from a ready-made preset.
  static FormFieldDef preset(FieldSemantic semantic, {double cgpaScale = 4}) =>
      switch (semantic) {
        FieldSemantic.university => const FormFieldDef(
          fieldId: 'university',
          kind: FieldKind.text,
          label: 'University',
          required: true,
          semantic: FieldSemantic.university,
        ),
        FieldSemantic.cgpa => FormFieldDef(
          fieldId: 'cgpa',
          kind: FieldKind.number,
          label: 'CGPA',
          required: true,
          min: 0,
          max: cgpaScale,
          semantic: FieldSemantic.cgpa,
        ),
        FieldSemantic.degree => const FormFieldDef(
          fieldId: 'degree',
          kind: FieldKind.text,
          label: 'Degree / department',
          semantic: FieldSemantic.degree,
        ),
        FieldSemantic.graduationYear => const FormFieldDef(
          fieldId: 'graduationYear',
          kind: FieldKind.number,
          label: 'Graduation year',
          min: 1990,
          max: 2100,
          semantic: FieldSemantic.graduationYear,
        ),
        FieldSemantic.linkedin => const FormFieldDef(
          fieldId: 'linkedin',
          kind: FieldKind.url,
          label: 'LinkedIn profile',
          semantic: FieldSemantic.linkedin,
        ),
        FieldSemantic.github => const FormFieldDef(
          fieldId: 'github',
          kind: FieldKind.url,
          label: 'GitHub profile',
          semantic: FieldSemantic.github,
        ),
        FieldSemantic.portfolio => const FormFieldDef(
          fieldId: 'portfolio',
          kind: FieldKind.url,
          label: 'Portfolio link',
          semantic: FieldSemantic.portfolio,
        ),
        FieldSemantic.coverNote => const FormFieldDef(
          fieldId: 'coverNote',
          kind: FieldKind.longText,
          label: 'Why are you a good fit?',
          required: true,
          semantic: FieldSemantic.coverNote,
        ),
      };
}

class ScreeningRules {
  const ScreeningRules({
    this.minCgpa,
    this.universities = const [],
    this.universityRequired = false,
    this.passScore = 70,
    this.autoShortlist = true,
  });

  factory ScreeningRules.fromJson(Map<String, dynamic>? json) {
    final data = json ?? const {};
    return ScreeningRules(
      minCgpa: _double(data['minCgpa']),
      universities: (data['universities'] as List<dynamic>? ?? const [])
          .whereType<String>()
          .toList(growable: false),
      universityRequired: data['universityRule'] == 'required',
      passScore: _int(data['passScore']) ?? 70,
      autoShortlist: data['autoShortlist'] != false,
    );
  }

  final double? minCgpa;
  final List<String> universities;
  final bool universityRequired;
  final int passScore;
  final bool autoShortlist;

  ScreeningRules copyWith({
    double? minCgpa,
    bool clearMinCgpa = false,
    List<String>? universities,
    bool? universityRequired,
    int? passScore,
    bool? autoShortlist,
  }) => ScreeningRules(
    minCgpa: clearMinCgpa ? null : (minCgpa ?? this.minCgpa),
    universities: universities ?? this.universities,
    universityRequired: universityRequired ?? this.universityRequired,
    passScore: passScore ?? this.passScore,
    autoShortlist: autoShortlist ?? this.autoShortlist,
  );

  Map<String, Object?> toJson() => {
    if (minCgpa != null) 'minCgpa': minCgpa,
    'universities': universities,
    'universityRule': universityRequired ? 'required' : 'preferred',
    'passScore': passScore,
    'autoShortlist': autoShortlist,
  };
}

class ApplicationForm {
  const ApplicationForm({
    required this.formId,
    required this.jobId,
    required this.slug,
    required this.title,
    required this.intro,
    required this.fields,
    required this.screening,
    required this.isOpen,
  });

  factory ApplicationForm.fromJson(Map<String, dynamic> json) =>
      ApplicationForm(
        formId: json['form_id'] as String,
        jobId: json['job_id'] as String,
        slug: json['slug'] as String,
        title: json['title'] as String? ?? '',
        intro: json['intro'] as String? ?? '',
        fields: (json['fields'] as List<dynamic>? ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(FormFieldDef.fromJson)
            .toList(growable: false),
        screening: ScreeningRules.fromJson(
          json['screening'] as Map<String, dynamic>?,
        ),
        isOpen: json['is_open'] == true,
      );

  final String formId;
  final String jobId;
  final String slug;
  final String title;
  final String intro;
  final List<FormFieldDef> fields;
  final ScreeningRules screening;
  final bool isOpen;
}

enum FindingStatus { evidenced, mentioned, notFound, needsReview }

class ScreeningFinding {
  const ScreeningFinding({
    required this.label,
    required this.type,
    required this.status,
    required this.explanation,
    this.excerpt,
    this.page,
  });

  factory ScreeningFinding.fromJson(Map<String, dynamic> json) =>
      ScreeningFinding(
        label: json['label'] as String? ?? '',
        type: json['type'] as String? ?? 'required',
        status: FindingStatus.values.firstWhere(
          (s) => s.name == json['status'],
          orElse: () => FindingStatus.needsReview,
        ),
        explanation: json['explanation'] as String? ?? '',
        excerpt: json['excerpt'] as String?,
        page: _int(json['page']),
      );

  final String label;
  final String type;
  final FindingStatus status;
  final String explanation;
  final String? excerpt;
  final int? page;
}

class ScreeningRuleResult {
  const ScreeningRuleResult({
    required this.label,
    required this.passed,
    this.value,
  });

  factory ScreeningRuleResult.fromJson(Map<String, dynamic> json) =>
      ScreeningRuleResult(
        label: json['label'] as String? ?? '',
        passed: json['passed'] == true,
        value: json['value']?.toString(),
      );

  final String label;
  final bool passed;
  final String? value;
}

class ScreeningDetail {
  const ScreeningDetail({
    required this.status,
    this.score,
    this.recommendation,
    this.profile = const {},
    this.findings = const [],
    this.rules = const [],
    this.error,
    this.shortlistSource,
  });

  factory ScreeningDetail.fromJson(Map<String, dynamic> json) =>
      ScreeningDetail(
        status: json['status'] as String? ?? 'queued',
        score: _int(json['score']),
        recommendation: json['recommendation'] as String?,
        profile: (json['profile'] as Map<String, dynamic>?) ?? const {},
        findings: (json['findings'] as List<dynamic>? ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(ScreeningFinding.fromJson)
            .toList(growable: false),
        rules: (json['rules'] as List<dynamic>? ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(ScreeningRuleResult.fromJson)
            .toList(growable: false),
        error: json['error'] as String?,
        shortlistSource: json['shortlist_source'] as String?,
      );

  /// `queued`, `processing`, `done`, `unreadable` or `failed`.
  final String status;
  final int? score;
  final String? recommendation;
  final Map<String, dynamic> profile;
  final List<ScreeningFinding> findings;
  final List<ScreeningRuleResult> rules;
  final String? error;
  final String? shortlistSource;

  bool get isDone => status == 'done';
  bool get needsRun => status == 'queued' || status == 'failed';
}

/// Public link for a form, using the configured form site address.
class FormLink {
  static const base = String.fromEnvironment('PUBLIC_FORM_URL');

  static bool get isConfigured => base.isNotEmpty;

  static String? url(String slug, {String baseUrl = base}) {
    if (baseUrl.isEmpty) return null;
    return '${baseUrl.replaceFirst(RegExp(r'/+$'), '')}/f/$slug';
  }
}
