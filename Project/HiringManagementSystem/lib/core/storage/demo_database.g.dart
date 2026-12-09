// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'demo_database.dart';

// ignore_for_file: type=lint
class $JobsTableTable extends JobsTable
    with TableInfo<$JobsTableTable, JobsTableData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $JobsTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _jobIdMeta = const VerificationMeta('jobId');
  @override
  late final GeneratedColumn<String> jobId = GeneratedColumn<String>(
    'job_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _organizationIdMeta = const VerificationMeta(
    'organizationId',
  );
  @override
  late final GeneratedColumn<String> organizationId = GeneratedColumn<String>(
    'organization_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _categoryMeta = const VerificationMeta(
    'category',
  );
  @override
  late final GeneratedColumn<String> category = GeneratedColumn<String>(
    'category',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _versionMeta = const VerificationMeta(
    'version',
  );
  @override
  late final GeneratedColumn<int> version = GeneratedColumn<int>(
    'version',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _payloadJsonMeta = const VerificationMeta(
    'payloadJson',
  );
  @override
  late final GeneratedColumn<String> payloadJson = GeneratedColumn<String>(
    'payload_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtUtcMeta = const VerificationMeta(
    'updatedAtUtc',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAtUtc = GeneratedColumn<DateTime>(
    'updated_at_utc',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    jobId,
    organizationId,
    status,
    category,
    version,
    payloadJson,
    updatedAtUtc,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'jobs_table';
  @override
  VerificationContext validateIntegrity(
    Insertable<JobsTableData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('job_id')) {
      context.handle(
        _jobIdMeta,
        jobId.isAcceptableOrUnknown(data['job_id']!, _jobIdMeta),
      );
    } else if (isInserting) {
      context.missing(_jobIdMeta);
    }
    if (data.containsKey('organization_id')) {
      context.handle(
        _organizationIdMeta,
        organizationId.isAcceptableOrUnknown(
          data['organization_id']!,
          _organizationIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_organizationIdMeta);
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    } else if (isInserting) {
      context.missing(_statusMeta);
    }
    if (data.containsKey('category')) {
      context.handle(
        _categoryMeta,
        category.isAcceptableOrUnknown(data['category']!, _categoryMeta),
      );
    } else if (isInserting) {
      context.missing(_categoryMeta);
    }
    if (data.containsKey('version')) {
      context.handle(
        _versionMeta,
        version.isAcceptableOrUnknown(data['version']!, _versionMeta),
      );
    } else if (isInserting) {
      context.missing(_versionMeta);
    }
    if (data.containsKey('payload_json')) {
      context.handle(
        _payloadJsonMeta,
        payloadJson.isAcceptableOrUnknown(
          data['payload_json']!,
          _payloadJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_payloadJsonMeta);
    }
    if (data.containsKey('updated_at_utc')) {
      context.handle(
        _updatedAtUtcMeta,
        updatedAtUtc.isAcceptableOrUnknown(
          data['updated_at_utc']!,
          _updatedAtUtcMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_updatedAtUtcMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {jobId};
  @override
  JobsTableData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return JobsTableData(
      jobId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}job_id'],
      )!,
      organizationId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}organization_id'],
      )!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      category: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}category'],
      )!,
      version: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}version'],
      )!,
      payloadJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload_json'],
      )!,
      updatedAtUtc: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at_utc'],
      )!,
    );
  }

  @override
  $JobsTableTable createAlias(String alias) {
    return $JobsTableTable(attachedDatabase, alias);
  }
}

class JobsTableData extends DataClass implements Insertable<JobsTableData> {
  final String jobId;
  final String organizationId;
  final String status;
  final String category;
  final int version;
  final String payloadJson;
  final DateTime updatedAtUtc;
  const JobsTableData({
    required this.jobId,
    required this.organizationId,
    required this.status,
    required this.category,
    required this.version,
    required this.payloadJson,
    required this.updatedAtUtc,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['job_id'] = Variable<String>(jobId);
    map['organization_id'] = Variable<String>(organizationId);
    map['status'] = Variable<String>(status);
    map['category'] = Variable<String>(category);
    map['version'] = Variable<int>(version);
    map['payload_json'] = Variable<String>(payloadJson);
    map['updated_at_utc'] = Variable<DateTime>(updatedAtUtc);
    return map;
  }

  JobsTableCompanion toCompanion(bool nullToAbsent) {
    return JobsTableCompanion(
      jobId: Value(jobId),
      organizationId: Value(organizationId),
      status: Value(status),
      category: Value(category),
      version: Value(version),
      payloadJson: Value(payloadJson),
      updatedAtUtc: Value(updatedAtUtc),
    );
  }

  factory JobsTableData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return JobsTableData(
      jobId: serializer.fromJson<String>(json['jobId']),
      organizationId: serializer.fromJson<String>(json['organizationId']),
      status: serializer.fromJson<String>(json['status']),
      category: serializer.fromJson<String>(json['category']),
      version: serializer.fromJson<int>(json['version']),
      payloadJson: serializer.fromJson<String>(json['payloadJson']),
      updatedAtUtc: serializer.fromJson<DateTime>(json['updatedAtUtc']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'jobId': serializer.toJson<String>(jobId),
      'organizationId': serializer.toJson<String>(organizationId),
      'status': serializer.toJson<String>(status),
      'category': serializer.toJson<String>(category),
      'version': serializer.toJson<int>(version),
      'payloadJson': serializer.toJson<String>(payloadJson),
      'updatedAtUtc': serializer.toJson<DateTime>(updatedAtUtc),
    };
  }

  JobsTableData copyWith({
    String? jobId,
    String? organizationId,
    String? status,
    String? category,
    int? version,
    String? payloadJson,
    DateTime? updatedAtUtc,
  }) => JobsTableData(
    jobId: jobId ?? this.jobId,
    organizationId: organizationId ?? this.organizationId,
    status: status ?? this.status,
    category: category ?? this.category,
    version: version ?? this.version,
    payloadJson: payloadJson ?? this.payloadJson,
    updatedAtUtc: updatedAtUtc ?? this.updatedAtUtc,
  );
  JobsTableData copyWithCompanion(JobsTableCompanion data) {
    return JobsTableData(
      jobId: data.jobId.present ? data.jobId.value : this.jobId,
      organizationId: data.organizationId.present
          ? data.organizationId.value
          : this.organizationId,
      status: data.status.present ? data.status.value : this.status,
      category: data.category.present ? data.category.value : this.category,
      version: data.version.present ? data.version.value : this.version,
      payloadJson: data.payloadJson.present
          ? data.payloadJson.value
          : this.payloadJson,
      updatedAtUtc: data.updatedAtUtc.present
          ? data.updatedAtUtc.value
          : this.updatedAtUtc,
    );
  }

  @override
  String toString() {
    return (StringBuffer('JobsTableData(')
          ..write('jobId: $jobId, ')
          ..write('organizationId: $organizationId, ')
          ..write('status: $status, ')
          ..write('category: $category, ')
          ..write('version: $version, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('updatedAtUtc: $updatedAtUtc')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    jobId,
    organizationId,
    status,
    category,
    version,
    payloadJson,
    updatedAtUtc,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is JobsTableData &&
          other.jobId == this.jobId &&
          other.organizationId == this.organizationId &&
          other.status == this.status &&
          other.category == this.category &&
          other.version == this.version &&
          other.payloadJson == this.payloadJson &&
          other.updatedAtUtc == this.updatedAtUtc);
}

class JobsTableCompanion extends UpdateCompanion<JobsTableData> {
  final Value<String> jobId;
  final Value<String> organizationId;
  final Value<String> status;
  final Value<String> category;
  final Value<int> version;
  final Value<String> payloadJson;
  final Value<DateTime> updatedAtUtc;
  final Value<int> rowid;
  const JobsTableCompanion({
    this.jobId = const Value.absent(),
    this.organizationId = const Value.absent(),
    this.status = const Value.absent(),
    this.category = const Value.absent(),
    this.version = const Value.absent(),
    this.payloadJson = const Value.absent(),
    this.updatedAtUtc = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  JobsTableCompanion.insert({
    required String jobId,
    required String organizationId,
    required String status,
    required String category,
    required int version,
    required String payloadJson,
    required DateTime updatedAtUtc,
    this.rowid = const Value.absent(),
  }) : jobId = Value(jobId),
       organizationId = Value(organizationId),
       status = Value(status),
       category = Value(category),
       version = Value(version),
       payloadJson = Value(payloadJson),
       updatedAtUtc = Value(updatedAtUtc);
  static Insertable<JobsTableData> custom({
    Expression<String>? jobId,
    Expression<String>? organizationId,
    Expression<String>? status,
    Expression<String>? category,
    Expression<int>? version,
    Expression<String>? payloadJson,
    Expression<DateTime>? updatedAtUtc,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (jobId != null) 'job_id': jobId,
      if (organizationId != null) 'organization_id': organizationId,
      if (status != null) 'status': status,
      if (category != null) 'category': category,
      if (version != null) 'version': version,
      if (payloadJson != null) 'payload_json': payloadJson,
      if (updatedAtUtc != null) 'updated_at_utc': updatedAtUtc,
      if (rowid != null) 'rowid': rowid,
    });
  }

  JobsTableCompanion copyWith({
    Value<String>? jobId,
    Value<String>? organizationId,
    Value<String>? status,
    Value<String>? category,
    Value<int>? version,
    Value<String>? payloadJson,
    Value<DateTime>? updatedAtUtc,
    Value<int>? rowid,
  }) {
    return JobsTableCompanion(
      jobId: jobId ?? this.jobId,
      organizationId: organizationId ?? this.organizationId,
      status: status ?? this.status,
      category: category ?? this.category,
      version: version ?? this.version,
      payloadJson: payloadJson ?? this.payloadJson,
      updatedAtUtc: updatedAtUtc ?? this.updatedAtUtc,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (jobId.present) {
      map['job_id'] = Variable<String>(jobId.value);
    }
    if (organizationId.present) {
      map['organization_id'] = Variable<String>(organizationId.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (category.present) {
      map['category'] = Variable<String>(category.value);
    }
    if (version.present) {
      map['version'] = Variable<int>(version.value);
    }
    if (payloadJson.present) {
      map['payload_json'] = Variable<String>(payloadJson.value);
    }
    if (updatedAtUtc.present) {
      map['updated_at_utc'] = Variable<DateTime>(updatedAtUtc.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('JobsTableCompanion(')
          ..write('jobId: $jobId, ')
          ..write('organizationId: $organizationId, ')
          ..write('status: $status, ')
          ..write('category: $category, ')
          ..write('version: $version, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('updatedAtUtc: $updatedAtUtc, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ApplicationDraftsTableTable extends ApplicationDraftsTable
    with TableInfo<$ApplicationDraftsTableTable, ApplicationDraftsTableData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ApplicationDraftsTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _candidateIdMeta = const VerificationMeta(
    'candidateId',
  );
  @override
  late final GeneratedColumn<String> candidateId = GeneratedColumn<String>(
    'candidate_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _jobIdMeta = const VerificationMeta('jobId');
  @override
  late final GeneratedColumn<String> jobId = GeneratedColumn<String>(
    'job_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _payloadJsonMeta = const VerificationMeta(
    'payloadJson',
  );
  @override
  late final GeneratedColumn<String> payloadJson = GeneratedColumn<String>(
    'payload_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtUtcMeta = const VerificationMeta(
    'updatedAtUtc',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAtUtc = GeneratedColumn<DateTime>(
    'updated_at_utc',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    candidateId,
    jobId,
    payloadJson,
    updatedAtUtc,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'application_drafts_table';
  @override
  VerificationContext validateIntegrity(
    Insertable<ApplicationDraftsTableData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('candidate_id')) {
      context.handle(
        _candidateIdMeta,
        candidateId.isAcceptableOrUnknown(
          data['candidate_id']!,
          _candidateIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_candidateIdMeta);
    }
    if (data.containsKey('job_id')) {
      context.handle(
        _jobIdMeta,
        jobId.isAcceptableOrUnknown(data['job_id']!, _jobIdMeta),
      );
    } else if (isInserting) {
      context.missing(_jobIdMeta);
    }
    if (data.containsKey('payload_json')) {
      context.handle(
        _payloadJsonMeta,
        payloadJson.isAcceptableOrUnknown(
          data['payload_json']!,
          _payloadJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_payloadJsonMeta);
    }
    if (data.containsKey('updated_at_utc')) {
      context.handle(
        _updatedAtUtcMeta,
        updatedAtUtc.isAcceptableOrUnknown(
          data['updated_at_utc']!,
          _updatedAtUtcMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_updatedAtUtcMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {candidateId, jobId};
  @override
  ApplicationDraftsTableData map(
    Map<String, dynamic> data, {
    String? tablePrefix,
  }) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ApplicationDraftsTableData(
      candidateId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}candidate_id'],
      )!,
      jobId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}job_id'],
      )!,
      payloadJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload_json'],
      )!,
      updatedAtUtc: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at_utc'],
      )!,
    );
  }

  @override
  $ApplicationDraftsTableTable createAlias(String alias) {
    return $ApplicationDraftsTableTable(attachedDatabase, alias);
  }
}

class ApplicationDraftsTableData extends DataClass
    implements Insertable<ApplicationDraftsTableData> {
  final String candidateId;
  final String jobId;
  final String payloadJson;
  final DateTime updatedAtUtc;
  const ApplicationDraftsTableData({
    required this.candidateId,
    required this.jobId,
    required this.payloadJson,
    required this.updatedAtUtc,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['candidate_id'] = Variable<String>(candidateId);
    map['job_id'] = Variable<String>(jobId);
    map['payload_json'] = Variable<String>(payloadJson);
    map['updated_at_utc'] = Variable<DateTime>(updatedAtUtc);
    return map;
  }

  ApplicationDraftsTableCompanion toCompanion(bool nullToAbsent) {
    return ApplicationDraftsTableCompanion(
      candidateId: Value(candidateId),
      jobId: Value(jobId),
      payloadJson: Value(payloadJson),
      updatedAtUtc: Value(updatedAtUtc),
    );
  }

  factory ApplicationDraftsTableData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ApplicationDraftsTableData(
      candidateId: serializer.fromJson<String>(json['candidateId']),
      jobId: serializer.fromJson<String>(json['jobId']),
      payloadJson: serializer.fromJson<String>(json['payloadJson']),
      updatedAtUtc: serializer.fromJson<DateTime>(json['updatedAtUtc']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'candidateId': serializer.toJson<String>(candidateId),
      'jobId': serializer.toJson<String>(jobId),
      'payloadJson': serializer.toJson<String>(payloadJson),
      'updatedAtUtc': serializer.toJson<DateTime>(updatedAtUtc),
    };
  }

  ApplicationDraftsTableData copyWith({
    String? candidateId,
    String? jobId,
    String? payloadJson,
    DateTime? updatedAtUtc,
  }) => ApplicationDraftsTableData(
    candidateId: candidateId ?? this.candidateId,
    jobId: jobId ?? this.jobId,
    payloadJson: payloadJson ?? this.payloadJson,
    updatedAtUtc: updatedAtUtc ?? this.updatedAtUtc,
  );
  ApplicationDraftsTableData copyWithCompanion(
    ApplicationDraftsTableCompanion data,
  ) {
    return ApplicationDraftsTableData(
      candidateId: data.candidateId.present
          ? data.candidateId.value
          : this.candidateId,
      jobId: data.jobId.present ? data.jobId.value : this.jobId,
      payloadJson: data.payloadJson.present
          ? data.payloadJson.value
          : this.payloadJson,
      updatedAtUtc: data.updatedAtUtc.present
          ? data.updatedAtUtc.value
          : this.updatedAtUtc,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ApplicationDraftsTableData(')
          ..write('candidateId: $candidateId, ')
          ..write('jobId: $jobId, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('updatedAtUtc: $updatedAtUtc')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(candidateId, jobId, payloadJson, updatedAtUtc);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ApplicationDraftsTableData &&
          other.candidateId == this.candidateId &&
          other.jobId == this.jobId &&
          other.payloadJson == this.payloadJson &&
          other.updatedAtUtc == this.updatedAtUtc);
}

class ApplicationDraftsTableCompanion
    extends UpdateCompanion<ApplicationDraftsTableData> {
  final Value<String> candidateId;
  final Value<String> jobId;
  final Value<String> payloadJson;
  final Value<DateTime> updatedAtUtc;
  final Value<int> rowid;
  const ApplicationDraftsTableCompanion({
    this.candidateId = const Value.absent(),
    this.jobId = const Value.absent(),
    this.payloadJson = const Value.absent(),
    this.updatedAtUtc = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ApplicationDraftsTableCompanion.insert({
    required String candidateId,
    required String jobId,
    required String payloadJson,
    required DateTime updatedAtUtc,
    this.rowid = const Value.absent(),
  }) : candidateId = Value(candidateId),
       jobId = Value(jobId),
       payloadJson = Value(payloadJson),
       updatedAtUtc = Value(updatedAtUtc);
  static Insertable<ApplicationDraftsTableData> custom({
    Expression<String>? candidateId,
    Expression<String>? jobId,
    Expression<String>? payloadJson,
    Expression<DateTime>? updatedAtUtc,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (candidateId != null) 'candidate_id': candidateId,
      if (jobId != null) 'job_id': jobId,
      if (payloadJson != null) 'payload_json': payloadJson,
      if (updatedAtUtc != null) 'updated_at_utc': updatedAtUtc,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ApplicationDraftsTableCompanion copyWith({
    Value<String>? candidateId,
    Value<String>? jobId,
    Value<String>? payloadJson,
    Value<DateTime>? updatedAtUtc,
    Value<int>? rowid,
  }) {
    return ApplicationDraftsTableCompanion(
      candidateId: candidateId ?? this.candidateId,
      jobId: jobId ?? this.jobId,
      payloadJson: payloadJson ?? this.payloadJson,
      updatedAtUtc: updatedAtUtc ?? this.updatedAtUtc,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (candidateId.present) {
      map['candidate_id'] = Variable<String>(candidateId.value);
    }
    if (jobId.present) {
      map['job_id'] = Variable<String>(jobId.value);
    }
    if (payloadJson.present) {
      map['payload_json'] = Variable<String>(payloadJson.value);
    }
    if (updatedAtUtc.present) {
      map['updated_at_utc'] = Variable<DateTime>(updatedAtUtc.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ApplicationDraftsTableCompanion(')
          ..write('candidateId: $candidateId, ')
          ..write('jobId: $jobId, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('updatedAtUtc: $updatedAtUtc, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ApplicationsTableTable extends ApplicationsTable
    with TableInfo<$ApplicationsTableTable, ApplicationsTableData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ApplicationsTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _applicationIdMeta = const VerificationMeta(
    'applicationId',
  );
  @override
  late final GeneratedColumn<String> applicationId = GeneratedColumn<String>(
    'application_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _jobIdMeta = const VerificationMeta('jobId');
  @override
  late final GeneratedColumn<String> jobId = GeneratedColumn<String>(
    'job_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _candidateIdMeta = const VerificationMeta(
    'candidateId',
  );
  @override
  late final GeneratedColumn<String> candidateId = GeneratedColumn<String>(
    'candidate_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _versionMeta = const VerificationMeta(
    'version',
  );
  @override
  late final GeneratedColumn<int> version = GeneratedColumn<int>(
    'version',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _payloadJsonMeta = const VerificationMeta(
    'payloadJson',
  );
  @override
  late final GeneratedColumn<String> payloadJson = GeneratedColumn<String>(
    'payload_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtUtcMeta = const VerificationMeta(
    'updatedAtUtc',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAtUtc = GeneratedColumn<DateTime>(
    'updated_at_utc',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    applicationId,
    jobId,
    candidateId,
    status,
    version,
    payloadJson,
    updatedAtUtc,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'applications_table';
  @override
  VerificationContext validateIntegrity(
    Insertable<ApplicationsTableData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('application_id')) {
      context.handle(
        _applicationIdMeta,
        applicationId.isAcceptableOrUnknown(
          data['application_id']!,
          _applicationIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_applicationIdMeta);
    }
    if (data.containsKey('job_id')) {
      context.handle(
        _jobIdMeta,
        jobId.isAcceptableOrUnknown(data['job_id']!, _jobIdMeta),
      );
    } else if (isInserting) {
      context.missing(_jobIdMeta);
    }
    if (data.containsKey('candidate_id')) {
      context.handle(
        _candidateIdMeta,
        candidateId.isAcceptableOrUnknown(
          data['candidate_id']!,
          _candidateIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_candidateIdMeta);
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    } else if (isInserting) {
      context.missing(_statusMeta);
    }
    if (data.containsKey('version')) {
      context.handle(
        _versionMeta,
        version.isAcceptableOrUnknown(data['version']!, _versionMeta),
      );
    } else if (isInserting) {
      context.missing(_versionMeta);
    }
    if (data.containsKey('payload_json')) {
      context.handle(
        _payloadJsonMeta,
        payloadJson.isAcceptableOrUnknown(
          data['payload_json']!,
          _payloadJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_payloadJsonMeta);
    }
    if (data.containsKey('updated_at_utc')) {
      context.handle(
        _updatedAtUtcMeta,
        updatedAtUtc.isAcceptableOrUnknown(
          data['updated_at_utc']!,
          _updatedAtUtcMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_updatedAtUtcMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {applicationId};
  @override
  List<Set<GeneratedColumn>> get uniqueKeys => [
    {jobId, candidateId},
  ];
  @override
  ApplicationsTableData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ApplicationsTableData(
      applicationId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}application_id'],
      )!,
      jobId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}job_id'],
      )!,
      candidateId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}candidate_id'],
      )!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      version: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}version'],
      )!,
      payloadJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload_json'],
      )!,
      updatedAtUtc: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at_utc'],
      )!,
    );
  }

  @override
  $ApplicationsTableTable createAlias(String alias) {
    return $ApplicationsTableTable(attachedDatabase, alias);
  }
}

class ApplicationsTableData extends DataClass
    implements Insertable<ApplicationsTableData> {
  final String applicationId;
  final String jobId;
  final String candidateId;
  final String status;
  final int version;
  final String payloadJson;
  final DateTime updatedAtUtc;
  const ApplicationsTableData({
    required this.applicationId,
    required this.jobId,
    required this.candidateId,
    required this.status,
    required this.version,
    required this.payloadJson,
    required this.updatedAtUtc,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['application_id'] = Variable<String>(applicationId);
    map['job_id'] = Variable<String>(jobId);
    map['candidate_id'] = Variable<String>(candidateId);
    map['status'] = Variable<String>(status);
    map['version'] = Variable<int>(version);
    map['payload_json'] = Variable<String>(payloadJson);
    map['updated_at_utc'] = Variable<DateTime>(updatedAtUtc);
    return map;
  }

  ApplicationsTableCompanion toCompanion(bool nullToAbsent) {
    return ApplicationsTableCompanion(
      applicationId: Value(applicationId),
      jobId: Value(jobId),
      candidateId: Value(candidateId),
      status: Value(status),
      version: Value(version),
      payloadJson: Value(payloadJson),
      updatedAtUtc: Value(updatedAtUtc),
    );
  }

  factory ApplicationsTableData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ApplicationsTableData(
      applicationId: serializer.fromJson<String>(json['applicationId']),
      jobId: serializer.fromJson<String>(json['jobId']),
      candidateId: serializer.fromJson<String>(json['candidateId']),
      status: serializer.fromJson<String>(json['status']),
      version: serializer.fromJson<int>(json['version']),
      payloadJson: serializer.fromJson<String>(json['payloadJson']),
      updatedAtUtc: serializer.fromJson<DateTime>(json['updatedAtUtc']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'applicationId': serializer.toJson<String>(applicationId),
      'jobId': serializer.toJson<String>(jobId),
      'candidateId': serializer.toJson<String>(candidateId),
      'status': serializer.toJson<String>(status),
      'version': serializer.toJson<int>(version),
      'payloadJson': serializer.toJson<String>(payloadJson),
      'updatedAtUtc': serializer.toJson<DateTime>(updatedAtUtc),
    };
  }

  ApplicationsTableData copyWith({
    String? applicationId,
    String? jobId,
    String? candidateId,
    String? status,
    int? version,
    String? payloadJson,
    DateTime? updatedAtUtc,
  }) => ApplicationsTableData(
    applicationId: applicationId ?? this.applicationId,
    jobId: jobId ?? this.jobId,
    candidateId: candidateId ?? this.candidateId,
    status: status ?? this.status,
    version: version ?? this.version,
    payloadJson: payloadJson ?? this.payloadJson,
    updatedAtUtc: updatedAtUtc ?? this.updatedAtUtc,
  );
  ApplicationsTableData copyWithCompanion(ApplicationsTableCompanion data) {
    return ApplicationsTableData(
      applicationId: data.applicationId.present
          ? data.applicationId.value
          : this.applicationId,
      jobId: data.jobId.present ? data.jobId.value : this.jobId,
      candidateId: data.candidateId.present
          ? data.candidateId.value
          : this.candidateId,
      status: data.status.present ? data.status.value : this.status,
      version: data.version.present ? data.version.value : this.version,
      payloadJson: data.payloadJson.present
          ? data.payloadJson.value
          : this.payloadJson,
      updatedAtUtc: data.updatedAtUtc.present
          ? data.updatedAtUtc.value
          : this.updatedAtUtc,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ApplicationsTableData(')
          ..write('applicationId: $applicationId, ')
          ..write('jobId: $jobId, ')
          ..write('candidateId: $candidateId, ')
          ..write('status: $status, ')
          ..write('version: $version, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('updatedAtUtc: $updatedAtUtc')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    applicationId,
    jobId,
    candidateId,
    status,
    version,
    payloadJson,
    updatedAtUtc,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ApplicationsTableData &&
          other.applicationId == this.applicationId &&
          other.jobId == this.jobId &&
          other.candidateId == this.candidateId &&
          other.status == this.status &&
          other.version == this.version &&
          other.payloadJson == this.payloadJson &&
          other.updatedAtUtc == this.updatedAtUtc);
}

class ApplicationsTableCompanion
    extends UpdateCompanion<ApplicationsTableData> {
  final Value<String> applicationId;
  final Value<String> jobId;
  final Value<String> candidateId;
  final Value<String> status;
  final Value<int> version;
  final Value<String> payloadJson;
  final Value<DateTime> updatedAtUtc;
  final Value<int> rowid;
  const ApplicationsTableCompanion({
    this.applicationId = const Value.absent(),
    this.jobId = const Value.absent(),
    this.candidateId = const Value.absent(),
    this.status = const Value.absent(),
    this.version = const Value.absent(),
    this.payloadJson = const Value.absent(),
    this.updatedAtUtc = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ApplicationsTableCompanion.insert({
    required String applicationId,
    required String jobId,
    required String candidateId,
    required String status,
    required int version,
    required String payloadJson,
    required DateTime updatedAtUtc,
    this.rowid = const Value.absent(),
  }) : applicationId = Value(applicationId),
       jobId = Value(jobId),
       candidateId = Value(candidateId),
       status = Value(status),
       version = Value(version),
       payloadJson = Value(payloadJson),
       updatedAtUtc = Value(updatedAtUtc);
  static Insertable<ApplicationsTableData> custom({
    Expression<String>? applicationId,
    Expression<String>? jobId,
    Expression<String>? candidateId,
    Expression<String>? status,
    Expression<int>? version,
    Expression<String>? payloadJson,
    Expression<DateTime>? updatedAtUtc,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (applicationId != null) 'application_id': applicationId,
      if (jobId != null) 'job_id': jobId,
      if (candidateId != null) 'candidate_id': candidateId,
      if (status != null) 'status': status,
      if (version != null) 'version': version,
      if (payloadJson != null) 'payload_json': payloadJson,
      if (updatedAtUtc != null) 'updated_at_utc': updatedAtUtc,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ApplicationsTableCompanion copyWith({
    Value<String>? applicationId,
    Value<String>? jobId,
    Value<String>? candidateId,
    Value<String>? status,
    Value<int>? version,
    Value<String>? payloadJson,
    Value<DateTime>? updatedAtUtc,
    Value<int>? rowid,
  }) {
    return ApplicationsTableCompanion(
      applicationId: applicationId ?? this.applicationId,
      jobId: jobId ?? this.jobId,
      candidateId: candidateId ?? this.candidateId,
      status: status ?? this.status,
      version: version ?? this.version,
      payloadJson: payloadJson ?? this.payloadJson,
      updatedAtUtc: updatedAtUtc ?? this.updatedAtUtc,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (applicationId.present) {
      map['application_id'] = Variable<String>(applicationId.value);
    }
    if (jobId.present) {
      map['job_id'] = Variable<String>(jobId.value);
    }
    if (candidateId.present) {
      map['candidate_id'] = Variable<String>(candidateId.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (version.present) {
      map['version'] = Variable<int>(version.value);
    }
    if (payloadJson.present) {
      map['payload_json'] = Variable<String>(payloadJson.value);
    }
    if (updatedAtUtc.present) {
      map['updated_at_utc'] = Variable<DateTime>(updatedAtUtc.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ApplicationsTableCompanion(')
          ..write('applicationId: $applicationId, ')
          ..write('jobId: $jobId, ')
          ..write('candidateId: $candidateId, ')
          ..write('status: $status, ')
          ..write('version: $version, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('updatedAtUtc: $updatedAtUtc, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CvDocumentsTableTable extends CvDocumentsTable
    with TableInfo<$CvDocumentsTableTable, CvDocumentsTableData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CvDocumentsTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _documentIdMeta = const VerificationMeta(
    'documentId',
  );
  @override
  late final GeneratedColumn<String> documentId = GeneratedColumn<String>(
    'document_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _applicationIdMeta = const VerificationMeta(
    'applicationId',
  );
  @override
  late final GeneratedColumn<String> applicationId = GeneratedColumn<String>(
    'application_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _versionMeta = const VerificationMeta(
    'version',
  );
  @override
  late final GeneratedColumn<int> version = GeneratedColumn<int>(
    'version',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _processingStateMeta = const VerificationMeta(
    'processingState',
  );
  @override
  late final GeneratedColumn<String> processingState = GeneratedColumn<String>(
    'processing_state',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _payloadJsonMeta = const VerificationMeta(
    'payloadJson',
  );
  @override
  late final GeneratedColumn<String> payloadJson = GeneratedColumn<String>(
    'payload_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    documentId,
    applicationId,
    version,
    processingState,
    payloadJson,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'cv_documents_table';
  @override
  VerificationContext validateIntegrity(
    Insertable<CvDocumentsTableData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('document_id')) {
      context.handle(
        _documentIdMeta,
        documentId.isAcceptableOrUnknown(data['document_id']!, _documentIdMeta),
      );
    } else if (isInserting) {
      context.missing(_documentIdMeta);
    }
    if (data.containsKey('application_id')) {
      context.handle(
        _applicationIdMeta,
        applicationId.isAcceptableOrUnknown(
          data['application_id']!,
          _applicationIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_applicationIdMeta);
    }
    if (data.containsKey('version')) {
      context.handle(
        _versionMeta,
        version.isAcceptableOrUnknown(data['version']!, _versionMeta),
      );
    } else if (isInserting) {
      context.missing(_versionMeta);
    }
    if (data.containsKey('processing_state')) {
      context.handle(
        _processingStateMeta,
        processingState.isAcceptableOrUnknown(
          data['processing_state']!,
          _processingStateMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_processingStateMeta);
    }
    if (data.containsKey('payload_json')) {
      context.handle(
        _payloadJsonMeta,
        payloadJson.isAcceptableOrUnknown(
          data['payload_json']!,
          _payloadJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_payloadJsonMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {documentId};
  @override
  CvDocumentsTableData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CvDocumentsTableData(
      documentId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}document_id'],
      )!,
      applicationId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}application_id'],
      )!,
      version: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}version'],
      )!,
      processingState: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}processing_state'],
      )!,
      payloadJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload_json'],
      )!,
    );
  }

  @override
  $CvDocumentsTableTable createAlias(String alias) {
    return $CvDocumentsTableTable(attachedDatabase, alias);
  }
}

class CvDocumentsTableData extends DataClass
    implements Insertable<CvDocumentsTableData> {
  final String documentId;
  final String applicationId;
  final int version;
  final String processingState;
  final String payloadJson;
  const CvDocumentsTableData({
    required this.documentId,
    required this.applicationId,
    required this.version,
    required this.processingState,
    required this.payloadJson,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['document_id'] = Variable<String>(documentId);
    map['application_id'] = Variable<String>(applicationId);
    map['version'] = Variable<int>(version);
    map['processing_state'] = Variable<String>(processingState);
    map['payload_json'] = Variable<String>(payloadJson);
    return map;
  }

  CvDocumentsTableCompanion toCompanion(bool nullToAbsent) {
    return CvDocumentsTableCompanion(
      documentId: Value(documentId),
      applicationId: Value(applicationId),
      version: Value(version),
      processingState: Value(processingState),
      payloadJson: Value(payloadJson),
    );
  }

  factory CvDocumentsTableData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CvDocumentsTableData(
      documentId: serializer.fromJson<String>(json['documentId']),
      applicationId: serializer.fromJson<String>(json['applicationId']),
      version: serializer.fromJson<int>(json['version']),
      processingState: serializer.fromJson<String>(json['processingState']),
      payloadJson: serializer.fromJson<String>(json['payloadJson']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'documentId': serializer.toJson<String>(documentId),
      'applicationId': serializer.toJson<String>(applicationId),
      'version': serializer.toJson<int>(version),
      'processingState': serializer.toJson<String>(processingState),
      'payloadJson': serializer.toJson<String>(payloadJson),
    };
  }

  CvDocumentsTableData copyWith({
    String? documentId,
    String? applicationId,
    int? version,
    String? processingState,
    String? payloadJson,
  }) => CvDocumentsTableData(
    documentId: documentId ?? this.documentId,
    applicationId: applicationId ?? this.applicationId,
    version: version ?? this.version,
    processingState: processingState ?? this.processingState,
    payloadJson: payloadJson ?? this.payloadJson,
  );
  CvDocumentsTableData copyWithCompanion(CvDocumentsTableCompanion data) {
    return CvDocumentsTableData(
      documentId: data.documentId.present
          ? data.documentId.value
          : this.documentId,
      applicationId: data.applicationId.present
          ? data.applicationId.value
          : this.applicationId,
      version: data.version.present ? data.version.value : this.version,
      processingState: data.processingState.present
          ? data.processingState.value
          : this.processingState,
      payloadJson: data.payloadJson.present
          ? data.payloadJson.value
          : this.payloadJson,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CvDocumentsTableData(')
          ..write('documentId: $documentId, ')
          ..write('applicationId: $applicationId, ')
          ..write('version: $version, ')
          ..write('processingState: $processingState, ')
          ..write('payloadJson: $payloadJson')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    documentId,
    applicationId,
    version,
    processingState,
    payloadJson,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CvDocumentsTableData &&
          other.documentId == this.documentId &&
          other.applicationId == this.applicationId &&
          other.version == this.version &&
          other.processingState == this.processingState &&
          other.payloadJson == this.payloadJson);
}

class CvDocumentsTableCompanion extends UpdateCompanion<CvDocumentsTableData> {
  final Value<String> documentId;
  final Value<String> applicationId;
  final Value<int> version;
  final Value<String> processingState;
  final Value<String> payloadJson;
  final Value<int> rowid;
  const CvDocumentsTableCompanion({
    this.documentId = const Value.absent(),
    this.applicationId = const Value.absent(),
    this.version = const Value.absent(),
    this.processingState = const Value.absent(),
    this.payloadJson = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CvDocumentsTableCompanion.insert({
    required String documentId,
    required String applicationId,
    required int version,
    required String processingState,
    required String payloadJson,
    this.rowid = const Value.absent(),
  }) : documentId = Value(documentId),
       applicationId = Value(applicationId),
       version = Value(version),
       processingState = Value(processingState),
       payloadJson = Value(payloadJson);
  static Insertable<CvDocumentsTableData> custom({
    Expression<String>? documentId,
    Expression<String>? applicationId,
    Expression<int>? version,
    Expression<String>? processingState,
    Expression<String>? payloadJson,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (documentId != null) 'document_id': documentId,
      if (applicationId != null) 'application_id': applicationId,
      if (version != null) 'version': version,
      if (processingState != null) 'processing_state': processingState,
      if (payloadJson != null) 'payload_json': payloadJson,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CvDocumentsTableCompanion copyWith({
    Value<String>? documentId,
    Value<String>? applicationId,
    Value<int>? version,
    Value<String>? processingState,
    Value<String>? payloadJson,
    Value<int>? rowid,
  }) {
    return CvDocumentsTableCompanion(
      documentId: documentId ?? this.documentId,
      applicationId: applicationId ?? this.applicationId,
      version: version ?? this.version,
      processingState: processingState ?? this.processingState,
      payloadJson: payloadJson ?? this.payloadJson,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (documentId.present) {
      map['document_id'] = Variable<String>(documentId.value);
    }
    if (applicationId.present) {
      map['application_id'] = Variable<String>(applicationId.value);
    }
    if (version.present) {
      map['version'] = Variable<int>(version.value);
    }
    if (processingState.present) {
      map['processing_state'] = Variable<String>(processingState.value);
    }
    if (payloadJson.present) {
      map['payload_json'] = Variable<String>(payloadJson.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CvDocumentsTableCompanion(')
          ..write('documentId: $documentId, ')
          ..write('applicationId: $applicationId, ')
          ..write('version: $version, ')
          ..write('processingState: $processingState, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CvInsightsTableTable extends CvInsightsTable
    with TableInfo<$CvInsightsTableTable, CvInsightsTableData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CvInsightsTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _insightIdMeta = const VerificationMeta(
    'insightId',
  );
  @override
  late final GeneratedColumn<String> insightId = GeneratedColumn<String>(
    'insight_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _applicationIdMeta = const VerificationMeta(
    'applicationId',
  );
  @override
  late final GeneratedColumn<String> applicationId = GeneratedColumn<String>(
    'application_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _cvVersionMeta = const VerificationMeta(
    'cvVersion',
  );
  @override
  late final GeneratedColumn<int> cvVersion = GeneratedColumn<int>(
    'cv_version',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _payloadJsonMeta = const VerificationMeta(
    'payloadJson',
  );
  @override
  late final GeneratedColumn<String> payloadJson = GeneratedColumn<String>(
    'payload_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    insightId,
    applicationId,
    cvVersion,
    payloadJson,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'cv_insights_table';
  @override
  VerificationContext validateIntegrity(
    Insertable<CvInsightsTableData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('insight_id')) {
      context.handle(
        _insightIdMeta,
        insightId.isAcceptableOrUnknown(data['insight_id']!, _insightIdMeta),
      );
    } else if (isInserting) {
      context.missing(_insightIdMeta);
    }
    if (data.containsKey('application_id')) {
      context.handle(
        _applicationIdMeta,
        applicationId.isAcceptableOrUnknown(
          data['application_id']!,
          _applicationIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_applicationIdMeta);
    }
    if (data.containsKey('cv_version')) {
      context.handle(
        _cvVersionMeta,
        cvVersion.isAcceptableOrUnknown(data['cv_version']!, _cvVersionMeta),
      );
    } else if (isInserting) {
      context.missing(_cvVersionMeta);
    }
    if (data.containsKey('payload_json')) {
      context.handle(
        _payloadJsonMeta,
        payloadJson.isAcceptableOrUnknown(
          data['payload_json']!,
          _payloadJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_payloadJsonMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {insightId};
  @override
  CvInsightsTableData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CvInsightsTableData(
      insightId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}insight_id'],
      )!,
      applicationId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}application_id'],
      )!,
      cvVersion: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}cv_version'],
      )!,
      payloadJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload_json'],
      )!,
    );
  }

  @override
  $CvInsightsTableTable createAlias(String alias) {
    return $CvInsightsTableTable(attachedDatabase, alias);
  }
}

class CvInsightsTableData extends DataClass
    implements Insertable<CvInsightsTableData> {
  final String insightId;
  final String applicationId;
  final int cvVersion;
  final String payloadJson;
  const CvInsightsTableData({
    required this.insightId,
    required this.applicationId,
    required this.cvVersion,
    required this.payloadJson,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['insight_id'] = Variable<String>(insightId);
    map['application_id'] = Variable<String>(applicationId);
    map['cv_version'] = Variable<int>(cvVersion);
    map['payload_json'] = Variable<String>(payloadJson);
    return map;
  }

  CvInsightsTableCompanion toCompanion(bool nullToAbsent) {
    return CvInsightsTableCompanion(
      insightId: Value(insightId),
      applicationId: Value(applicationId),
      cvVersion: Value(cvVersion),
      payloadJson: Value(payloadJson),
    );
  }

  factory CvInsightsTableData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CvInsightsTableData(
      insightId: serializer.fromJson<String>(json['insightId']),
      applicationId: serializer.fromJson<String>(json['applicationId']),
      cvVersion: serializer.fromJson<int>(json['cvVersion']),
      payloadJson: serializer.fromJson<String>(json['payloadJson']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'insightId': serializer.toJson<String>(insightId),
      'applicationId': serializer.toJson<String>(applicationId),
      'cvVersion': serializer.toJson<int>(cvVersion),
      'payloadJson': serializer.toJson<String>(payloadJson),
    };
  }

  CvInsightsTableData copyWith({
    String? insightId,
    String? applicationId,
    int? cvVersion,
    String? payloadJson,
  }) => CvInsightsTableData(
    insightId: insightId ?? this.insightId,
    applicationId: applicationId ?? this.applicationId,
    cvVersion: cvVersion ?? this.cvVersion,
    payloadJson: payloadJson ?? this.payloadJson,
  );
  CvInsightsTableData copyWithCompanion(CvInsightsTableCompanion data) {
    return CvInsightsTableData(
      insightId: data.insightId.present ? data.insightId.value : this.insightId,
      applicationId: data.applicationId.present
          ? data.applicationId.value
          : this.applicationId,
      cvVersion: data.cvVersion.present ? data.cvVersion.value : this.cvVersion,
      payloadJson: data.payloadJson.present
          ? data.payloadJson.value
          : this.payloadJson,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CvInsightsTableData(')
          ..write('insightId: $insightId, ')
          ..write('applicationId: $applicationId, ')
          ..write('cvVersion: $cvVersion, ')
          ..write('payloadJson: $payloadJson')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(insightId, applicationId, cvVersion, payloadJson);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CvInsightsTableData &&
          other.insightId == this.insightId &&
          other.applicationId == this.applicationId &&
          other.cvVersion == this.cvVersion &&
          other.payloadJson == this.payloadJson);
}

class CvInsightsTableCompanion extends UpdateCompanion<CvInsightsTableData> {
  final Value<String> insightId;
  final Value<String> applicationId;
  final Value<int> cvVersion;
  final Value<String> payloadJson;
  final Value<int> rowid;
  const CvInsightsTableCompanion({
    this.insightId = const Value.absent(),
    this.applicationId = const Value.absent(),
    this.cvVersion = const Value.absent(),
    this.payloadJson = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CvInsightsTableCompanion.insert({
    required String insightId,
    required String applicationId,
    required int cvVersion,
    required String payloadJson,
    this.rowid = const Value.absent(),
  }) : insightId = Value(insightId),
       applicationId = Value(applicationId),
       cvVersion = Value(cvVersion),
       payloadJson = Value(payloadJson);
  static Insertable<CvInsightsTableData> custom({
    Expression<String>? insightId,
    Expression<String>? applicationId,
    Expression<int>? cvVersion,
    Expression<String>? payloadJson,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (insightId != null) 'insight_id': insightId,
      if (applicationId != null) 'application_id': applicationId,
      if (cvVersion != null) 'cv_version': cvVersion,
      if (payloadJson != null) 'payload_json': payloadJson,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CvInsightsTableCompanion copyWith({
    Value<String>? insightId,
    Value<String>? applicationId,
    Value<int>? cvVersion,
    Value<String>? payloadJson,
    Value<int>? rowid,
  }) {
    return CvInsightsTableCompanion(
      insightId: insightId ?? this.insightId,
      applicationId: applicationId ?? this.applicationId,
      cvVersion: cvVersion ?? this.cvVersion,
      payloadJson: payloadJson ?? this.payloadJson,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (insightId.present) {
      map['insight_id'] = Variable<String>(insightId.value);
    }
    if (applicationId.present) {
      map['application_id'] = Variable<String>(applicationId.value);
    }
    if (cvVersion.present) {
      map['cv_version'] = Variable<int>(cvVersion.value);
    }
    if (payloadJson.present) {
      map['payload_json'] = Variable<String>(payloadJson.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CvInsightsTableCompanion(')
          ..write('insightId: $insightId, ')
          ..write('applicationId: $applicationId, ')
          ..write('cvVersion: $cvVersion, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $DecisionsTableTable extends DecisionsTable
    with TableInfo<$DecisionsTableTable, DecisionsTableData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DecisionsTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _decisionIdMeta = const VerificationMeta(
    'decisionId',
  );
  @override
  late final GeneratedColumn<String> decisionId = GeneratedColumn<String>(
    'decision_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _applicationIdMeta = const VerificationMeta(
    'applicationId',
  );
  @override
  late final GeneratedColumn<String> applicationId = GeneratedColumn<String>(
    'application_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtUtcMeta = const VerificationMeta(
    'createdAtUtc',
  );
  @override
  late final GeneratedColumn<DateTime> createdAtUtc = GeneratedColumn<DateTime>(
    'created_at_utc',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _payloadJsonMeta = const VerificationMeta(
    'payloadJson',
  );
  @override
  late final GeneratedColumn<String> payloadJson = GeneratedColumn<String>(
    'payload_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    decisionId,
    applicationId,
    createdAtUtc,
    payloadJson,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'decisions_table';
  @override
  VerificationContext validateIntegrity(
    Insertable<DecisionsTableData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('decision_id')) {
      context.handle(
        _decisionIdMeta,
        decisionId.isAcceptableOrUnknown(data['decision_id']!, _decisionIdMeta),
      );
    } else if (isInserting) {
      context.missing(_decisionIdMeta);
    }
    if (data.containsKey('application_id')) {
      context.handle(
        _applicationIdMeta,
        applicationId.isAcceptableOrUnknown(
          data['application_id']!,
          _applicationIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_applicationIdMeta);
    }
    if (data.containsKey('created_at_utc')) {
      context.handle(
        _createdAtUtcMeta,
        createdAtUtc.isAcceptableOrUnknown(
          data['created_at_utc']!,
          _createdAtUtcMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_createdAtUtcMeta);
    }
    if (data.containsKey('payload_json')) {
      context.handle(
        _payloadJsonMeta,
        payloadJson.isAcceptableOrUnknown(
          data['payload_json']!,
          _payloadJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_payloadJsonMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {decisionId};
  @override
  DecisionsTableData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DecisionsTableData(
      decisionId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}decision_id'],
      )!,
      applicationId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}application_id'],
      )!,
      createdAtUtc: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at_utc'],
      )!,
      payloadJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload_json'],
      )!,
    );
  }

  @override
  $DecisionsTableTable createAlias(String alias) {
    return $DecisionsTableTable(attachedDatabase, alias);
  }
}

class DecisionsTableData extends DataClass
    implements Insertable<DecisionsTableData> {
  final String decisionId;
  final String applicationId;
  final DateTime createdAtUtc;
  final String payloadJson;
  const DecisionsTableData({
    required this.decisionId,
    required this.applicationId,
    required this.createdAtUtc,
    required this.payloadJson,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['decision_id'] = Variable<String>(decisionId);
    map['application_id'] = Variable<String>(applicationId);
    map['created_at_utc'] = Variable<DateTime>(createdAtUtc);
    map['payload_json'] = Variable<String>(payloadJson);
    return map;
  }

  DecisionsTableCompanion toCompanion(bool nullToAbsent) {
    return DecisionsTableCompanion(
      decisionId: Value(decisionId),
      applicationId: Value(applicationId),
      createdAtUtc: Value(createdAtUtc),
      payloadJson: Value(payloadJson),
    );
  }

  factory DecisionsTableData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DecisionsTableData(
      decisionId: serializer.fromJson<String>(json['decisionId']),
      applicationId: serializer.fromJson<String>(json['applicationId']),
      createdAtUtc: serializer.fromJson<DateTime>(json['createdAtUtc']),
      payloadJson: serializer.fromJson<String>(json['payloadJson']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'decisionId': serializer.toJson<String>(decisionId),
      'applicationId': serializer.toJson<String>(applicationId),
      'createdAtUtc': serializer.toJson<DateTime>(createdAtUtc),
      'payloadJson': serializer.toJson<String>(payloadJson),
    };
  }

  DecisionsTableData copyWith({
    String? decisionId,
    String? applicationId,
    DateTime? createdAtUtc,
    String? payloadJson,
  }) => DecisionsTableData(
    decisionId: decisionId ?? this.decisionId,
    applicationId: applicationId ?? this.applicationId,
    createdAtUtc: createdAtUtc ?? this.createdAtUtc,
    payloadJson: payloadJson ?? this.payloadJson,
  );
  DecisionsTableData copyWithCompanion(DecisionsTableCompanion data) {
    return DecisionsTableData(
      decisionId: data.decisionId.present
          ? data.decisionId.value
          : this.decisionId,
      applicationId: data.applicationId.present
          ? data.applicationId.value
          : this.applicationId,
      createdAtUtc: data.createdAtUtc.present
          ? data.createdAtUtc.value
          : this.createdAtUtc,
      payloadJson: data.payloadJson.present
          ? data.payloadJson.value
          : this.payloadJson,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DecisionsTableData(')
          ..write('decisionId: $decisionId, ')
          ..write('applicationId: $applicationId, ')
          ..write('createdAtUtc: $createdAtUtc, ')
          ..write('payloadJson: $payloadJson')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(decisionId, applicationId, createdAtUtc, payloadJson);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DecisionsTableData &&
          other.decisionId == this.decisionId &&
          other.applicationId == this.applicationId &&
          other.createdAtUtc == this.createdAtUtc &&
          other.payloadJson == this.payloadJson);
}

class DecisionsTableCompanion extends UpdateCompanion<DecisionsTableData> {
  final Value<String> decisionId;
  final Value<String> applicationId;
  final Value<DateTime> createdAtUtc;
  final Value<String> payloadJson;
  final Value<int> rowid;
  const DecisionsTableCompanion({
    this.decisionId = const Value.absent(),
    this.applicationId = const Value.absent(),
    this.createdAtUtc = const Value.absent(),
    this.payloadJson = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  DecisionsTableCompanion.insert({
    required String decisionId,
    required String applicationId,
    required DateTime createdAtUtc,
    required String payloadJson,
    this.rowid = const Value.absent(),
  }) : decisionId = Value(decisionId),
       applicationId = Value(applicationId),
       createdAtUtc = Value(createdAtUtc),
       payloadJson = Value(payloadJson);
  static Insertable<DecisionsTableData> custom({
    Expression<String>? decisionId,
    Expression<String>? applicationId,
    Expression<DateTime>? createdAtUtc,
    Expression<String>? payloadJson,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (decisionId != null) 'decision_id': decisionId,
      if (applicationId != null) 'application_id': applicationId,
      if (createdAtUtc != null) 'created_at_utc': createdAtUtc,
      if (payloadJson != null) 'payload_json': payloadJson,
      if (rowid != null) 'rowid': rowid,
    });
  }

  DecisionsTableCompanion copyWith({
    Value<String>? decisionId,
    Value<String>? applicationId,
    Value<DateTime>? createdAtUtc,
    Value<String>? payloadJson,
    Value<int>? rowid,
  }) {
    return DecisionsTableCompanion(
      decisionId: decisionId ?? this.decisionId,
      applicationId: applicationId ?? this.applicationId,
      createdAtUtc: createdAtUtc ?? this.createdAtUtc,
      payloadJson: payloadJson ?? this.payloadJson,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (decisionId.present) {
      map['decision_id'] = Variable<String>(decisionId.value);
    }
    if (applicationId.present) {
      map['application_id'] = Variable<String>(applicationId.value);
    }
    if (createdAtUtc.present) {
      map['created_at_utc'] = Variable<DateTime>(createdAtUtc.value);
    }
    if (payloadJson.present) {
      map['payload_json'] = Variable<String>(payloadJson.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DecisionsTableCompanion(')
          ..write('decisionId: $decisionId, ')
          ..write('applicationId: $applicationId, ')
          ..write('createdAtUtc: $createdAtUtc, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $QuestionsTableTable extends QuestionsTable
    with TableInfo<$QuestionsTableTable, QuestionsTableData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $QuestionsTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _questionIdMeta = const VerificationMeta(
    'questionId',
  );
  @override
  late final GeneratedColumn<String> questionId = GeneratedColumn<String>(
    'question_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _categoryMeta = const VerificationMeta(
    'category',
  );
  @override
  late final GeneratedColumn<String> category = GeneratedColumn<String>(
    'category',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _payloadJsonMeta = const VerificationMeta(
    'payloadJson',
  );
  @override
  late final GeneratedColumn<String> payloadJson = GeneratedColumn<String>(
    'payload_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [questionId, category, payloadJson];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'questions_table';
  @override
  VerificationContext validateIntegrity(
    Insertable<QuestionsTableData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('question_id')) {
      context.handle(
        _questionIdMeta,
        questionId.isAcceptableOrUnknown(data['question_id']!, _questionIdMeta),
      );
    } else if (isInserting) {
      context.missing(_questionIdMeta);
    }
    if (data.containsKey('category')) {
      context.handle(
        _categoryMeta,
        category.isAcceptableOrUnknown(data['category']!, _categoryMeta),
      );
    } else if (isInserting) {
      context.missing(_categoryMeta);
    }
    if (data.containsKey('payload_json')) {
      context.handle(
        _payloadJsonMeta,
        payloadJson.isAcceptableOrUnknown(
          data['payload_json']!,
          _payloadJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_payloadJsonMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {questionId};
  @override
  QuestionsTableData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return QuestionsTableData(
      questionId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}question_id'],
      )!,
      category: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}category'],
      )!,
      payloadJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload_json'],
      )!,
    );
  }

  @override
  $QuestionsTableTable createAlias(String alias) {
    return $QuestionsTableTable(attachedDatabase, alias);
  }
}

class QuestionsTableData extends DataClass
    implements Insertable<QuestionsTableData> {
  final String questionId;
  final String category;
  final String payloadJson;
  const QuestionsTableData({
    required this.questionId,
    required this.category,
    required this.payloadJson,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['question_id'] = Variable<String>(questionId);
    map['category'] = Variable<String>(category);
    map['payload_json'] = Variable<String>(payloadJson);
    return map;
  }

  QuestionsTableCompanion toCompanion(bool nullToAbsent) {
    return QuestionsTableCompanion(
      questionId: Value(questionId),
      category: Value(category),
      payloadJson: Value(payloadJson),
    );
  }

  factory QuestionsTableData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return QuestionsTableData(
      questionId: serializer.fromJson<String>(json['questionId']),
      category: serializer.fromJson<String>(json['category']),
      payloadJson: serializer.fromJson<String>(json['payloadJson']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'questionId': serializer.toJson<String>(questionId),
      'category': serializer.toJson<String>(category),
      'payloadJson': serializer.toJson<String>(payloadJson),
    };
  }

  QuestionsTableData copyWith({
    String? questionId,
    String? category,
    String? payloadJson,
  }) => QuestionsTableData(
    questionId: questionId ?? this.questionId,
    category: category ?? this.category,
    payloadJson: payloadJson ?? this.payloadJson,
  );
  QuestionsTableData copyWithCompanion(QuestionsTableCompanion data) {
    return QuestionsTableData(
      questionId: data.questionId.present
          ? data.questionId.value
          : this.questionId,
      category: data.category.present ? data.category.value : this.category,
      payloadJson: data.payloadJson.present
          ? data.payloadJson.value
          : this.payloadJson,
    );
  }

  @override
  String toString() {
    return (StringBuffer('QuestionsTableData(')
          ..write('questionId: $questionId, ')
          ..write('category: $category, ')
          ..write('payloadJson: $payloadJson')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(questionId, category, payloadJson);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is QuestionsTableData &&
          other.questionId == this.questionId &&
          other.category == this.category &&
          other.payloadJson == this.payloadJson);
}

class QuestionsTableCompanion extends UpdateCompanion<QuestionsTableData> {
  final Value<String> questionId;
  final Value<String> category;
  final Value<String> payloadJson;
  final Value<int> rowid;
  const QuestionsTableCompanion({
    this.questionId = const Value.absent(),
    this.category = const Value.absent(),
    this.payloadJson = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  QuestionsTableCompanion.insert({
    required String questionId,
    required String category,
    required String payloadJson,
    this.rowid = const Value.absent(),
  }) : questionId = Value(questionId),
       category = Value(category),
       payloadJson = Value(payloadJson);
  static Insertable<QuestionsTableData> custom({
    Expression<String>? questionId,
    Expression<String>? category,
    Expression<String>? payloadJson,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (questionId != null) 'question_id': questionId,
      if (category != null) 'category': category,
      if (payloadJson != null) 'payload_json': payloadJson,
      if (rowid != null) 'rowid': rowid,
    });
  }

  QuestionsTableCompanion copyWith({
    Value<String>? questionId,
    Value<String>? category,
    Value<String>? payloadJson,
    Value<int>? rowid,
  }) {
    return QuestionsTableCompanion(
      questionId: questionId ?? this.questionId,
      category: category ?? this.category,
      payloadJson: payloadJson ?? this.payloadJson,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (questionId.present) {
      map['question_id'] = Variable<String>(questionId.value);
    }
    if (category.present) {
      map['category'] = Variable<String>(category.value);
    }
    if (payloadJson.present) {
      map['payload_json'] = Variable<String>(payloadJson.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('QuestionsTableCompanion(')
          ..write('questionId: $questionId, ')
          ..write('category: $category, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $AssessmentsTableTable extends AssessmentsTable
    with TableInfo<$AssessmentsTableTable, AssessmentsTableData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AssessmentsTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _assessmentIdMeta = const VerificationMeta(
    'assessmentId',
  );
  @override
  late final GeneratedColumn<String> assessmentId = GeneratedColumn<String>(
    'assessment_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _jobIdMeta = const VerificationMeta('jobId');
  @override
  late final GeneratedColumn<String> jobId = GeneratedColumn<String>(
    'job_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _versionMeta = const VerificationMeta(
    'version',
  );
  @override
  late final GeneratedColumn<int> version = GeneratedColumn<int>(
    'version',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _publishedStateMeta = const VerificationMeta(
    'publishedState',
  );
  @override
  late final GeneratedColumn<String> publishedState = GeneratedColumn<String>(
    'published_state',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _payloadJsonMeta = const VerificationMeta(
    'payloadJson',
  );
  @override
  late final GeneratedColumn<String> payloadJson = GeneratedColumn<String>(
    'payload_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    assessmentId,
    jobId,
    version,
    publishedState,
    payloadJson,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'assessments_table';
  @override
  VerificationContext validateIntegrity(
    Insertable<AssessmentsTableData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('assessment_id')) {
      context.handle(
        _assessmentIdMeta,
        assessmentId.isAcceptableOrUnknown(
          data['assessment_id']!,
          _assessmentIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_assessmentIdMeta);
    }
    if (data.containsKey('job_id')) {
      context.handle(
        _jobIdMeta,
        jobId.isAcceptableOrUnknown(data['job_id']!, _jobIdMeta),
      );
    } else if (isInserting) {
      context.missing(_jobIdMeta);
    }
    if (data.containsKey('version')) {
      context.handle(
        _versionMeta,
        version.isAcceptableOrUnknown(data['version']!, _versionMeta),
      );
    } else if (isInserting) {
      context.missing(_versionMeta);
    }
    if (data.containsKey('published_state')) {
      context.handle(
        _publishedStateMeta,
        publishedState.isAcceptableOrUnknown(
          data['published_state']!,
          _publishedStateMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_publishedStateMeta);
    }
    if (data.containsKey('payload_json')) {
      context.handle(
        _payloadJsonMeta,
        payloadJson.isAcceptableOrUnknown(
          data['payload_json']!,
          _payloadJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_payloadJsonMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {assessmentId};
  @override
  AssessmentsTableData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AssessmentsTableData(
      assessmentId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}assessment_id'],
      )!,
      jobId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}job_id'],
      )!,
      version: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}version'],
      )!,
      publishedState: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}published_state'],
      )!,
      payloadJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload_json'],
      )!,
    );
  }

  @override
  $AssessmentsTableTable createAlias(String alias) {
    return $AssessmentsTableTable(attachedDatabase, alias);
  }
}

class AssessmentsTableData extends DataClass
    implements Insertable<AssessmentsTableData> {
  final String assessmentId;
  final String jobId;
  final int version;
  final String publishedState;
  final String payloadJson;
  const AssessmentsTableData({
    required this.assessmentId,
    required this.jobId,
    required this.version,
    required this.publishedState,
    required this.payloadJson,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['assessment_id'] = Variable<String>(assessmentId);
    map['job_id'] = Variable<String>(jobId);
    map['version'] = Variable<int>(version);
    map['published_state'] = Variable<String>(publishedState);
    map['payload_json'] = Variable<String>(payloadJson);
    return map;
  }

  AssessmentsTableCompanion toCompanion(bool nullToAbsent) {
    return AssessmentsTableCompanion(
      assessmentId: Value(assessmentId),
      jobId: Value(jobId),
      version: Value(version),
      publishedState: Value(publishedState),
      payloadJson: Value(payloadJson),
    );
  }

  factory AssessmentsTableData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AssessmentsTableData(
      assessmentId: serializer.fromJson<String>(json['assessmentId']),
      jobId: serializer.fromJson<String>(json['jobId']),
      version: serializer.fromJson<int>(json['version']),
      publishedState: serializer.fromJson<String>(json['publishedState']),
      payloadJson: serializer.fromJson<String>(json['payloadJson']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'assessmentId': serializer.toJson<String>(assessmentId),
      'jobId': serializer.toJson<String>(jobId),
      'version': serializer.toJson<int>(version),
      'publishedState': serializer.toJson<String>(publishedState),
      'payloadJson': serializer.toJson<String>(payloadJson),
    };
  }

  AssessmentsTableData copyWith({
    String? assessmentId,
    String? jobId,
    int? version,
    String? publishedState,
    String? payloadJson,
  }) => AssessmentsTableData(
    assessmentId: assessmentId ?? this.assessmentId,
    jobId: jobId ?? this.jobId,
    version: version ?? this.version,
    publishedState: publishedState ?? this.publishedState,
    payloadJson: payloadJson ?? this.payloadJson,
  );
  AssessmentsTableData copyWithCompanion(AssessmentsTableCompanion data) {
    return AssessmentsTableData(
      assessmentId: data.assessmentId.present
          ? data.assessmentId.value
          : this.assessmentId,
      jobId: data.jobId.present ? data.jobId.value : this.jobId,
      version: data.version.present ? data.version.value : this.version,
      publishedState: data.publishedState.present
          ? data.publishedState.value
          : this.publishedState,
      payloadJson: data.payloadJson.present
          ? data.payloadJson.value
          : this.payloadJson,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AssessmentsTableData(')
          ..write('assessmentId: $assessmentId, ')
          ..write('jobId: $jobId, ')
          ..write('version: $version, ')
          ..write('publishedState: $publishedState, ')
          ..write('payloadJson: $payloadJson')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(assessmentId, jobId, version, publishedState, payloadJson);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AssessmentsTableData &&
          other.assessmentId == this.assessmentId &&
          other.jobId == this.jobId &&
          other.version == this.version &&
          other.publishedState == this.publishedState &&
          other.payloadJson == this.payloadJson);
}

class AssessmentsTableCompanion extends UpdateCompanion<AssessmentsTableData> {
  final Value<String> assessmentId;
  final Value<String> jobId;
  final Value<int> version;
  final Value<String> publishedState;
  final Value<String> payloadJson;
  final Value<int> rowid;
  const AssessmentsTableCompanion({
    this.assessmentId = const Value.absent(),
    this.jobId = const Value.absent(),
    this.version = const Value.absent(),
    this.publishedState = const Value.absent(),
    this.payloadJson = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  AssessmentsTableCompanion.insert({
    required String assessmentId,
    required String jobId,
    required int version,
    required String publishedState,
    required String payloadJson,
    this.rowid = const Value.absent(),
  }) : assessmentId = Value(assessmentId),
       jobId = Value(jobId),
       version = Value(version),
       publishedState = Value(publishedState),
       payloadJson = Value(payloadJson);
  static Insertable<AssessmentsTableData> custom({
    Expression<String>? assessmentId,
    Expression<String>? jobId,
    Expression<int>? version,
    Expression<String>? publishedState,
    Expression<String>? payloadJson,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (assessmentId != null) 'assessment_id': assessmentId,
      if (jobId != null) 'job_id': jobId,
      if (version != null) 'version': version,
      if (publishedState != null) 'published_state': publishedState,
      if (payloadJson != null) 'payload_json': payloadJson,
      if (rowid != null) 'rowid': rowid,
    });
  }

  AssessmentsTableCompanion copyWith({
    Value<String>? assessmentId,
    Value<String>? jobId,
    Value<int>? version,
    Value<String>? publishedState,
    Value<String>? payloadJson,
    Value<int>? rowid,
  }) {
    return AssessmentsTableCompanion(
      assessmentId: assessmentId ?? this.assessmentId,
      jobId: jobId ?? this.jobId,
      version: version ?? this.version,
      publishedState: publishedState ?? this.publishedState,
      payloadJson: payloadJson ?? this.payloadJson,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (assessmentId.present) {
      map['assessment_id'] = Variable<String>(assessmentId.value);
    }
    if (jobId.present) {
      map['job_id'] = Variable<String>(jobId.value);
    }
    if (version.present) {
      map['version'] = Variable<int>(version.value);
    }
    if (publishedState.present) {
      map['published_state'] = Variable<String>(publishedState.value);
    }
    if (payloadJson.present) {
      map['payload_json'] = Variable<String>(payloadJson.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AssessmentsTableCompanion(')
          ..write('assessmentId: $assessmentId, ')
          ..write('jobId: $jobId, ')
          ..write('version: $version, ')
          ..write('publishedState: $publishedState, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $AssessmentSnapshotsTableTable extends AssessmentSnapshotsTable
    with
        TableInfo<
          $AssessmentSnapshotsTableTable,
          AssessmentSnapshotsTableData
        > {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AssessmentSnapshotsTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _assessmentIdMeta = const VerificationMeta(
    'assessmentId',
  );
  @override
  late final GeneratedColumn<String> assessmentId = GeneratedColumn<String>(
    'assessment_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _versionMeta = const VerificationMeta(
    'version',
  );
  @override
  late final GeneratedColumn<int> version = GeneratedColumn<int>(
    'version',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _assessmentJsonMeta = const VerificationMeta(
    'assessmentJson',
  );
  @override
  late final GeneratedColumn<String> assessmentJson = GeneratedColumn<String>(
    'assessment_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _questionsJsonMeta = const VerificationMeta(
    'questionsJson',
  );
  @override
  late final GeneratedColumn<String> questionsJson = GeneratedColumn<String>(
    'questions_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    assessmentId,
    version,
    assessmentJson,
    questionsJson,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'assessment_snapshots_table';
  @override
  VerificationContext validateIntegrity(
    Insertable<AssessmentSnapshotsTableData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('assessment_id')) {
      context.handle(
        _assessmentIdMeta,
        assessmentId.isAcceptableOrUnknown(
          data['assessment_id']!,
          _assessmentIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_assessmentIdMeta);
    }
    if (data.containsKey('version')) {
      context.handle(
        _versionMeta,
        version.isAcceptableOrUnknown(data['version']!, _versionMeta),
      );
    } else if (isInserting) {
      context.missing(_versionMeta);
    }
    if (data.containsKey('assessment_json')) {
      context.handle(
        _assessmentJsonMeta,
        assessmentJson.isAcceptableOrUnknown(
          data['assessment_json']!,
          _assessmentJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_assessmentJsonMeta);
    }
    if (data.containsKey('questions_json')) {
      context.handle(
        _questionsJsonMeta,
        questionsJson.isAcceptableOrUnknown(
          data['questions_json']!,
          _questionsJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_questionsJsonMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {assessmentId, version};
  @override
  AssessmentSnapshotsTableData map(
    Map<String, dynamic> data, {
    String? tablePrefix,
  }) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AssessmentSnapshotsTableData(
      assessmentId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}assessment_id'],
      )!,
      version: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}version'],
      )!,
      assessmentJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}assessment_json'],
      )!,
      questionsJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}questions_json'],
      )!,
    );
  }

  @override
  $AssessmentSnapshotsTableTable createAlias(String alias) {
    return $AssessmentSnapshotsTableTable(attachedDatabase, alias);
  }
}

class AssessmentSnapshotsTableData extends DataClass
    implements Insertable<AssessmentSnapshotsTableData> {
  final String assessmentId;
  final int version;
  final String assessmentJson;
  final String questionsJson;
  const AssessmentSnapshotsTableData({
    required this.assessmentId,
    required this.version,
    required this.assessmentJson,
    required this.questionsJson,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['assessment_id'] = Variable<String>(assessmentId);
    map['version'] = Variable<int>(version);
    map['assessment_json'] = Variable<String>(assessmentJson);
    map['questions_json'] = Variable<String>(questionsJson);
    return map;
  }

  AssessmentSnapshotsTableCompanion toCompanion(bool nullToAbsent) {
    return AssessmentSnapshotsTableCompanion(
      assessmentId: Value(assessmentId),
      version: Value(version),
      assessmentJson: Value(assessmentJson),
      questionsJson: Value(questionsJson),
    );
  }

  factory AssessmentSnapshotsTableData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AssessmentSnapshotsTableData(
      assessmentId: serializer.fromJson<String>(json['assessmentId']),
      version: serializer.fromJson<int>(json['version']),
      assessmentJson: serializer.fromJson<String>(json['assessmentJson']),
      questionsJson: serializer.fromJson<String>(json['questionsJson']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'assessmentId': serializer.toJson<String>(assessmentId),
      'version': serializer.toJson<int>(version),
      'assessmentJson': serializer.toJson<String>(assessmentJson),
      'questionsJson': serializer.toJson<String>(questionsJson),
    };
  }

  AssessmentSnapshotsTableData copyWith({
    String? assessmentId,
    int? version,
    String? assessmentJson,
    String? questionsJson,
  }) => AssessmentSnapshotsTableData(
    assessmentId: assessmentId ?? this.assessmentId,
    version: version ?? this.version,
    assessmentJson: assessmentJson ?? this.assessmentJson,
    questionsJson: questionsJson ?? this.questionsJson,
  );
  AssessmentSnapshotsTableData copyWithCompanion(
    AssessmentSnapshotsTableCompanion data,
  ) {
    return AssessmentSnapshotsTableData(
      assessmentId: data.assessmentId.present
          ? data.assessmentId.value
          : this.assessmentId,
      version: data.version.present ? data.version.value : this.version,
      assessmentJson: data.assessmentJson.present
          ? data.assessmentJson.value
          : this.assessmentJson,
      questionsJson: data.questionsJson.present
          ? data.questionsJson.value
          : this.questionsJson,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AssessmentSnapshotsTableData(')
          ..write('assessmentId: $assessmentId, ')
          ..write('version: $version, ')
          ..write('assessmentJson: $assessmentJson, ')
          ..write('questionsJson: $questionsJson')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(assessmentId, version, assessmentJson, questionsJson);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AssessmentSnapshotsTableData &&
          other.assessmentId == this.assessmentId &&
          other.version == this.version &&
          other.assessmentJson == this.assessmentJson &&
          other.questionsJson == this.questionsJson);
}

class AssessmentSnapshotsTableCompanion
    extends UpdateCompanion<AssessmentSnapshotsTableData> {
  final Value<String> assessmentId;
  final Value<int> version;
  final Value<String> assessmentJson;
  final Value<String> questionsJson;
  final Value<int> rowid;
  const AssessmentSnapshotsTableCompanion({
    this.assessmentId = const Value.absent(),
    this.version = const Value.absent(),
    this.assessmentJson = const Value.absent(),
    this.questionsJson = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  AssessmentSnapshotsTableCompanion.insert({
    required String assessmentId,
    required int version,
    required String assessmentJson,
    required String questionsJson,
    this.rowid = const Value.absent(),
  }) : assessmentId = Value(assessmentId),
       version = Value(version),
       assessmentJson = Value(assessmentJson),
       questionsJson = Value(questionsJson);
  static Insertable<AssessmentSnapshotsTableData> custom({
    Expression<String>? assessmentId,
    Expression<int>? version,
    Expression<String>? assessmentJson,
    Expression<String>? questionsJson,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (assessmentId != null) 'assessment_id': assessmentId,
      if (version != null) 'version': version,
      if (assessmentJson != null) 'assessment_json': assessmentJson,
      if (questionsJson != null) 'questions_json': questionsJson,
      if (rowid != null) 'rowid': rowid,
    });
  }

  AssessmentSnapshotsTableCompanion copyWith({
    Value<String>? assessmentId,
    Value<int>? version,
    Value<String>? assessmentJson,
    Value<String>? questionsJson,
    Value<int>? rowid,
  }) {
    return AssessmentSnapshotsTableCompanion(
      assessmentId: assessmentId ?? this.assessmentId,
      version: version ?? this.version,
      assessmentJson: assessmentJson ?? this.assessmentJson,
      questionsJson: questionsJson ?? this.questionsJson,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (assessmentId.present) {
      map['assessment_id'] = Variable<String>(assessmentId.value);
    }
    if (version.present) {
      map['version'] = Variable<int>(version.value);
    }
    if (assessmentJson.present) {
      map['assessment_json'] = Variable<String>(assessmentJson.value);
    }
    if (questionsJson.present) {
      map['questions_json'] = Variable<String>(questionsJson.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AssessmentSnapshotsTableCompanion(')
          ..write('assessmentId: $assessmentId, ')
          ..write('version: $version, ')
          ..write('assessmentJson: $assessmentJson, ')
          ..write('questionsJson: $questionsJson, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $MonitoringPoliciesTableTable extends MonitoringPoliciesTable
    with TableInfo<$MonitoringPoliciesTableTable, MonitoringPoliciesTableData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MonitoringPoliciesTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _policyIdMeta = const VerificationMeta(
    'policyId',
  );
  @override
  late final GeneratedColumn<String> policyId = GeneratedColumn<String>(
    'policy_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _versionMeta = const VerificationMeta(
    'version',
  );
  @override
  late final GeneratedColumn<int> version = GeneratedColumn<int>(
    'version',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _payloadJsonMeta = const VerificationMeta(
    'payloadJson',
  );
  @override
  late final GeneratedColumn<String> payloadJson = GeneratedColumn<String>(
    'payload_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [policyId, version, payloadJson];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'monitoring_policies_table';
  @override
  VerificationContext validateIntegrity(
    Insertable<MonitoringPoliciesTableData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('policy_id')) {
      context.handle(
        _policyIdMeta,
        policyId.isAcceptableOrUnknown(data['policy_id']!, _policyIdMeta),
      );
    } else if (isInserting) {
      context.missing(_policyIdMeta);
    }
    if (data.containsKey('version')) {
      context.handle(
        _versionMeta,
        version.isAcceptableOrUnknown(data['version']!, _versionMeta),
      );
    } else if (isInserting) {
      context.missing(_versionMeta);
    }
    if (data.containsKey('payload_json')) {
      context.handle(
        _payloadJsonMeta,
        payloadJson.isAcceptableOrUnknown(
          data['payload_json']!,
          _payloadJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_payloadJsonMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {policyId};
  @override
  MonitoringPoliciesTableData map(
    Map<String, dynamic> data, {
    String? tablePrefix,
  }) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return MonitoringPoliciesTableData(
      policyId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}policy_id'],
      )!,
      version: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}version'],
      )!,
      payloadJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload_json'],
      )!,
    );
  }

  @override
  $MonitoringPoliciesTableTable createAlias(String alias) {
    return $MonitoringPoliciesTableTable(attachedDatabase, alias);
  }
}

class MonitoringPoliciesTableData extends DataClass
    implements Insertable<MonitoringPoliciesTableData> {
  final String policyId;
  final int version;
  final String payloadJson;
  const MonitoringPoliciesTableData({
    required this.policyId,
    required this.version,
    required this.payloadJson,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['policy_id'] = Variable<String>(policyId);
    map['version'] = Variable<int>(version);
    map['payload_json'] = Variable<String>(payloadJson);
    return map;
  }

  MonitoringPoliciesTableCompanion toCompanion(bool nullToAbsent) {
    return MonitoringPoliciesTableCompanion(
      policyId: Value(policyId),
      version: Value(version),
      payloadJson: Value(payloadJson),
    );
  }

  factory MonitoringPoliciesTableData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return MonitoringPoliciesTableData(
      policyId: serializer.fromJson<String>(json['policyId']),
      version: serializer.fromJson<int>(json['version']),
      payloadJson: serializer.fromJson<String>(json['payloadJson']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'policyId': serializer.toJson<String>(policyId),
      'version': serializer.toJson<int>(version),
      'payloadJson': serializer.toJson<String>(payloadJson),
    };
  }

  MonitoringPoliciesTableData copyWith({
    String? policyId,
    int? version,
    String? payloadJson,
  }) => MonitoringPoliciesTableData(
    policyId: policyId ?? this.policyId,
    version: version ?? this.version,
    payloadJson: payloadJson ?? this.payloadJson,
  );
  MonitoringPoliciesTableData copyWithCompanion(
    MonitoringPoliciesTableCompanion data,
  ) {
    return MonitoringPoliciesTableData(
      policyId: data.policyId.present ? data.policyId.value : this.policyId,
      version: data.version.present ? data.version.value : this.version,
      payloadJson: data.payloadJson.present
          ? data.payloadJson.value
          : this.payloadJson,
    );
  }

  @override
  String toString() {
    return (StringBuffer('MonitoringPoliciesTableData(')
          ..write('policyId: $policyId, ')
          ..write('version: $version, ')
          ..write('payloadJson: $payloadJson')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(policyId, version, payloadJson);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is MonitoringPoliciesTableData &&
          other.policyId == this.policyId &&
          other.version == this.version &&
          other.payloadJson == this.payloadJson);
}

class MonitoringPoliciesTableCompanion
    extends UpdateCompanion<MonitoringPoliciesTableData> {
  final Value<String> policyId;
  final Value<int> version;
  final Value<String> payloadJson;
  final Value<int> rowid;
  const MonitoringPoliciesTableCompanion({
    this.policyId = const Value.absent(),
    this.version = const Value.absent(),
    this.payloadJson = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  MonitoringPoliciesTableCompanion.insert({
    required String policyId,
    required int version,
    required String payloadJson,
    this.rowid = const Value.absent(),
  }) : policyId = Value(policyId),
       version = Value(version),
       payloadJson = Value(payloadJson);
  static Insertable<MonitoringPoliciesTableData> custom({
    Expression<String>? policyId,
    Expression<int>? version,
    Expression<String>? payloadJson,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (policyId != null) 'policy_id': policyId,
      if (version != null) 'version': version,
      if (payloadJson != null) 'payload_json': payloadJson,
      if (rowid != null) 'rowid': rowid,
    });
  }

  MonitoringPoliciesTableCompanion copyWith({
    Value<String>? policyId,
    Value<int>? version,
    Value<String>? payloadJson,
    Value<int>? rowid,
  }) {
    return MonitoringPoliciesTableCompanion(
      policyId: policyId ?? this.policyId,
      version: version ?? this.version,
      payloadJson: payloadJson ?? this.payloadJson,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (policyId.present) {
      map['policy_id'] = Variable<String>(policyId.value);
    }
    if (version.present) {
      map['version'] = Variable<int>(version.value);
    }
    if (payloadJson.present) {
      map['payload_json'] = Variable<String>(payloadJson.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MonitoringPoliciesTableCompanion(')
          ..write('policyId: $policyId, ')
          ..write('version: $version, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $InvitationsTableTable extends InvitationsTable
    with TableInfo<$InvitationsTableTable, InvitationsTableData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $InvitationsTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _invitationIdMeta = const VerificationMeta(
    'invitationId',
  );
  @override
  late final GeneratedColumn<String> invitationId = GeneratedColumn<String>(
    'invitation_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _applicationIdMeta = const VerificationMeta(
    'applicationId',
  );
  @override
  late final GeneratedColumn<String> applicationId = GeneratedColumn<String>(
    'application_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _candidateIdMeta = const VerificationMeta(
    'candidateId',
  );
  @override
  late final GeneratedColumn<String> candidateId = GeneratedColumn<String>(
    'candidate_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _assessmentIdMeta = const VerificationMeta(
    'assessmentId',
  );
  @override
  late final GeneratedColumn<String> assessmentId = GeneratedColumn<String>(
    'assessment_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _assessmentVersionMeta = const VerificationMeta(
    'assessmentVersion',
  );
  @override
  late final GeneratedColumn<int> assessmentVersion = GeneratedColumn<int>(
    'assessment_version',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _payloadJsonMeta = const VerificationMeta(
    'payloadJson',
  );
  @override
  late final GeneratedColumn<String> payloadJson = GeneratedColumn<String>(
    'payload_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    invitationId,
    applicationId,
    candidateId,
    assessmentId,
    assessmentVersion,
    status,
    payloadJson,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'invitations_table';
  @override
  VerificationContext validateIntegrity(
    Insertable<InvitationsTableData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('invitation_id')) {
      context.handle(
        _invitationIdMeta,
        invitationId.isAcceptableOrUnknown(
          data['invitation_id']!,
          _invitationIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_invitationIdMeta);
    }
    if (data.containsKey('application_id')) {
      context.handle(
        _applicationIdMeta,
        applicationId.isAcceptableOrUnknown(
          data['application_id']!,
          _applicationIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_applicationIdMeta);
    }
    if (data.containsKey('candidate_id')) {
      context.handle(
        _candidateIdMeta,
        candidateId.isAcceptableOrUnknown(
          data['candidate_id']!,
          _candidateIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_candidateIdMeta);
    }
    if (data.containsKey('assessment_id')) {
      context.handle(
        _assessmentIdMeta,
        assessmentId.isAcceptableOrUnknown(
          data['assessment_id']!,
          _assessmentIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_assessmentIdMeta);
    }
    if (data.containsKey('assessment_version')) {
      context.handle(
        _assessmentVersionMeta,
        assessmentVersion.isAcceptableOrUnknown(
          data['assessment_version']!,
          _assessmentVersionMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_assessmentVersionMeta);
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    } else if (isInserting) {
      context.missing(_statusMeta);
    }
    if (data.containsKey('payload_json')) {
      context.handle(
        _payloadJsonMeta,
        payloadJson.isAcceptableOrUnknown(
          data['payload_json']!,
          _payloadJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_payloadJsonMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {invitationId};
  @override
  InvitationsTableData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return InvitationsTableData(
      invitationId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}invitation_id'],
      )!,
      applicationId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}application_id'],
      )!,
      candidateId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}candidate_id'],
      )!,
      assessmentId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}assessment_id'],
      )!,
      assessmentVersion: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}assessment_version'],
      )!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      payloadJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload_json'],
      )!,
    );
  }

  @override
  $InvitationsTableTable createAlias(String alias) {
    return $InvitationsTableTable(attachedDatabase, alias);
  }
}

class InvitationsTableData extends DataClass
    implements Insertable<InvitationsTableData> {
  final String invitationId;
  final String applicationId;
  final String candidateId;
  final String assessmentId;
  final int assessmentVersion;
  final String status;
  final String payloadJson;
  const InvitationsTableData({
    required this.invitationId,
    required this.applicationId,
    required this.candidateId,
    required this.assessmentId,
    required this.assessmentVersion,
    required this.status,
    required this.payloadJson,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['invitation_id'] = Variable<String>(invitationId);
    map['application_id'] = Variable<String>(applicationId);
    map['candidate_id'] = Variable<String>(candidateId);
    map['assessment_id'] = Variable<String>(assessmentId);
    map['assessment_version'] = Variable<int>(assessmentVersion);
    map['status'] = Variable<String>(status);
    map['payload_json'] = Variable<String>(payloadJson);
    return map;
  }

  InvitationsTableCompanion toCompanion(bool nullToAbsent) {
    return InvitationsTableCompanion(
      invitationId: Value(invitationId),
      applicationId: Value(applicationId),
      candidateId: Value(candidateId),
      assessmentId: Value(assessmentId),
      assessmentVersion: Value(assessmentVersion),
      status: Value(status),
      payloadJson: Value(payloadJson),
    );
  }

  factory InvitationsTableData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return InvitationsTableData(
      invitationId: serializer.fromJson<String>(json['invitationId']),
      applicationId: serializer.fromJson<String>(json['applicationId']),
      candidateId: serializer.fromJson<String>(json['candidateId']),
      assessmentId: serializer.fromJson<String>(json['assessmentId']),
      assessmentVersion: serializer.fromJson<int>(json['assessmentVersion']),
      status: serializer.fromJson<String>(json['status']),
      payloadJson: serializer.fromJson<String>(json['payloadJson']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'invitationId': serializer.toJson<String>(invitationId),
      'applicationId': serializer.toJson<String>(applicationId),
      'candidateId': serializer.toJson<String>(candidateId),
      'assessmentId': serializer.toJson<String>(assessmentId),
      'assessmentVersion': serializer.toJson<int>(assessmentVersion),
      'status': serializer.toJson<String>(status),
      'payloadJson': serializer.toJson<String>(payloadJson),
    };
  }

  InvitationsTableData copyWith({
    String? invitationId,
    String? applicationId,
    String? candidateId,
    String? assessmentId,
    int? assessmentVersion,
    String? status,
    String? payloadJson,
  }) => InvitationsTableData(
    invitationId: invitationId ?? this.invitationId,
    applicationId: applicationId ?? this.applicationId,
    candidateId: candidateId ?? this.candidateId,
    assessmentId: assessmentId ?? this.assessmentId,
    assessmentVersion: assessmentVersion ?? this.assessmentVersion,
    status: status ?? this.status,
    payloadJson: payloadJson ?? this.payloadJson,
  );
  InvitationsTableData copyWithCompanion(InvitationsTableCompanion data) {
    return InvitationsTableData(
      invitationId: data.invitationId.present
          ? data.invitationId.value
          : this.invitationId,
      applicationId: data.applicationId.present
          ? data.applicationId.value
          : this.applicationId,
      candidateId: data.candidateId.present
          ? data.candidateId.value
          : this.candidateId,
      assessmentId: data.assessmentId.present
          ? data.assessmentId.value
          : this.assessmentId,
      assessmentVersion: data.assessmentVersion.present
          ? data.assessmentVersion.value
          : this.assessmentVersion,
      status: data.status.present ? data.status.value : this.status,
      payloadJson: data.payloadJson.present
          ? data.payloadJson.value
          : this.payloadJson,
    );
  }

  @override
  String toString() {
    return (StringBuffer('InvitationsTableData(')
          ..write('invitationId: $invitationId, ')
          ..write('applicationId: $applicationId, ')
          ..write('candidateId: $candidateId, ')
          ..write('assessmentId: $assessmentId, ')
          ..write('assessmentVersion: $assessmentVersion, ')
          ..write('status: $status, ')
          ..write('payloadJson: $payloadJson')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    invitationId,
    applicationId,
    candidateId,
    assessmentId,
    assessmentVersion,
    status,
    payloadJson,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is InvitationsTableData &&
          other.invitationId == this.invitationId &&
          other.applicationId == this.applicationId &&
          other.candidateId == this.candidateId &&
          other.assessmentId == this.assessmentId &&
          other.assessmentVersion == this.assessmentVersion &&
          other.status == this.status &&
          other.payloadJson == this.payloadJson);
}

class InvitationsTableCompanion extends UpdateCompanion<InvitationsTableData> {
  final Value<String> invitationId;
  final Value<String> applicationId;
  final Value<String> candidateId;
  final Value<String> assessmentId;
  final Value<int> assessmentVersion;
  final Value<String> status;
  final Value<String> payloadJson;
  final Value<int> rowid;
  const InvitationsTableCompanion({
    this.invitationId = const Value.absent(),
    this.applicationId = const Value.absent(),
    this.candidateId = const Value.absent(),
    this.assessmentId = const Value.absent(),
    this.assessmentVersion = const Value.absent(),
    this.status = const Value.absent(),
    this.payloadJson = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  InvitationsTableCompanion.insert({
    required String invitationId,
    required String applicationId,
    required String candidateId,
    required String assessmentId,
    required int assessmentVersion,
    required String status,
    required String payloadJson,
    this.rowid = const Value.absent(),
  }) : invitationId = Value(invitationId),
       applicationId = Value(applicationId),
       candidateId = Value(candidateId),
       assessmentId = Value(assessmentId),
       assessmentVersion = Value(assessmentVersion),
       status = Value(status),
       payloadJson = Value(payloadJson);
  static Insertable<InvitationsTableData> custom({
    Expression<String>? invitationId,
    Expression<String>? applicationId,
    Expression<String>? candidateId,
    Expression<String>? assessmentId,
    Expression<int>? assessmentVersion,
    Expression<String>? status,
    Expression<String>? payloadJson,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (invitationId != null) 'invitation_id': invitationId,
      if (applicationId != null) 'application_id': applicationId,
      if (candidateId != null) 'candidate_id': candidateId,
      if (assessmentId != null) 'assessment_id': assessmentId,
      if (assessmentVersion != null) 'assessment_version': assessmentVersion,
      if (status != null) 'status': status,
      if (payloadJson != null) 'payload_json': payloadJson,
      if (rowid != null) 'rowid': rowid,
    });
  }

  InvitationsTableCompanion copyWith({
    Value<String>? invitationId,
    Value<String>? applicationId,
    Value<String>? candidateId,
    Value<String>? assessmentId,
    Value<int>? assessmentVersion,
    Value<String>? status,
    Value<String>? payloadJson,
    Value<int>? rowid,
  }) {
    return InvitationsTableCompanion(
      invitationId: invitationId ?? this.invitationId,
      applicationId: applicationId ?? this.applicationId,
      candidateId: candidateId ?? this.candidateId,
      assessmentId: assessmentId ?? this.assessmentId,
      assessmentVersion: assessmentVersion ?? this.assessmentVersion,
      status: status ?? this.status,
      payloadJson: payloadJson ?? this.payloadJson,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (invitationId.present) {
      map['invitation_id'] = Variable<String>(invitationId.value);
    }
    if (applicationId.present) {
      map['application_id'] = Variable<String>(applicationId.value);
    }
    if (candidateId.present) {
      map['candidate_id'] = Variable<String>(candidateId.value);
    }
    if (assessmentId.present) {
      map['assessment_id'] = Variable<String>(assessmentId.value);
    }
    if (assessmentVersion.present) {
      map['assessment_version'] = Variable<int>(assessmentVersion.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (payloadJson.present) {
      map['payload_json'] = Variable<String>(payloadJson.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('InvitationsTableCompanion(')
          ..write('invitationId: $invitationId, ')
          ..write('applicationId: $applicationId, ')
          ..write('candidateId: $candidateId, ')
          ..write('assessmentId: $assessmentId, ')
          ..write('assessmentVersion: $assessmentVersion, ')
          ..write('status: $status, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $AttemptsTableTable extends AttemptsTable
    with TableInfo<$AttemptsTableTable, AttemptsTableData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AttemptsTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _attemptIdMeta = const VerificationMeta(
    'attemptId',
  );
  @override
  late final GeneratedColumn<String> attemptId = GeneratedColumn<String>(
    'attempt_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _invitationIdMeta = const VerificationMeta(
    'invitationId',
  );
  @override
  late final GeneratedColumn<String> invitationId = GeneratedColumn<String>(
    'invitation_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _candidateIdMeta = const VerificationMeta(
    'candidateId',
  );
  @override
  late final GeneratedColumn<String> candidateId = GeneratedColumn<String>(
    'candidate_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _assessmentIdMeta = const VerificationMeta(
    'assessmentId',
  );
  @override
  late final GeneratedColumn<String> assessmentId = GeneratedColumn<String>(
    'assessment_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _assessmentVersionMeta = const VerificationMeta(
    'assessmentVersion',
  );
  @override
  late final GeneratedColumn<int> assessmentVersion = GeneratedColumn<int>(
    'assessment_version',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _stateMeta = const VerificationMeta('state');
  @override
  late final GeneratedColumn<String> state = GeneratedColumn<String>(
    'state',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _revisionMeta = const VerificationMeta(
    'revision',
  );
  @override
  late final GeneratedColumn<int> revision = GeneratedColumn<int>(
    'revision',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _payloadJsonMeta = const VerificationMeta(
    'payloadJson',
  );
  @override
  late final GeneratedColumn<String> payloadJson = GeneratedColumn<String>(
    'payload_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _pinnedQuestionsJsonMeta =
      const VerificationMeta('pinnedQuestionsJson');
  @override
  late final GeneratedColumn<String> pinnedQuestionsJson =
      GeneratedColumn<String>(
        'pinned_questions_json',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      );
  static const VerificationMeta _acceptedAnswersJsonMeta =
      const VerificationMeta('acceptedAnswersJson');
  @override
  late final GeneratedColumn<String> acceptedAnswersJson =
      GeneratedColumn<String>(
        'accepted_answers_json',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      );
  @override
  List<GeneratedColumn> get $columns => [
    attemptId,
    invitationId,
    candidateId,
    assessmentId,
    assessmentVersion,
    state,
    revision,
    payloadJson,
    pinnedQuestionsJson,
    acceptedAnswersJson,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'attempts_table';
  @override
  VerificationContext validateIntegrity(
    Insertable<AttemptsTableData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('attempt_id')) {
      context.handle(
        _attemptIdMeta,
        attemptId.isAcceptableOrUnknown(data['attempt_id']!, _attemptIdMeta),
      );
    } else if (isInserting) {
      context.missing(_attemptIdMeta);
    }
    if (data.containsKey('invitation_id')) {
      context.handle(
        _invitationIdMeta,
        invitationId.isAcceptableOrUnknown(
          data['invitation_id']!,
          _invitationIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_invitationIdMeta);
    }
    if (data.containsKey('candidate_id')) {
      context.handle(
        _candidateIdMeta,
        candidateId.isAcceptableOrUnknown(
          data['candidate_id']!,
          _candidateIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_candidateIdMeta);
    }
    if (data.containsKey('assessment_id')) {
      context.handle(
        _assessmentIdMeta,
        assessmentId.isAcceptableOrUnknown(
          data['assessment_id']!,
          _assessmentIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_assessmentIdMeta);
    }
    if (data.containsKey('assessment_version')) {
      context.handle(
        _assessmentVersionMeta,
        assessmentVersion.isAcceptableOrUnknown(
          data['assessment_version']!,
          _assessmentVersionMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_assessmentVersionMeta);
    }
    if (data.containsKey('state')) {
      context.handle(
        _stateMeta,
        state.isAcceptableOrUnknown(data['state']!, _stateMeta),
      );
    } else if (isInserting) {
      context.missing(_stateMeta);
    }
    if (data.containsKey('revision')) {
      context.handle(
        _revisionMeta,
        revision.isAcceptableOrUnknown(data['revision']!, _revisionMeta),
      );
    } else if (isInserting) {
      context.missing(_revisionMeta);
    }
    if (data.containsKey('payload_json')) {
      context.handle(
        _payloadJsonMeta,
        payloadJson.isAcceptableOrUnknown(
          data['payload_json']!,
          _payloadJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_payloadJsonMeta);
    }
    if (data.containsKey('pinned_questions_json')) {
      context.handle(
        _pinnedQuestionsJsonMeta,
        pinnedQuestionsJson.isAcceptableOrUnknown(
          data['pinned_questions_json']!,
          _pinnedQuestionsJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_pinnedQuestionsJsonMeta);
    }
    if (data.containsKey('accepted_answers_json')) {
      context.handle(
        _acceptedAnswersJsonMeta,
        acceptedAnswersJson.isAcceptableOrUnknown(
          data['accepted_answers_json']!,
          _acceptedAnswersJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_acceptedAnswersJsonMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {attemptId};
  @override
  AttemptsTableData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AttemptsTableData(
      attemptId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}attempt_id'],
      )!,
      invitationId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}invitation_id'],
      )!,
      candidateId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}candidate_id'],
      )!,
      assessmentId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}assessment_id'],
      )!,
      assessmentVersion: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}assessment_version'],
      )!,
      state: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}state'],
      )!,
      revision: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}revision'],
      )!,
      payloadJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload_json'],
      )!,
      pinnedQuestionsJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}pinned_questions_json'],
      )!,
      acceptedAnswersJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}accepted_answers_json'],
      )!,
    );
  }

  @override
  $AttemptsTableTable createAlias(String alias) {
    return $AttemptsTableTable(attachedDatabase, alias);
  }
}

class AttemptsTableData extends DataClass
    implements Insertable<AttemptsTableData> {
  final String attemptId;
  final String invitationId;
  final String candidateId;
  final String assessmentId;
  final int assessmentVersion;
  final String state;
  final int revision;
  final String payloadJson;
  final String pinnedQuestionsJson;
  final String acceptedAnswersJson;
  const AttemptsTableData({
    required this.attemptId,
    required this.invitationId,
    required this.candidateId,
    required this.assessmentId,
    required this.assessmentVersion,
    required this.state,
    required this.revision,
    required this.payloadJson,
    required this.pinnedQuestionsJson,
    required this.acceptedAnswersJson,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['attempt_id'] = Variable<String>(attemptId);
    map['invitation_id'] = Variable<String>(invitationId);
    map['candidate_id'] = Variable<String>(candidateId);
    map['assessment_id'] = Variable<String>(assessmentId);
    map['assessment_version'] = Variable<int>(assessmentVersion);
    map['state'] = Variable<String>(state);
    map['revision'] = Variable<int>(revision);
    map['payload_json'] = Variable<String>(payloadJson);
    map['pinned_questions_json'] = Variable<String>(pinnedQuestionsJson);
    map['accepted_answers_json'] = Variable<String>(acceptedAnswersJson);
    return map;
  }

  AttemptsTableCompanion toCompanion(bool nullToAbsent) {
    return AttemptsTableCompanion(
      attemptId: Value(attemptId),
      invitationId: Value(invitationId),
      candidateId: Value(candidateId),
      assessmentId: Value(assessmentId),
      assessmentVersion: Value(assessmentVersion),
      state: Value(state),
      revision: Value(revision),
      payloadJson: Value(payloadJson),
      pinnedQuestionsJson: Value(pinnedQuestionsJson),
      acceptedAnswersJson: Value(acceptedAnswersJson),
    );
  }

  factory AttemptsTableData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AttemptsTableData(
      attemptId: serializer.fromJson<String>(json['attemptId']),
      invitationId: serializer.fromJson<String>(json['invitationId']),
      candidateId: serializer.fromJson<String>(json['candidateId']),
      assessmentId: serializer.fromJson<String>(json['assessmentId']),
      assessmentVersion: serializer.fromJson<int>(json['assessmentVersion']),
      state: serializer.fromJson<String>(json['state']),
      revision: serializer.fromJson<int>(json['revision']),
      payloadJson: serializer.fromJson<String>(json['payloadJson']),
      pinnedQuestionsJson: serializer.fromJson<String>(
        json['pinnedQuestionsJson'],
      ),
      acceptedAnswersJson: serializer.fromJson<String>(
        json['acceptedAnswersJson'],
      ),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'attemptId': serializer.toJson<String>(attemptId),
      'invitationId': serializer.toJson<String>(invitationId),
      'candidateId': serializer.toJson<String>(candidateId),
      'assessmentId': serializer.toJson<String>(assessmentId),
      'assessmentVersion': serializer.toJson<int>(assessmentVersion),
      'state': serializer.toJson<String>(state),
      'revision': serializer.toJson<int>(revision),
      'payloadJson': serializer.toJson<String>(payloadJson),
      'pinnedQuestionsJson': serializer.toJson<String>(pinnedQuestionsJson),
      'acceptedAnswersJson': serializer.toJson<String>(acceptedAnswersJson),
    };
  }

  AttemptsTableData copyWith({
    String? attemptId,
    String? invitationId,
    String? candidateId,
    String? assessmentId,
    int? assessmentVersion,
    String? state,
    int? revision,
    String? payloadJson,
    String? pinnedQuestionsJson,
    String? acceptedAnswersJson,
  }) => AttemptsTableData(
    attemptId: attemptId ?? this.attemptId,
    invitationId: invitationId ?? this.invitationId,
    candidateId: candidateId ?? this.candidateId,
    assessmentId: assessmentId ?? this.assessmentId,
    assessmentVersion: assessmentVersion ?? this.assessmentVersion,
    state: state ?? this.state,
    revision: revision ?? this.revision,
    payloadJson: payloadJson ?? this.payloadJson,
    pinnedQuestionsJson: pinnedQuestionsJson ?? this.pinnedQuestionsJson,
    acceptedAnswersJson: acceptedAnswersJson ?? this.acceptedAnswersJson,
  );
  AttemptsTableData copyWithCompanion(AttemptsTableCompanion data) {
    return AttemptsTableData(
      attemptId: data.attemptId.present ? data.attemptId.value : this.attemptId,
      invitationId: data.invitationId.present
          ? data.invitationId.value
          : this.invitationId,
      candidateId: data.candidateId.present
          ? data.candidateId.value
          : this.candidateId,
      assessmentId: data.assessmentId.present
          ? data.assessmentId.value
          : this.assessmentId,
      assessmentVersion: data.assessmentVersion.present
          ? data.assessmentVersion.value
          : this.assessmentVersion,
      state: data.state.present ? data.state.value : this.state,
      revision: data.revision.present ? data.revision.value : this.revision,
      payloadJson: data.payloadJson.present
          ? data.payloadJson.value
          : this.payloadJson,
      pinnedQuestionsJson: data.pinnedQuestionsJson.present
          ? data.pinnedQuestionsJson.value
          : this.pinnedQuestionsJson,
      acceptedAnswersJson: data.acceptedAnswersJson.present
          ? data.acceptedAnswersJson.value
          : this.acceptedAnswersJson,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AttemptsTableData(')
          ..write('attemptId: $attemptId, ')
          ..write('invitationId: $invitationId, ')
          ..write('candidateId: $candidateId, ')
          ..write('assessmentId: $assessmentId, ')
          ..write('assessmentVersion: $assessmentVersion, ')
          ..write('state: $state, ')
          ..write('revision: $revision, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('pinnedQuestionsJson: $pinnedQuestionsJson, ')
          ..write('acceptedAnswersJson: $acceptedAnswersJson')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    attemptId,
    invitationId,
    candidateId,
    assessmentId,
    assessmentVersion,
    state,
    revision,
    payloadJson,
    pinnedQuestionsJson,
    acceptedAnswersJson,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AttemptsTableData &&
          other.attemptId == this.attemptId &&
          other.invitationId == this.invitationId &&
          other.candidateId == this.candidateId &&
          other.assessmentId == this.assessmentId &&
          other.assessmentVersion == this.assessmentVersion &&
          other.state == this.state &&
          other.revision == this.revision &&
          other.payloadJson == this.payloadJson &&
          other.pinnedQuestionsJson == this.pinnedQuestionsJson &&
          other.acceptedAnswersJson == this.acceptedAnswersJson);
}

class AttemptsTableCompanion extends UpdateCompanion<AttemptsTableData> {
  final Value<String> attemptId;
  final Value<String> invitationId;
  final Value<String> candidateId;
  final Value<String> assessmentId;
  final Value<int> assessmentVersion;
  final Value<String> state;
  final Value<int> revision;
  final Value<String> payloadJson;
  final Value<String> pinnedQuestionsJson;
  final Value<String> acceptedAnswersJson;
  final Value<int> rowid;
  const AttemptsTableCompanion({
    this.attemptId = const Value.absent(),
    this.invitationId = const Value.absent(),
    this.candidateId = const Value.absent(),
    this.assessmentId = const Value.absent(),
    this.assessmentVersion = const Value.absent(),
    this.state = const Value.absent(),
    this.revision = const Value.absent(),
    this.payloadJson = const Value.absent(),
    this.pinnedQuestionsJson = const Value.absent(),
    this.acceptedAnswersJson = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  AttemptsTableCompanion.insert({
    required String attemptId,
    required String invitationId,
    required String candidateId,
    required String assessmentId,
    required int assessmentVersion,
    required String state,
    required int revision,
    required String payloadJson,
    required String pinnedQuestionsJson,
    required String acceptedAnswersJson,
    this.rowid = const Value.absent(),
  }) : attemptId = Value(attemptId),
       invitationId = Value(invitationId),
       candidateId = Value(candidateId),
       assessmentId = Value(assessmentId),
       assessmentVersion = Value(assessmentVersion),
       state = Value(state),
       revision = Value(revision),
       payloadJson = Value(payloadJson),
       pinnedQuestionsJson = Value(pinnedQuestionsJson),
       acceptedAnswersJson = Value(acceptedAnswersJson);
  static Insertable<AttemptsTableData> custom({
    Expression<String>? attemptId,
    Expression<String>? invitationId,
    Expression<String>? candidateId,
    Expression<String>? assessmentId,
    Expression<int>? assessmentVersion,
    Expression<String>? state,
    Expression<int>? revision,
    Expression<String>? payloadJson,
    Expression<String>? pinnedQuestionsJson,
    Expression<String>? acceptedAnswersJson,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (attemptId != null) 'attempt_id': attemptId,
      if (invitationId != null) 'invitation_id': invitationId,
      if (candidateId != null) 'candidate_id': candidateId,
      if (assessmentId != null) 'assessment_id': assessmentId,
      if (assessmentVersion != null) 'assessment_version': assessmentVersion,
      if (state != null) 'state': state,
      if (revision != null) 'revision': revision,
      if (payloadJson != null) 'payload_json': payloadJson,
      if (pinnedQuestionsJson != null)
        'pinned_questions_json': pinnedQuestionsJson,
      if (acceptedAnswersJson != null)
        'accepted_answers_json': acceptedAnswersJson,
      if (rowid != null) 'rowid': rowid,
    });
  }

  AttemptsTableCompanion copyWith({
    Value<String>? attemptId,
    Value<String>? invitationId,
    Value<String>? candidateId,
    Value<String>? assessmentId,
    Value<int>? assessmentVersion,
    Value<String>? state,
    Value<int>? revision,
    Value<String>? payloadJson,
    Value<String>? pinnedQuestionsJson,
    Value<String>? acceptedAnswersJson,
    Value<int>? rowid,
  }) {
    return AttemptsTableCompanion(
      attemptId: attemptId ?? this.attemptId,
      invitationId: invitationId ?? this.invitationId,
      candidateId: candidateId ?? this.candidateId,
      assessmentId: assessmentId ?? this.assessmentId,
      assessmentVersion: assessmentVersion ?? this.assessmentVersion,
      state: state ?? this.state,
      revision: revision ?? this.revision,
      payloadJson: payloadJson ?? this.payloadJson,
      pinnedQuestionsJson: pinnedQuestionsJson ?? this.pinnedQuestionsJson,
      acceptedAnswersJson: acceptedAnswersJson ?? this.acceptedAnswersJson,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (attemptId.present) {
      map['attempt_id'] = Variable<String>(attemptId.value);
    }
    if (invitationId.present) {
      map['invitation_id'] = Variable<String>(invitationId.value);
    }
    if (candidateId.present) {
      map['candidate_id'] = Variable<String>(candidateId.value);
    }
    if (assessmentId.present) {
      map['assessment_id'] = Variable<String>(assessmentId.value);
    }
    if (assessmentVersion.present) {
      map['assessment_version'] = Variable<int>(assessmentVersion.value);
    }
    if (state.present) {
      map['state'] = Variable<String>(state.value);
    }
    if (revision.present) {
      map['revision'] = Variable<int>(revision.value);
    }
    if (payloadJson.present) {
      map['payload_json'] = Variable<String>(payloadJson.value);
    }
    if (pinnedQuestionsJson.present) {
      map['pinned_questions_json'] = Variable<String>(
        pinnedQuestionsJson.value,
      );
    }
    if (acceptedAnswersJson.present) {
      map['accepted_answers_json'] = Variable<String>(
        acceptedAnswersJson.value,
      );
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AttemptsTableCompanion(')
          ..write('attemptId: $attemptId, ')
          ..write('invitationId: $invitationId, ')
          ..write('candidateId: $candidateId, ')
          ..write('assessmentId: $assessmentId, ')
          ..write('assessmentVersion: $assessmentVersion, ')
          ..write('state: $state, ')
          ..write('revision: $revision, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('pinnedQuestionsJson: $pinnedQuestionsJson, ')
          ..write('acceptedAnswersJson: $acceptedAnswersJson, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $AnswerDraftsTableTable extends AnswerDraftsTable
    with TableInfo<$AnswerDraftsTableTable, AnswerDraftsTableData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AnswerDraftsTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _attemptIdMeta = const VerificationMeta(
    'attemptId',
  );
  @override
  late final GeneratedColumn<String> attemptId = GeneratedColumn<String>(
    'attempt_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _attemptQuestionIdMeta = const VerificationMeta(
    'attemptQuestionId',
  );
  @override
  late final GeneratedColumn<String> attemptQuestionId =
      GeneratedColumn<String>(
        'attempt_question_id',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      );
  static const VerificationMeta _sequenceMeta = const VerificationMeta(
    'sequence',
  );
  @override
  late final GeneratedColumn<int> sequence = GeneratedColumn<int>(
    'sequence',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _payloadJsonMeta = const VerificationMeta(
    'payloadJson',
  );
  @override
  late final GeneratedColumn<String> payloadJson = GeneratedColumn<String>(
    'payload_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    attemptId,
    attemptQuestionId,
    sequence,
    payloadJson,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'answer_drafts_table';
  @override
  VerificationContext validateIntegrity(
    Insertable<AnswerDraftsTableData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('attempt_id')) {
      context.handle(
        _attemptIdMeta,
        attemptId.isAcceptableOrUnknown(data['attempt_id']!, _attemptIdMeta),
      );
    } else if (isInserting) {
      context.missing(_attemptIdMeta);
    }
    if (data.containsKey('attempt_question_id')) {
      context.handle(
        _attemptQuestionIdMeta,
        attemptQuestionId.isAcceptableOrUnknown(
          data['attempt_question_id']!,
          _attemptQuestionIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_attemptQuestionIdMeta);
    }
    if (data.containsKey('sequence')) {
      context.handle(
        _sequenceMeta,
        sequence.isAcceptableOrUnknown(data['sequence']!, _sequenceMeta),
      );
    } else if (isInserting) {
      context.missing(_sequenceMeta);
    }
    if (data.containsKey('payload_json')) {
      context.handle(
        _payloadJsonMeta,
        payloadJson.isAcceptableOrUnknown(
          data['payload_json']!,
          _payloadJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_payloadJsonMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {attemptId, attemptQuestionId};
  @override
  AnswerDraftsTableData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AnswerDraftsTableData(
      attemptId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}attempt_id'],
      )!,
      attemptQuestionId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}attempt_question_id'],
      )!,
      sequence: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sequence'],
      )!,
      payloadJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload_json'],
      )!,
    );
  }

  @override
  $AnswerDraftsTableTable createAlias(String alias) {
    return $AnswerDraftsTableTable(attachedDatabase, alias);
  }
}

class AnswerDraftsTableData extends DataClass
    implements Insertable<AnswerDraftsTableData> {
  final String attemptId;
  final String attemptQuestionId;
  final int sequence;
  final String payloadJson;
  const AnswerDraftsTableData({
    required this.attemptId,
    required this.attemptQuestionId,
    required this.sequence,
    required this.payloadJson,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['attempt_id'] = Variable<String>(attemptId);
    map['attempt_question_id'] = Variable<String>(attemptQuestionId);
    map['sequence'] = Variable<int>(sequence);
    map['payload_json'] = Variable<String>(payloadJson);
    return map;
  }

  AnswerDraftsTableCompanion toCompanion(bool nullToAbsent) {
    return AnswerDraftsTableCompanion(
      attemptId: Value(attemptId),
      attemptQuestionId: Value(attemptQuestionId),
      sequence: Value(sequence),
      payloadJson: Value(payloadJson),
    );
  }

  factory AnswerDraftsTableData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AnswerDraftsTableData(
      attemptId: serializer.fromJson<String>(json['attemptId']),
      attemptQuestionId: serializer.fromJson<String>(json['attemptQuestionId']),
      sequence: serializer.fromJson<int>(json['sequence']),
      payloadJson: serializer.fromJson<String>(json['payloadJson']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'attemptId': serializer.toJson<String>(attemptId),
      'attemptQuestionId': serializer.toJson<String>(attemptQuestionId),
      'sequence': serializer.toJson<int>(sequence),
      'payloadJson': serializer.toJson<String>(payloadJson),
    };
  }

  AnswerDraftsTableData copyWith({
    String? attemptId,
    String? attemptQuestionId,
    int? sequence,
    String? payloadJson,
  }) => AnswerDraftsTableData(
    attemptId: attemptId ?? this.attemptId,
    attemptQuestionId: attemptQuestionId ?? this.attemptQuestionId,
    sequence: sequence ?? this.sequence,
    payloadJson: payloadJson ?? this.payloadJson,
  );
  AnswerDraftsTableData copyWithCompanion(AnswerDraftsTableCompanion data) {
    return AnswerDraftsTableData(
      attemptId: data.attemptId.present ? data.attemptId.value : this.attemptId,
      attemptQuestionId: data.attemptQuestionId.present
          ? data.attemptQuestionId.value
          : this.attemptQuestionId,
      sequence: data.sequence.present ? data.sequence.value : this.sequence,
      payloadJson: data.payloadJson.present
          ? data.payloadJson.value
          : this.payloadJson,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AnswerDraftsTableData(')
          ..write('attemptId: $attemptId, ')
          ..write('attemptQuestionId: $attemptQuestionId, ')
          ..write('sequence: $sequence, ')
          ..write('payloadJson: $payloadJson')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(attemptId, attemptQuestionId, sequence, payloadJson);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AnswerDraftsTableData &&
          other.attemptId == this.attemptId &&
          other.attemptQuestionId == this.attemptQuestionId &&
          other.sequence == this.sequence &&
          other.payloadJson == this.payloadJson);
}

class AnswerDraftsTableCompanion
    extends UpdateCompanion<AnswerDraftsTableData> {
  final Value<String> attemptId;
  final Value<String> attemptQuestionId;
  final Value<int> sequence;
  final Value<String> payloadJson;
  final Value<int> rowid;
  const AnswerDraftsTableCompanion({
    this.attemptId = const Value.absent(),
    this.attemptQuestionId = const Value.absent(),
    this.sequence = const Value.absent(),
    this.payloadJson = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  AnswerDraftsTableCompanion.insert({
    required String attemptId,
    required String attemptQuestionId,
    required int sequence,
    required String payloadJson,
    this.rowid = const Value.absent(),
  }) : attemptId = Value(attemptId),
       attemptQuestionId = Value(attemptQuestionId),
       sequence = Value(sequence),
       payloadJson = Value(payloadJson);
  static Insertable<AnswerDraftsTableData> custom({
    Expression<String>? attemptId,
    Expression<String>? attemptQuestionId,
    Expression<int>? sequence,
    Expression<String>? payloadJson,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (attemptId != null) 'attempt_id': attemptId,
      if (attemptQuestionId != null) 'attempt_question_id': attemptQuestionId,
      if (sequence != null) 'sequence': sequence,
      if (payloadJson != null) 'payload_json': payloadJson,
      if (rowid != null) 'rowid': rowid,
    });
  }

  AnswerDraftsTableCompanion copyWith({
    Value<String>? attemptId,
    Value<String>? attemptQuestionId,
    Value<int>? sequence,
    Value<String>? payloadJson,
    Value<int>? rowid,
  }) {
    return AnswerDraftsTableCompanion(
      attemptId: attemptId ?? this.attemptId,
      attemptQuestionId: attemptQuestionId ?? this.attemptQuestionId,
      sequence: sequence ?? this.sequence,
      payloadJson: payloadJson ?? this.payloadJson,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (attemptId.present) {
      map['attempt_id'] = Variable<String>(attemptId.value);
    }
    if (attemptQuestionId.present) {
      map['attempt_question_id'] = Variable<String>(attemptQuestionId.value);
    }
    if (sequence.present) {
      map['sequence'] = Variable<int>(sequence.value);
    }
    if (payloadJson.present) {
      map['payload_json'] = Variable<String>(payloadJson.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AnswerDraftsTableCompanion(')
          ..write('attemptId: $attemptId, ')
          ..write('attemptQuestionId: $attemptQuestionId, ')
          ..write('sequence: $sequence, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ExamResultsTableTable extends ExamResultsTable
    with TableInfo<$ExamResultsTableTable, ExamResultsTableData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ExamResultsTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _attemptIdMeta = const VerificationMeta(
    'attemptId',
  );
  @override
  late final GeneratedColumn<String> attemptId = GeneratedColumn<String>(
    'attempt_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _applicationIdMeta = const VerificationMeta(
    'applicationId',
  );
  @override
  late final GeneratedColumn<String> applicationId = GeneratedColumn<String>(
    'application_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _assessmentIdMeta = const VerificationMeta(
    'assessmentId',
  );
  @override
  late final GeneratedColumn<String> assessmentId = GeneratedColumn<String>(
    'assessment_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _candidateIdMeta = const VerificationMeta(
    'candidateId',
  );
  @override
  late final GeneratedColumn<String> candidateId = GeneratedColumn<String>(
    'candidate_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _publicationStatusMeta = const VerificationMeta(
    'publicationStatus',
  );
  @override
  late final GeneratedColumn<String> publicationStatus =
      GeneratedColumn<String>(
        'publication_status',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      );
  static const VerificationMeta _payloadJsonMeta = const VerificationMeta(
    'payloadJson',
  );
  @override
  late final GeneratedColumn<String> payloadJson = GeneratedColumn<String>(
    'payload_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    attemptId,
    applicationId,
    assessmentId,
    candidateId,
    publicationStatus,
    payloadJson,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'exam_results_table';
  @override
  VerificationContext validateIntegrity(
    Insertable<ExamResultsTableData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('attempt_id')) {
      context.handle(
        _attemptIdMeta,
        attemptId.isAcceptableOrUnknown(data['attempt_id']!, _attemptIdMeta),
      );
    } else if (isInserting) {
      context.missing(_attemptIdMeta);
    }
    if (data.containsKey('application_id')) {
      context.handle(
        _applicationIdMeta,
        applicationId.isAcceptableOrUnknown(
          data['application_id']!,
          _applicationIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_applicationIdMeta);
    }
    if (data.containsKey('assessment_id')) {
      context.handle(
        _assessmentIdMeta,
        assessmentId.isAcceptableOrUnknown(
          data['assessment_id']!,
          _assessmentIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_assessmentIdMeta);
    }
    if (data.containsKey('candidate_id')) {
      context.handle(
        _candidateIdMeta,
        candidateId.isAcceptableOrUnknown(
          data['candidate_id']!,
          _candidateIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_candidateIdMeta);
    }
    if (data.containsKey('publication_status')) {
      context.handle(
        _publicationStatusMeta,
        publicationStatus.isAcceptableOrUnknown(
          data['publication_status']!,
          _publicationStatusMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_publicationStatusMeta);
    }
    if (data.containsKey('payload_json')) {
      context.handle(
        _payloadJsonMeta,
        payloadJson.isAcceptableOrUnknown(
          data['payload_json']!,
          _payloadJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_payloadJsonMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {attemptId};
  @override
  ExamResultsTableData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ExamResultsTableData(
      attemptId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}attempt_id'],
      )!,
      applicationId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}application_id'],
      )!,
      assessmentId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}assessment_id'],
      )!,
      candidateId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}candidate_id'],
      )!,
      publicationStatus: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}publication_status'],
      )!,
      payloadJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload_json'],
      )!,
    );
  }

  @override
  $ExamResultsTableTable createAlias(String alias) {
    return $ExamResultsTableTable(attachedDatabase, alias);
  }
}

class ExamResultsTableData extends DataClass
    implements Insertable<ExamResultsTableData> {
  final String attemptId;
  final String applicationId;
  final String assessmentId;
  final String candidateId;
  final String publicationStatus;
  final String payloadJson;
  const ExamResultsTableData({
    required this.attemptId,
    required this.applicationId,
    required this.assessmentId,
    required this.candidateId,
    required this.publicationStatus,
    required this.payloadJson,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['attempt_id'] = Variable<String>(attemptId);
    map['application_id'] = Variable<String>(applicationId);
    map['assessment_id'] = Variable<String>(assessmentId);
    map['candidate_id'] = Variable<String>(candidateId);
    map['publication_status'] = Variable<String>(publicationStatus);
    map['payload_json'] = Variable<String>(payloadJson);
    return map;
  }

  ExamResultsTableCompanion toCompanion(bool nullToAbsent) {
    return ExamResultsTableCompanion(
      attemptId: Value(attemptId),
      applicationId: Value(applicationId),
      assessmentId: Value(assessmentId),
      candidateId: Value(candidateId),
      publicationStatus: Value(publicationStatus),
      payloadJson: Value(payloadJson),
    );
  }

  factory ExamResultsTableData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ExamResultsTableData(
      attemptId: serializer.fromJson<String>(json['attemptId']),
      applicationId: serializer.fromJson<String>(json['applicationId']),
      assessmentId: serializer.fromJson<String>(json['assessmentId']),
      candidateId: serializer.fromJson<String>(json['candidateId']),
      publicationStatus: serializer.fromJson<String>(json['publicationStatus']),
      payloadJson: serializer.fromJson<String>(json['payloadJson']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'attemptId': serializer.toJson<String>(attemptId),
      'applicationId': serializer.toJson<String>(applicationId),
      'assessmentId': serializer.toJson<String>(assessmentId),
      'candidateId': serializer.toJson<String>(candidateId),
      'publicationStatus': serializer.toJson<String>(publicationStatus),
      'payloadJson': serializer.toJson<String>(payloadJson),
    };
  }

  ExamResultsTableData copyWith({
    String? attemptId,
    String? applicationId,
    String? assessmentId,
    String? candidateId,
    String? publicationStatus,
    String? payloadJson,
  }) => ExamResultsTableData(
    attemptId: attemptId ?? this.attemptId,
    applicationId: applicationId ?? this.applicationId,
    assessmentId: assessmentId ?? this.assessmentId,
    candidateId: candidateId ?? this.candidateId,
    publicationStatus: publicationStatus ?? this.publicationStatus,
    payloadJson: payloadJson ?? this.payloadJson,
  );
  ExamResultsTableData copyWithCompanion(ExamResultsTableCompanion data) {
    return ExamResultsTableData(
      attemptId: data.attemptId.present ? data.attemptId.value : this.attemptId,
      applicationId: data.applicationId.present
          ? data.applicationId.value
          : this.applicationId,
      assessmentId: data.assessmentId.present
          ? data.assessmentId.value
          : this.assessmentId,
      candidateId: data.candidateId.present
          ? data.candidateId.value
          : this.candidateId,
      publicationStatus: data.publicationStatus.present
          ? data.publicationStatus.value
          : this.publicationStatus,
      payloadJson: data.payloadJson.present
          ? data.payloadJson.value
          : this.payloadJson,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ExamResultsTableData(')
          ..write('attemptId: $attemptId, ')
          ..write('applicationId: $applicationId, ')
          ..write('assessmentId: $assessmentId, ')
          ..write('candidateId: $candidateId, ')
          ..write('publicationStatus: $publicationStatus, ')
          ..write('payloadJson: $payloadJson')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    attemptId,
    applicationId,
    assessmentId,
    candidateId,
    publicationStatus,
    payloadJson,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ExamResultsTableData &&
          other.attemptId == this.attemptId &&
          other.applicationId == this.applicationId &&
          other.assessmentId == this.assessmentId &&
          other.candidateId == this.candidateId &&
          other.publicationStatus == this.publicationStatus &&
          other.payloadJson == this.payloadJson);
}

class ExamResultsTableCompanion extends UpdateCompanion<ExamResultsTableData> {
  final Value<String> attemptId;
  final Value<String> applicationId;
  final Value<String> assessmentId;
  final Value<String> candidateId;
  final Value<String> publicationStatus;
  final Value<String> payloadJson;
  final Value<int> rowid;
  const ExamResultsTableCompanion({
    this.attemptId = const Value.absent(),
    this.applicationId = const Value.absent(),
    this.assessmentId = const Value.absent(),
    this.candidateId = const Value.absent(),
    this.publicationStatus = const Value.absent(),
    this.payloadJson = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ExamResultsTableCompanion.insert({
    required String attemptId,
    required String applicationId,
    required String assessmentId,
    required String candidateId,
    required String publicationStatus,
    required String payloadJson,
    this.rowid = const Value.absent(),
  }) : attemptId = Value(attemptId),
       applicationId = Value(applicationId),
       assessmentId = Value(assessmentId),
       candidateId = Value(candidateId),
       publicationStatus = Value(publicationStatus),
       payloadJson = Value(payloadJson);
  static Insertable<ExamResultsTableData> custom({
    Expression<String>? attemptId,
    Expression<String>? applicationId,
    Expression<String>? assessmentId,
    Expression<String>? candidateId,
    Expression<String>? publicationStatus,
    Expression<String>? payloadJson,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (attemptId != null) 'attempt_id': attemptId,
      if (applicationId != null) 'application_id': applicationId,
      if (assessmentId != null) 'assessment_id': assessmentId,
      if (candidateId != null) 'candidate_id': candidateId,
      if (publicationStatus != null) 'publication_status': publicationStatus,
      if (payloadJson != null) 'payload_json': payloadJson,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ExamResultsTableCompanion copyWith({
    Value<String>? attemptId,
    Value<String>? applicationId,
    Value<String>? assessmentId,
    Value<String>? candidateId,
    Value<String>? publicationStatus,
    Value<String>? payloadJson,
    Value<int>? rowid,
  }) {
    return ExamResultsTableCompanion(
      attemptId: attemptId ?? this.attemptId,
      applicationId: applicationId ?? this.applicationId,
      assessmentId: assessmentId ?? this.assessmentId,
      candidateId: candidateId ?? this.candidateId,
      publicationStatus: publicationStatus ?? this.publicationStatus,
      payloadJson: payloadJson ?? this.payloadJson,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (attemptId.present) {
      map['attempt_id'] = Variable<String>(attemptId.value);
    }
    if (applicationId.present) {
      map['application_id'] = Variable<String>(applicationId.value);
    }
    if (assessmentId.present) {
      map['assessment_id'] = Variable<String>(assessmentId.value);
    }
    if (candidateId.present) {
      map['candidate_id'] = Variable<String>(candidateId.value);
    }
    if (publicationStatus.present) {
      map['publication_status'] = Variable<String>(publicationStatus.value);
    }
    if (payloadJson.present) {
      map['payload_json'] = Variable<String>(payloadJson.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ExamResultsTableCompanion(')
          ..write('attemptId: $attemptId, ')
          ..write('applicationId: $applicationId, ')
          ..write('assessmentId: $assessmentId, ')
          ..write('candidateId: $candidateId, ')
          ..write('publicationStatus: $publicationStatus, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $IntegrityEventsTableTable extends IntegrityEventsTable
    with TableInfo<$IntegrityEventsTableTable, IntegrityEventsTableData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $IntegrityEventsTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _eventIdMeta = const VerificationMeta(
    'eventId',
  );
  @override
  late final GeneratedColumn<String> eventId = GeneratedColumn<String>(
    'event_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sessionIdMeta = const VerificationMeta(
    'sessionId',
  );
  @override
  late final GeneratedColumn<String> sessionId = GeneratedColumn<String>(
    'session_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _attemptIdMeta = const VerificationMeta(
    'attemptId',
  );
  @override
  late final GeneratedColumn<String> attemptId = GeneratedColumn<String>(
    'attempt_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sequenceMeta = const VerificationMeta(
    'sequence',
  );
  @override
  late final GeneratedColumn<int> sequence = GeneratedColumn<int>(
    'sequence',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _typeMeta = const VerificationMeta('type');
  @override
  late final GeneratedColumn<String> type = GeneratedColumn<String>(
    'type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _payloadJsonMeta = const VerificationMeta(
    'payloadJson',
  );
  @override
  late final GeneratedColumn<String> payloadJson = GeneratedColumn<String>(
    'payload_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    eventId,
    sessionId,
    attemptId,
    sequence,
    type,
    payloadJson,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'integrity_events_table';
  @override
  VerificationContext validateIntegrity(
    Insertable<IntegrityEventsTableData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('event_id')) {
      context.handle(
        _eventIdMeta,
        eventId.isAcceptableOrUnknown(data['event_id']!, _eventIdMeta),
      );
    } else if (isInserting) {
      context.missing(_eventIdMeta);
    }
    if (data.containsKey('session_id')) {
      context.handle(
        _sessionIdMeta,
        sessionId.isAcceptableOrUnknown(data['session_id']!, _sessionIdMeta),
      );
    } else if (isInserting) {
      context.missing(_sessionIdMeta);
    }
    if (data.containsKey('attempt_id')) {
      context.handle(
        _attemptIdMeta,
        attemptId.isAcceptableOrUnknown(data['attempt_id']!, _attemptIdMeta),
      );
    } else if (isInserting) {
      context.missing(_attemptIdMeta);
    }
    if (data.containsKey('sequence')) {
      context.handle(
        _sequenceMeta,
        sequence.isAcceptableOrUnknown(data['sequence']!, _sequenceMeta),
      );
    } else if (isInserting) {
      context.missing(_sequenceMeta);
    }
    if (data.containsKey('type')) {
      context.handle(
        _typeMeta,
        type.isAcceptableOrUnknown(data['type']!, _typeMeta),
      );
    } else if (isInserting) {
      context.missing(_typeMeta);
    }
    if (data.containsKey('payload_json')) {
      context.handle(
        _payloadJsonMeta,
        payloadJson.isAcceptableOrUnknown(
          data['payload_json']!,
          _payloadJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_payloadJsonMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {eventId};
  @override
  List<Set<GeneratedColumn>> get uniqueKeys => [
    {sessionId, sequence},
  ];
  @override
  IntegrityEventsTableData map(
    Map<String, dynamic> data, {
    String? tablePrefix,
  }) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return IntegrityEventsTableData(
      eventId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}event_id'],
      )!,
      sessionId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}session_id'],
      )!,
      attemptId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}attempt_id'],
      )!,
      sequence: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sequence'],
      )!,
      type: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}type'],
      )!,
      payloadJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload_json'],
      )!,
    );
  }

  @override
  $IntegrityEventsTableTable createAlias(String alias) {
    return $IntegrityEventsTableTable(attachedDatabase, alias);
  }
}

class IntegrityEventsTableData extends DataClass
    implements Insertable<IntegrityEventsTableData> {
  final String eventId;
  final String sessionId;
  final String attemptId;
  final int sequence;
  final String type;
  final String payloadJson;
  const IntegrityEventsTableData({
    required this.eventId,
    required this.sessionId,
    required this.attemptId,
    required this.sequence,
    required this.type,
    required this.payloadJson,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['event_id'] = Variable<String>(eventId);
    map['session_id'] = Variable<String>(sessionId);
    map['attempt_id'] = Variable<String>(attemptId);
    map['sequence'] = Variable<int>(sequence);
    map['type'] = Variable<String>(type);
    map['payload_json'] = Variable<String>(payloadJson);
    return map;
  }

  IntegrityEventsTableCompanion toCompanion(bool nullToAbsent) {
    return IntegrityEventsTableCompanion(
      eventId: Value(eventId),
      sessionId: Value(sessionId),
      attemptId: Value(attemptId),
      sequence: Value(sequence),
      type: Value(type),
      payloadJson: Value(payloadJson),
    );
  }

  factory IntegrityEventsTableData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return IntegrityEventsTableData(
      eventId: serializer.fromJson<String>(json['eventId']),
      sessionId: serializer.fromJson<String>(json['sessionId']),
      attemptId: serializer.fromJson<String>(json['attemptId']),
      sequence: serializer.fromJson<int>(json['sequence']),
      type: serializer.fromJson<String>(json['type']),
      payloadJson: serializer.fromJson<String>(json['payloadJson']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'eventId': serializer.toJson<String>(eventId),
      'sessionId': serializer.toJson<String>(sessionId),
      'attemptId': serializer.toJson<String>(attemptId),
      'sequence': serializer.toJson<int>(sequence),
      'type': serializer.toJson<String>(type),
      'payloadJson': serializer.toJson<String>(payloadJson),
    };
  }

  IntegrityEventsTableData copyWith({
    String? eventId,
    String? sessionId,
    String? attemptId,
    int? sequence,
    String? type,
    String? payloadJson,
  }) => IntegrityEventsTableData(
    eventId: eventId ?? this.eventId,
    sessionId: sessionId ?? this.sessionId,
    attemptId: attemptId ?? this.attemptId,
    sequence: sequence ?? this.sequence,
    type: type ?? this.type,
    payloadJson: payloadJson ?? this.payloadJson,
  );
  IntegrityEventsTableData copyWithCompanion(
    IntegrityEventsTableCompanion data,
  ) {
    return IntegrityEventsTableData(
      eventId: data.eventId.present ? data.eventId.value : this.eventId,
      sessionId: data.sessionId.present ? data.sessionId.value : this.sessionId,
      attemptId: data.attemptId.present ? data.attemptId.value : this.attemptId,
      sequence: data.sequence.present ? data.sequence.value : this.sequence,
      type: data.type.present ? data.type.value : this.type,
      payloadJson: data.payloadJson.present
          ? data.payloadJson.value
          : this.payloadJson,
    );
  }

  @override
  String toString() {
    return (StringBuffer('IntegrityEventsTableData(')
          ..write('eventId: $eventId, ')
          ..write('sessionId: $sessionId, ')
          ..write('attemptId: $attemptId, ')
          ..write('sequence: $sequence, ')
          ..write('type: $type, ')
          ..write('payloadJson: $payloadJson')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(eventId, sessionId, attemptId, sequence, type, payloadJson);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is IntegrityEventsTableData &&
          other.eventId == this.eventId &&
          other.sessionId == this.sessionId &&
          other.attemptId == this.attemptId &&
          other.sequence == this.sequence &&
          other.type == this.type &&
          other.payloadJson == this.payloadJson);
}

class IntegrityEventsTableCompanion
    extends UpdateCompanion<IntegrityEventsTableData> {
  final Value<String> eventId;
  final Value<String> sessionId;
  final Value<String> attemptId;
  final Value<int> sequence;
  final Value<String> type;
  final Value<String> payloadJson;
  final Value<int> rowid;
  const IntegrityEventsTableCompanion({
    this.eventId = const Value.absent(),
    this.sessionId = const Value.absent(),
    this.attemptId = const Value.absent(),
    this.sequence = const Value.absent(),
    this.type = const Value.absent(),
    this.payloadJson = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  IntegrityEventsTableCompanion.insert({
    required String eventId,
    required String sessionId,
    required String attemptId,
    required int sequence,
    required String type,
    required String payloadJson,
    this.rowid = const Value.absent(),
  }) : eventId = Value(eventId),
       sessionId = Value(sessionId),
       attemptId = Value(attemptId),
       sequence = Value(sequence),
       type = Value(type),
       payloadJson = Value(payloadJson);
  static Insertable<IntegrityEventsTableData> custom({
    Expression<String>? eventId,
    Expression<String>? sessionId,
    Expression<String>? attemptId,
    Expression<int>? sequence,
    Expression<String>? type,
    Expression<String>? payloadJson,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (eventId != null) 'event_id': eventId,
      if (sessionId != null) 'session_id': sessionId,
      if (attemptId != null) 'attempt_id': attemptId,
      if (sequence != null) 'sequence': sequence,
      if (type != null) 'type': type,
      if (payloadJson != null) 'payload_json': payloadJson,
      if (rowid != null) 'rowid': rowid,
    });
  }

  IntegrityEventsTableCompanion copyWith({
    Value<String>? eventId,
    Value<String>? sessionId,
    Value<String>? attemptId,
    Value<int>? sequence,
    Value<String>? type,
    Value<String>? payloadJson,
    Value<int>? rowid,
  }) {
    return IntegrityEventsTableCompanion(
      eventId: eventId ?? this.eventId,
      sessionId: sessionId ?? this.sessionId,
      attemptId: attemptId ?? this.attemptId,
      sequence: sequence ?? this.sequence,
      type: type ?? this.type,
      payloadJson: payloadJson ?? this.payloadJson,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (eventId.present) {
      map['event_id'] = Variable<String>(eventId.value);
    }
    if (sessionId.present) {
      map['session_id'] = Variable<String>(sessionId.value);
    }
    if (attemptId.present) {
      map['attempt_id'] = Variable<String>(attemptId.value);
    }
    if (sequence.present) {
      map['sequence'] = Variable<int>(sequence.value);
    }
    if (type.present) {
      map['type'] = Variable<String>(type.value);
    }
    if (payloadJson.present) {
      map['payload_json'] = Variable<String>(payloadJson.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('IntegrityEventsTableCompanion(')
          ..write('eventId: $eventId, ')
          ..write('sessionId: $sessionId, ')
          ..write('attemptId: $attemptId, ')
          ..write('sequence: $sequence, ')
          ..write('type: $type, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $IncidentReviewsTableTable extends IncidentReviewsTable
    with TableInfo<$IncidentReviewsTableTable, IncidentReviewsTableData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $IncidentReviewsTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _eventIdMeta = const VerificationMeta(
    'eventId',
  );
  @override
  late final GeneratedColumn<String> eventId = GeneratedColumn<String>(
    'event_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _reviewVersionMeta = const VerificationMeta(
    'reviewVersion',
  );
  @override
  late final GeneratedColumn<int> reviewVersion = GeneratedColumn<int>(
    'review_version',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _payloadJsonMeta = const VerificationMeta(
    'payloadJson',
  );
  @override
  late final GeneratedColumn<String> payloadJson = GeneratedColumn<String>(
    'payload_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [eventId, reviewVersion, payloadJson];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'incident_reviews_table';
  @override
  VerificationContext validateIntegrity(
    Insertable<IncidentReviewsTableData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('event_id')) {
      context.handle(
        _eventIdMeta,
        eventId.isAcceptableOrUnknown(data['event_id']!, _eventIdMeta),
      );
    } else if (isInserting) {
      context.missing(_eventIdMeta);
    }
    if (data.containsKey('review_version')) {
      context.handle(
        _reviewVersionMeta,
        reviewVersion.isAcceptableOrUnknown(
          data['review_version']!,
          _reviewVersionMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_reviewVersionMeta);
    }
    if (data.containsKey('payload_json')) {
      context.handle(
        _payloadJsonMeta,
        payloadJson.isAcceptableOrUnknown(
          data['payload_json']!,
          _payloadJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_payloadJsonMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {eventId};
  @override
  IncidentReviewsTableData map(
    Map<String, dynamic> data, {
    String? tablePrefix,
  }) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return IncidentReviewsTableData(
      eventId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}event_id'],
      )!,
      reviewVersion: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}review_version'],
      )!,
      payloadJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload_json'],
      )!,
    );
  }

  @override
  $IncidentReviewsTableTable createAlias(String alias) {
    return $IncidentReviewsTableTable(attachedDatabase, alias);
  }
}

class IncidentReviewsTableData extends DataClass
    implements Insertable<IncidentReviewsTableData> {
  final String eventId;
  final int reviewVersion;
  final String payloadJson;
  const IncidentReviewsTableData({
    required this.eventId,
    required this.reviewVersion,
    required this.payloadJson,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['event_id'] = Variable<String>(eventId);
    map['review_version'] = Variable<int>(reviewVersion);
    map['payload_json'] = Variable<String>(payloadJson);
    return map;
  }

  IncidentReviewsTableCompanion toCompanion(bool nullToAbsent) {
    return IncidentReviewsTableCompanion(
      eventId: Value(eventId),
      reviewVersion: Value(reviewVersion),
      payloadJson: Value(payloadJson),
    );
  }

  factory IncidentReviewsTableData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return IncidentReviewsTableData(
      eventId: serializer.fromJson<String>(json['eventId']),
      reviewVersion: serializer.fromJson<int>(json['reviewVersion']),
      payloadJson: serializer.fromJson<String>(json['payloadJson']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'eventId': serializer.toJson<String>(eventId),
      'reviewVersion': serializer.toJson<int>(reviewVersion),
      'payloadJson': serializer.toJson<String>(payloadJson),
    };
  }

  IncidentReviewsTableData copyWith({
    String? eventId,
    int? reviewVersion,
    String? payloadJson,
  }) => IncidentReviewsTableData(
    eventId: eventId ?? this.eventId,
    reviewVersion: reviewVersion ?? this.reviewVersion,
    payloadJson: payloadJson ?? this.payloadJson,
  );
  IncidentReviewsTableData copyWithCompanion(
    IncidentReviewsTableCompanion data,
  ) {
    return IncidentReviewsTableData(
      eventId: data.eventId.present ? data.eventId.value : this.eventId,
      reviewVersion: data.reviewVersion.present
          ? data.reviewVersion.value
          : this.reviewVersion,
      payloadJson: data.payloadJson.present
          ? data.payloadJson.value
          : this.payloadJson,
    );
  }

  @override
  String toString() {
    return (StringBuffer('IncidentReviewsTableData(')
          ..write('eventId: $eventId, ')
          ..write('reviewVersion: $reviewVersion, ')
          ..write('payloadJson: $payloadJson')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(eventId, reviewVersion, payloadJson);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is IncidentReviewsTableData &&
          other.eventId == this.eventId &&
          other.reviewVersion == this.reviewVersion &&
          other.payloadJson == this.payloadJson);
}

class IncidentReviewsTableCompanion
    extends UpdateCompanion<IncidentReviewsTableData> {
  final Value<String> eventId;
  final Value<int> reviewVersion;
  final Value<String> payloadJson;
  final Value<int> rowid;
  const IncidentReviewsTableCompanion({
    this.eventId = const Value.absent(),
    this.reviewVersion = const Value.absent(),
    this.payloadJson = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  IncidentReviewsTableCompanion.insert({
    required String eventId,
    required int reviewVersion,
    required String payloadJson,
    this.rowid = const Value.absent(),
  }) : eventId = Value(eventId),
       reviewVersion = Value(reviewVersion),
       payloadJson = Value(payloadJson);
  static Insertable<IncidentReviewsTableData> custom({
    Expression<String>? eventId,
    Expression<int>? reviewVersion,
    Expression<String>? payloadJson,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (eventId != null) 'event_id': eventId,
      if (reviewVersion != null) 'review_version': reviewVersion,
      if (payloadJson != null) 'payload_json': payloadJson,
      if (rowid != null) 'rowid': rowid,
    });
  }

  IncidentReviewsTableCompanion copyWith({
    Value<String>? eventId,
    Value<int>? reviewVersion,
    Value<String>? payloadJson,
    Value<int>? rowid,
  }) {
    return IncidentReviewsTableCompanion(
      eventId: eventId ?? this.eventId,
      reviewVersion: reviewVersion ?? this.reviewVersion,
      payloadJson: payloadJson ?? this.payloadJson,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (eventId.present) {
      map['event_id'] = Variable<String>(eventId.value);
    }
    if (reviewVersion.present) {
      map['review_version'] = Variable<int>(reviewVersion.value);
    }
    if (payloadJson.present) {
      map['payload_json'] = Variable<String>(payloadJson.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('IncidentReviewsTableCompanion(')
          ..write('eventId: $eventId, ')
          ..write('reviewVersion: $reviewVersion, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $NotificationsTableTable extends NotificationsTable
    with TableInfo<$NotificationsTableTable, NotificationsTableData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $NotificationsTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _notificationIdMeta = const VerificationMeta(
    'notificationId',
  );
  @override
  late final GeneratedColumn<String> notificationId = GeneratedColumn<String>(
    'notification_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _recipientIdMeta = const VerificationMeta(
    'recipientId',
  );
  @override
  late final GeneratedColumn<String> recipientId = GeneratedColumn<String>(
    'recipient_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _isOutboxMeta = const VerificationMeta(
    'isOutbox',
  );
  @override
  late final GeneratedColumn<bool> isOutbox = GeneratedColumn<bool>(
    'is_outbox',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_outbox" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _dedupKeyMeta = const VerificationMeta(
    'dedupKey',
  );
  @override
  late final GeneratedColumn<String> dedupKey = GeneratedColumn<String>(
    'dedup_key',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtUtcMeta = const VerificationMeta(
    'createdAtUtc',
  );
  @override
  late final GeneratedColumn<DateTime> createdAtUtc = GeneratedColumn<DateTime>(
    'created_at_utc',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _payloadJsonMeta = const VerificationMeta(
    'payloadJson',
  );
  @override
  late final GeneratedColumn<String> payloadJson = GeneratedColumn<String>(
    'payload_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    notificationId,
    recipientId,
    isOutbox,
    dedupKey,
    createdAtUtc,
    payloadJson,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'notifications_table';
  @override
  VerificationContext validateIntegrity(
    Insertable<NotificationsTableData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('notification_id')) {
      context.handle(
        _notificationIdMeta,
        notificationId.isAcceptableOrUnknown(
          data['notification_id']!,
          _notificationIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_notificationIdMeta);
    }
    if (data.containsKey('recipient_id')) {
      context.handle(
        _recipientIdMeta,
        recipientId.isAcceptableOrUnknown(
          data['recipient_id']!,
          _recipientIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_recipientIdMeta);
    }
    if (data.containsKey('is_outbox')) {
      context.handle(
        _isOutboxMeta,
        isOutbox.isAcceptableOrUnknown(data['is_outbox']!, _isOutboxMeta),
      );
    }
    if (data.containsKey('dedup_key')) {
      context.handle(
        _dedupKeyMeta,
        dedupKey.isAcceptableOrUnknown(data['dedup_key']!, _dedupKeyMeta),
      );
    }
    if (data.containsKey('created_at_utc')) {
      context.handle(
        _createdAtUtcMeta,
        createdAtUtc.isAcceptableOrUnknown(
          data['created_at_utc']!,
          _createdAtUtcMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_createdAtUtcMeta);
    }
    if (data.containsKey('payload_json')) {
      context.handle(
        _payloadJsonMeta,
        payloadJson.isAcceptableOrUnknown(
          data['payload_json']!,
          _payloadJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_payloadJsonMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {notificationId};
  @override
  List<Set<GeneratedColumn>> get uniqueKeys => [
    {dedupKey},
  ];
  @override
  NotificationsTableData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return NotificationsTableData(
      notificationId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}notification_id'],
      )!,
      recipientId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}recipient_id'],
      )!,
      isOutbox: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_outbox'],
      )!,
      dedupKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}dedup_key'],
      ),
      createdAtUtc: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at_utc'],
      )!,
      payloadJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload_json'],
      )!,
    );
  }

  @override
  $NotificationsTableTable createAlias(String alias) {
    return $NotificationsTableTable(attachedDatabase, alias);
  }
}

class NotificationsTableData extends DataClass
    implements Insertable<NotificationsTableData> {
  final String notificationId;
  final String recipientId;
  final bool isOutbox;
  final String? dedupKey;
  final DateTime createdAtUtc;
  final String payloadJson;
  const NotificationsTableData({
    required this.notificationId,
    required this.recipientId,
    required this.isOutbox,
    this.dedupKey,
    required this.createdAtUtc,
    required this.payloadJson,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['notification_id'] = Variable<String>(notificationId);
    map['recipient_id'] = Variable<String>(recipientId);
    map['is_outbox'] = Variable<bool>(isOutbox);
    if (!nullToAbsent || dedupKey != null) {
      map['dedup_key'] = Variable<String>(dedupKey);
    }
    map['created_at_utc'] = Variable<DateTime>(createdAtUtc);
    map['payload_json'] = Variable<String>(payloadJson);
    return map;
  }

  NotificationsTableCompanion toCompanion(bool nullToAbsent) {
    return NotificationsTableCompanion(
      notificationId: Value(notificationId),
      recipientId: Value(recipientId),
      isOutbox: Value(isOutbox),
      dedupKey: dedupKey == null && nullToAbsent
          ? const Value.absent()
          : Value(dedupKey),
      createdAtUtc: Value(createdAtUtc),
      payloadJson: Value(payloadJson),
    );
  }

  factory NotificationsTableData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return NotificationsTableData(
      notificationId: serializer.fromJson<String>(json['notificationId']),
      recipientId: serializer.fromJson<String>(json['recipientId']),
      isOutbox: serializer.fromJson<bool>(json['isOutbox']),
      dedupKey: serializer.fromJson<String?>(json['dedupKey']),
      createdAtUtc: serializer.fromJson<DateTime>(json['createdAtUtc']),
      payloadJson: serializer.fromJson<String>(json['payloadJson']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'notificationId': serializer.toJson<String>(notificationId),
      'recipientId': serializer.toJson<String>(recipientId),
      'isOutbox': serializer.toJson<bool>(isOutbox),
      'dedupKey': serializer.toJson<String?>(dedupKey),
      'createdAtUtc': serializer.toJson<DateTime>(createdAtUtc),
      'payloadJson': serializer.toJson<String>(payloadJson),
    };
  }

  NotificationsTableData copyWith({
    String? notificationId,
    String? recipientId,
    bool? isOutbox,
    Value<String?> dedupKey = const Value.absent(),
    DateTime? createdAtUtc,
    String? payloadJson,
  }) => NotificationsTableData(
    notificationId: notificationId ?? this.notificationId,
    recipientId: recipientId ?? this.recipientId,
    isOutbox: isOutbox ?? this.isOutbox,
    dedupKey: dedupKey.present ? dedupKey.value : this.dedupKey,
    createdAtUtc: createdAtUtc ?? this.createdAtUtc,
    payloadJson: payloadJson ?? this.payloadJson,
  );
  NotificationsTableData copyWithCompanion(NotificationsTableCompanion data) {
    return NotificationsTableData(
      notificationId: data.notificationId.present
          ? data.notificationId.value
          : this.notificationId,
      recipientId: data.recipientId.present
          ? data.recipientId.value
          : this.recipientId,
      isOutbox: data.isOutbox.present ? data.isOutbox.value : this.isOutbox,
      dedupKey: data.dedupKey.present ? data.dedupKey.value : this.dedupKey,
      createdAtUtc: data.createdAtUtc.present
          ? data.createdAtUtc.value
          : this.createdAtUtc,
      payloadJson: data.payloadJson.present
          ? data.payloadJson.value
          : this.payloadJson,
    );
  }

  @override
  String toString() {
    return (StringBuffer('NotificationsTableData(')
          ..write('notificationId: $notificationId, ')
          ..write('recipientId: $recipientId, ')
          ..write('isOutbox: $isOutbox, ')
          ..write('dedupKey: $dedupKey, ')
          ..write('createdAtUtc: $createdAtUtc, ')
          ..write('payloadJson: $payloadJson')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    notificationId,
    recipientId,
    isOutbox,
    dedupKey,
    createdAtUtc,
    payloadJson,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is NotificationsTableData &&
          other.notificationId == this.notificationId &&
          other.recipientId == this.recipientId &&
          other.isOutbox == this.isOutbox &&
          other.dedupKey == this.dedupKey &&
          other.createdAtUtc == this.createdAtUtc &&
          other.payloadJson == this.payloadJson);
}

class NotificationsTableCompanion
    extends UpdateCompanion<NotificationsTableData> {
  final Value<String> notificationId;
  final Value<String> recipientId;
  final Value<bool> isOutbox;
  final Value<String?> dedupKey;
  final Value<DateTime> createdAtUtc;
  final Value<String> payloadJson;
  final Value<int> rowid;
  const NotificationsTableCompanion({
    this.notificationId = const Value.absent(),
    this.recipientId = const Value.absent(),
    this.isOutbox = const Value.absent(),
    this.dedupKey = const Value.absent(),
    this.createdAtUtc = const Value.absent(),
    this.payloadJson = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  NotificationsTableCompanion.insert({
    required String notificationId,
    required String recipientId,
    this.isOutbox = const Value.absent(),
    this.dedupKey = const Value.absent(),
    required DateTime createdAtUtc,
    required String payloadJson,
    this.rowid = const Value.absent(),
  }) : notificationId = Value(notificationId),
       recipientId = Value(recipientId),
       createdAtUtc = Value(createdAtUtc),
       payloadJson = Value(payloadJson);
  static Insertable<NotificationsTableData> custom({
    Expression<String>? notificationId,
    Expression<String>? recipientId,
    Expression<bool>? isOutbox,
    Expression<String>? dedupKey,
    Expression<DateTime>? createdAtUtc,
    Expression<String>? payloadJson,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (notificationId != null) 'notification_id': notificationId,
      if (recipientId != null) 'recipient_id': recipientId,
      if (isOutbox != null) 'is_outbox': isOutbox,
      if (dedupKey != null) 'dedup_key': dedupKey,
      if (createdAtUtc != null) 'created_at_utc': createdAtUtc,
      if (payloadJson != null) 'payload_json': payloadJson,
      if (rowid != null) 'rowid': rowid,
    });
  }

  NotificationsTableCompanion copyWith({
    Value<String>? notificationId,
    Value<String>? recipientId,
    Value<bool>? isOutbox,
    Value<String?>? dedupKey,
    Value<DateTime>? createdAtUtc,
    Value<String>? payloadJson,
    Value<int>? rowid,
  }) {
    return NotificationsTableCompanion(
      notificationId: notificationId ?? this.notificationId,
      recipientId: recipientId ?? this.recipientId,
      isOutbox: isOutbox ?? this.isOutbox,
      dedupKey: dedupKey ?? this.dedupKey,
      createdAtUtc: createdAtUtc ?? this.createdAtUtc,
      payloadJson: payloadJson ?? this.payloadJson,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (notificationId.present) {
      map['notification_id'] = Variable<String>(notificationId.value);
    }
    if (recipientId.present) {
      map['recipient_id'] = Variable<String>(recipientId.value);
    }
    if (isOutbox.present) {
      map['is_outbox'] = Variable<bool>(isOutbox.value);
    }
    if (dedupKey.present) {
      map['dedup_key'] = Variable<String>(dedupKey.value);
    }
    if (createdAtUtc.present) {
      map['created_at_utc'] = Variable<DateTime>(createdAtUtc.value);
    }
    if (payloadJson.present) {
      map['payload_json'] = Variable<String>(payloadJson.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('NotificationsTableCompanion(')
          ..write('notificationId: $notificationId, ')
          ..write('recipientId: $recipientId, ')
          ..write('isOutbox: $isOutbox, ')
          ..write('dedupKey: $dedupKey, ')
          ..write('createdAtUtc: $createdAtUtc, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $InterviewsTableTable extends InterviewsTable
    with TableInfo<$InterviewsTableTable, InterviewsTableData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $InterviewsTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _interviewIdMeta = const VerificationMeta(
    'interviewId',
  );
  @override
  late final GeneratedColumn<String> interviewId = GeneratedColumn<String>(
    'interview_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _applicationIdMeta = const VerificationMeta(
    'applicationId',
  );
  @override
  late final GeneratedColumn<String> applicationId = GeneratedColumn<String>(
    'application_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'),
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _payloadJsonMeta = const VerificationMeta(
    'payloadJson',
  );
  @override
  late final GeneratedColumn<String> payloadJson = GeneratedColumn<String>(
    'payload_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    interviewId,
    applicationId,
    status,
    payloadJson,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'interviews_table';
  @override
  VerificationContext validateIntegrity(
    Insertable<InterviewsTableData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('interview_id')) {
      context.handle(
        _interviewIdMeta,
        interviewId.isAcceptableOrUnknown(
          data['interview_id']!,
          _interviewIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_interviewIdMeta);
    }
    if (data.containsKey('application_id')) {
      context.handle(
        _applicationIdMeta,
        applicationId.isAcceptableOrUnknown(
          data['application_id']!,
          _applicationIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_applicationIdMeta);
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    } else if (isInserting) {
      context.missing(_statusMeta);
    }
    if (data.containsKey('payload_json')) {
      context.handle(
        _payloadJsonMeta,
        payloadJson.isAcceptableOrUnknown(
          data['payload_json']!,
          _payloadJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_payloadJsonMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {interviewId};
  @override
  InterviewsTableData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return InterviewsTableData(
      interviewId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}interview_id'],
      )!,
      applicationId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}application_id'],
      )!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      payloadJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload_json'],
      )!,
    );
  }

  @override
  $InterviewsTableTable createAlias(String alias) {
    return $InterviewsTableTable(attachedDatabase, alias);
  }
}

class InterviewsTableData extends DataClass
    implements Insertable<InterviewsTableData> {
  final String interviewId;
  final String applicationId;
  final String status;
  final String payloadJson;
  const InterviewsTableData({
    required this.interviewId,
    required this.applicationId,
    required this.status,
    required this.payloadJson,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['interview_id'] = Variable<String>(interviewId);
    map['application_id'] = Variable<String>(applicationId);
    map['status'] = Variable<String>(status);
    map['payload_json'] = Variable<String>(payloadJson);
    return map;
  }

  InterviewsTableCompanion toCompanion(bool nullToAbsent) {
    return InterviewsTableCompanion(
      interviewId: Value(interviewId),
      applicationId: Value(applicationId),
      status: Value(status),
      payloadJson: Value(payloadJson),
    );
  }

  factory InterviewsTableData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return InterviewsTableData(
      interviewId: serializer.fromJson<String>(json['interviewId']),
      applicationId: serializer.fromJson<String>(json['applicationId']),
      status: serializer.fromJson<String>(json['status']),
      payloadJson: serializer.fromJson<String>(json['payloadJson']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'interviewId': serializer.toJson<String>(interviewId),
      'applicationId': serializer.toJson<String>(applicationId),
      'status': serializer.toJson<String>(status),
      'payloadJson': serializer.toJson<String>(payloadJson),
    };
  }

  InterviewsTableData copyWith({
    String? interviewId,
    String? applicationId,
    String? status,
    String? payloadJson,
  }) => InterviewsTableData(
    interviewId: interviewId ?? this.interviewId,
    applicationId: applicationId ?? this.applicationId,
    status: status ?? this.status,
    payloadJson: payloadJson ?? this.payloadJson,
  );
  InterviewsTableData copyWithCompanion(InterviewsTableCompanion data) {
    return InterviewsTableData(
      interviewId: data.interviewId.present
          ? data.interviewId.value
          : this.interviewId,
      applicationId: data.applicationId.present
          ? data.applicationId.value
          : this.applicationId,
      status: data.status.present ? data.status.value : this.status,
      payloadJson: data.payloadJson.present
          ? data.payloadJson.value
          : this.payloadJson,
    );
  }

  @override
  String toString() {
    return (StringBuffer('InterviewsTableData(')
          ..write('interviewId: $interviewId, ')
          ..write('applicationId: $applicationId, ')
          ..write('status: $status, ')
          ..write('payloadJson: $payloadJson')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(interviewId, applicationId, status, payloadJson);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is InterviewsTableData &&
          other.interviewId == this.interviewId &&
          other.applicationId == this.applicationId &&
          other.status == this.status &&
          other.payloadJson == this.payloadJson);
}

class InterviewsTableCompanion extends UpdateCompanion<InterviewsTableData> {
  final Value<String> interviewId;
  final Value<String> applicationId;
  final Value<String> status;
  final Value<String> payloadJson;
  final Value<int> rowid;
  const InterviewsTableCompanion({
    this.interviewId = const Value.absent(),
    this.applicationId = const Value.absent(),
    this.status = const Value.absent(),
    this.payloadJson = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  InterviewsTableCompanion.insert({
    required String interviewId,
    required String applicationId,
    required String status,
    required String payloadJson,
    this.rowid = const Value.absent(),
  }) : interviewId = Value(interviewId),
       applicationId = Value(applicationId),
       status = Value(status),
       payloadJson = Value(payloadJson);
  static Insertable<InterviewsTableData> custom({
    Expression<String>? interviewId,
    Expression<String>? applicationId,
    Expression<String>? status,
    Expression<String>? payloadJson,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (interviewId != null) 'interview_id': interviewId,
      if (applicationId != null) 'application_id': applicationId,
      if (status != null) 'status': status,
      if (payloadJson != null) 'payload_json': payloadJson,
      if (rowid != null) 'rowid': rowid,
    });
  }

  InterviewsTableCompanion copyWith({
    Value<String>? interviewId,
    Value<String>? applicationId,
    Value<String>? status,
    Value<String>? payloadJson,
    Value<int>? rowid,
  }) {
    return InterviewsTableCompanion(
      interviewId: interviewId ?? this.interviewId,
      applicationId: applicationId ?? this.applicationId,
      status: status ?? this.status,
      payloadJson: payloadJson ?? this.payloadJson,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (interviewId.present) {
      map['interview_id'] = Variable<String>(interviewId.value);
    }
    if (applicationId.present) {
      map['application_id'] = Variable<String>(applicationId.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (payloadJson.present) {
      map['payload_json'] = Variable<String>(payloadJson.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('InterviewsTableCompanion(')
          ..write('interviewId: $interviewId, ')
          ..write('applicationId: $applicationId, ')
          ..write('status: $status, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $AuditEventsTableTable extends AuditEventsTable
    with TableInfo<$AuditEventsTableTable, AuditEventsTableData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AuditEventsTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _auditIdMeta = const VerificationMeta(
    'auditId',
  );
  @override
  late final GeneratedColumn<String> auditId = GeneratedColumn<String>(
    'audit_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _targetTypeMeta = const VerificationMeta(
    'targetType',
  );
  @override
  late final GeneratedColumn<String> targetType = GeneratedColumn<String>(
    'target_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _targetIdMeta = const VerificationMeta(
    'targetId',
  );
  @override
  late final GeneratedColumn<String> targetId = GeneratedColumn<String>(
    'target_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtUtcMeta = const VerificationMeta(
    'createdAtUtc',
  );
  @override
  late final GeneratedColumn<DateTime> createdAtUtc = GeneratedColumn<DateTime>(
    'created_at_utc',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _payloadJsonMeta = const VerificationMeta(
    'payloadJson',
  );
  @override
  late final GeneratedColumn<String> payloadJson = GeneratedColumn<String>(
    'payload_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    auditId,
    targetType,
    targetId,
    createdAtUtc,
    payloadJson,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'audit_events_table';
  @override
  VerificationContext validateIntegrity(
    Insertable<AuditEventsTableData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('audit_id')) {
      context.handle(
        _auditIdMeta,
        auditId.isAcceptableOrUnknown(data['audit_id']!, _auditIdMeta),
      );
    } else if (isInserting) {
      context.missing(_auditIdMeta);
    }
    if (data.containsKey('target_type')) {
      context.handle(
        _targetTypeMeta,
        targetType.isAcceptableOrUnknown(data['target_type']!, _targetTypeMeta),
      );
    } else if (isInserting) {
      context.missing(_targetTypeMeta);
    }
    if (data.containsKey('target_id')) {
      context.handle(
        _targetIdMeta,
        targetId.isAcceptableOrUnknown(data['target_id']!, _targetIdMeta),
      );
    } else if (isInserting) {
      context.missing(_targetIdMeta);
    }
    if (data.containsKey('created_at_utc')) {
      context.handle(
        _createdAtUtcMeta,
        createdAtUtc.isAcceptableOrUnknown(
          data['created_at_utc']!,
          _createdAtUtcMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_createdAtUtcMeta);
    }
    if (data.containsKey('payload_json')) {
      context.handle(
        _payloadJsonMeta,
        payloadJson.isAcceptableOrUnknown(
          data['payload_json']!,
          _payloadJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_payloadJsonMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {auditId};
  @override
  AuditEventsTableData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AuditEventsTableData(
      auditId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}audit_id'],
      )!,
      targetType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}target_type'],
      )!,
      targetId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}target_id'],
      )!,
      createdAtUtc: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at_utc'],
      )!,
      payloadJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload_json'],
      )!,
    );
  }

  @override
  $AuditEventsTableTable createAlias(String alias) {
    return $AuditEventsTableTable(attachedDatabase, alias);
  }
}

class AuditEventsTableData extends DataClass
    implements Insertable<AuditEventsTableData> {
  final String auditId;
  final String targetType;
  final String targetId;
  final DateTime createdAtUtc;
  final String payloadJson;
  const AuditEventsTableData({
    required this.auditId,
    required this.targetType,
    required this.targetId,
    required this.createdAtUtc,
    required this.payloadJson,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['audit_id'] = Variable<String>(auditId);
    map['target_type'] = Variable<String>(targetType);
    map['target_id'] = Variable<String>(targetId);
    map['created_at_utc'] = Variable<DateTime>(createdAtUtc);
    map['payload_json'] = Variable<String>(payloadJson);
    return map;
  }

  AuditEventsTableCompanion toCompanion(bool nullToAbsent) {
    return AuditEventsTableCompanion(
      auditId: Value(auditId),
      targetType: Value(targetType),
      targetId: Value(targetId),
      createdAtUtc: Value(createdAtUtc),
      payloadJson: Value(payloadJson),
    );
  }

  factory AuditEventsTableData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AuditEventsTableData(
      auditId: serializer.fromJson<String>(json['auditId']),
      targetType: serializer.fromJson<String>(json['targetType']),
      targetId: serializer.fromJson<String>(json['targetId']),
      createdAtUtc: serializer.fromJson<DateTime>(json['createdAtUtc']),
      payloadJson: serializer.fromJson<String>(json['payloadJson']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'auditId': serializer.toJson<String>(auditId),
      'targetType': serializer.toJson<String>(targetType),
      'targetId': serializer.toJson<String>(targetId),
      'createdAtUtc': serializer.toJson<DateTime>(createdAtUtc),
      'payloadJson': serializer.toJson<String>(payloadJson),
    };
  }

  AuditEventsTableData copyWith({
    String? auditId,
    String? targetType,
    String? targetId,
    DateTime? createdAtUtc,
    String? payloadJson,
  }) => AuditEventsTableData(
    auditId: auditId ?? this.auditId,
    targetType: targetType ?? this.targetType,
    targetId: targetId ?? this.targetId,
    createdAtUtc: createdAtUtc ?? this.createdAtUtc,
    payloadJson: payloadJson ?? this.payloadJson,
  );
  AuditEventsTableData copyWithCompanion(AuditEventsTableCompanion data) {
    return AuditEventsTableData(
      auditId: data.auditId.present ? data.auditId.value : this.auditId,
      targetType: data.targetType.present
          ? data.targetType.value
          : this.targetType,
      targetId: data.targetId.present ? data.targetId.value : this.targetId,
      createdAtUtc: data.createdAtUtc.present
          ? data.createdAtUtc.value
          : this.createdAtUtc,
      payloadJson: data.payloadJson.present
          ? data.payloadJson.value
          : this.payloadJson,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AuditEventsTableData(')
          ..write('auditId: $auditId, ')
          ..write('targetType: $targetType, ')
          ..write('targetId: $targetId, ')
          ..write('createdAtUtc: $createdAtUtc, ')
          ..write('payloadJson: $payloadJson')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(auditId, targetType, targetId, createdAtUtc, payloadJson);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AuditEventsTableData &&
          other.auditId == this.auditId &&
          other.targetType == this.targetType &&
          other.targetId == this.targetId &&
          other.createdAtUtc == this.createdAtUtc &&
          other.payloadJson == this.payloadJson);
}

class AuditEventsTableCompanion extends UpdateCompanion<AuditEventsTableData> {
  final Value<String> auditId;
  final Value<String> targetType;
  final Value<String> targetId;
  final Value<DateTime> createdAtUtc;
  final Value<String> payloadJson;
  final Value<int> rowid;
  const AuditEventsTableCompanion({
    this.auditId = const Value.absent(),
    this.targetType = const Value.absent(),
    this.targetId = const Value.absent(),
    this.createdAtUtc = const Value.absent(),
    this.payloadJson = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  AuditEventsTableCompanion.insert({
    required String auditId,
    required String targetType,
    required String targetId,
    required DateTime createdAtUtc,
    required String payloadJson,
    this.rowid = const Value.absent(),
  }) : auditId = Value(auditId),
       targetType = Value(targetType),
       targetId = Value(targetId),
       createdAtUtc = Value(createdAtUtc),
       payloadJson = Value(payloadJson);
  static Insertable<AuditEventsTableData> custom({
    Expression<String>? auditId,
    Expression<String>? targetType,
    Expression<String>? targetId,
    Expression<DateTime>? createdAtUtc,
    Expression<String>? payloadJson,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (auditId != null) 'audit_id': auditId,
      if (targetType != null) 'target_type': targetType,
      if (targetId != null) 'target_id': targetId,
      if (createdAtUtc != null) 'created_at_utc': createdAtUtc,
      if (payloadJson != null) 'payload_json': payloadJson,
      if (rowid != null) 'rowid': rowid,
    });
  }

  AuditEventsTableCompanion copyWith({
    Value<String>? auditId,
    Value<String>? targetType,
    Value<String>? targetId,
    Value<DateTime>? createdAtUtc,
    Value<String>? payloadJson,
    Value<int>? rowid,
  }) {
    return AuditEventsTableCompanion(
      auditId: auditId ?? this.auditId,
      targetType: targetType ?? this.targetType,
      targetId: targetId ?? this.targetId,
      createdAtUtc: createdAtUtc ?? this.createdAtUtc,
      payloadJson: payloadJson ?? this.payloadJson,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (auditId.present) {
      map['audit_id'] = Variable<String>(auditId.value);
    }
    if (targetType.present) {
      map['target_type'] = Variable<String>(targetType.value);
    }
    if (targetId.present) {
      map['target_id'] = Variable<String>(targetId.value);
    }
    if (createdAtUtc.present) {
      map['created_at_utc'] = Variable<DateTime>(createdAtUtc.value);
    }
    if (payloadJson.present) {
      map['payload_json'] = Variable<String>(payloadJson.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AuditEventsTableCompanion(')
          ..write('auditId: $auditId, ')
          ..write('targetType: $targetType, ')
          ..write('targetId: $targetId, ')
          ..write('createdAtUtc: $createdAtUtc, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $IdempotencyLedgerTableTable extends IdempotencyLedgerTable
    with TableInfo<$IdempotencyLedgerTableTable, IdempotencyLedgerTableData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $IdempotencyLedgerTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _actorIdMeta = const VerificationMeta(
    'actorId',
  );
  @override
  late final GeneratedColumn<String> actorId = GeneratedColumn<String>(
    'actor_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _operationMeta = const VerificationMeta(
    'operation',
  );
  @override
  late final GeneratedColumn<String> operation = GeneratedColumn<String>(
    'operation',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _requestIdMeta = const VerificationMeta(
    'requestId',
  );
  @override
  late final GeneratedColumn<String> requestId = GeneratedColumn<String>(
    'request_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _responseJsonMeta = const VerificationMeta(
    'responseJson',
  );
  @override
  late final GeneratedColumn<String> responseJson = GeneratedColumn<String>(
    'response_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtUtcMeta = const VerificationMeta(
    'createdAtUtc',
  );
  @override
  late final GeneratedColumn<DateTime> createdAtUtc = GeneratedColumn<DateTime>(
    'created_at_utc',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    actorId,
    operation,
    requestId,
    responseJson,
    createdAtUtc,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'idempotency_ledger_table';
  @override
  VerificationContext validateIntegrity(
    Insertable<IdempotencyLedgerTableData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('actor_id')) {
      context.handle(
        _actorIdMeta,
        actorId.isAcceptableOrUnknown(data['actor_id']!, _actorIdMeta),
      );
    } else if (isInserting) {
      context.missing(_actorIdMeta);
    }
    if (data.containsKey('operation')) {
      context.handle(
        _operationMeta,
        operation.isAcceptableOrUnknown(data['operation']!, _operationMeta),
      );
    } else if (isInserting) {
      context.missing(_operationMeta);
    }
    if (data.containsKey('request_id')) {
      context.handle(
        _requestIdMeta,
        requestId.isAcceptableOrUnknown(data['request_id']!, _requestIdMeta),
      );
    } else if (isInserting) {
      context.missing(_requestIdMeta);
    }
    if (data.containsKey('response_json')) {
      context.handle(
        _responseJsonMeta,
        responseJson.isAcceptableOrUnknown(
          data['response_json']!,
          _responseJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_responseJsonMeta);
    }
    if (data.containsKey('created_at_utc')) {
      context.handle(
        _createdAtUtcMeta,
        createdAtUtc.isAcceptableOrUnknown(
          data['created_at_utc']!,
          _createdAtUtcMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_createdAtUtcMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {actorId, operation, requestId};
  @override
  IdempotencyLedgerTableData map(
    Map<String, dynamic> data, {
    String? tablePrefix,
  }) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return IdempotencyLedgerTableData(
      actorId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}actor_id'],
      )!,
      operation: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}operation'],
      )!,
      requestId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}request_id'],
      )!,
      responseJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}response_json'],
      )!,
      createdAtUtc: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at_utc'],
      )!,
    );
  }

  @override
  $IdempotencyLedgerTableTable createAlias(String alias) {
    return $IdempotencyLedgerTableTable(attachedDatabase, alias);
  }
}

class IdempotencyLedgerTableData extends DataClass
    implements Insertable<IdempotencyLedgerTableData> {
  final String actorId;
  final String operation;
  final String requestId;
  final String responseJson;
  final DateTime createdAtUtc;
  const IdempotencyLedgerTableData({
    required this.actorId,
    required this.operation,
    required this.requestId,
    required this.responseJson,
    required this.createdAtUtc,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['actor_id'] = Variable<String>(actorId);
    map['operation'] = Variable<String>(operation);
    map['request_id'] = Variable<String>(requestId);
    map['response_json'] = Variable<String>(responseJson);
    map['created_at_utc'] = Variable<DateTime>(createdAtUtc);
    return map;
  }

  IdempotencyLedgerTableCompanion toCompanion(bool nullToAbsent) {
    return IdempotencyLedgerTableCompanion(
      actorId: Value(actorId),
      operation: Value(operation),
      requestId: Value(requestId),
      responseJson: Value(responseJson),
      createdAtUtc: Value(createdAtUtc),
    );
  }

  factory IdempotencyLedgerTableData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return IdempotencyLedgerTableData(
      actorId: serializer.fromJson<String>(json['actorId']),
      operation: serializer.fromJson<String>(json['operation']),
      requestId: serializer.fromJson<String>(json['requestId']),
      responseJson: serializer.fromJson<String>(json['responseJson']),
      createdAtUtc: serializer.fromJson<DateTime>(json['createdAtUtc']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'actorId': serializer.toJson<String>(actorId),
      'operation': serializer.toJson<String>(operation),
      'requestId': serializer.toJson<String>(requestId),
      'responseJson': serializer.toJson<String>(responseJson),
      'createdAtUtc': serializer.toJson<DateTime>(createdAtUtc),
    };
  }

  IdempotencyLedgerTableData copyWith({
    String? actorId,
    String? operation,
    String? requestId,
    String? responseJson,
    DateTime? createdAtUtc,
  }) => IdempotencyLedgerTableData(
    actorId: actorId ?? this.actorId,
    operation: operation ?? this.operation,
    requestId: requestId ?? this.requestId,
    responseJson: responseJson ?? this.responseJson,
    createdAtUtc: createdAtUtc ?? this.createdAtUtc,
  );
  IdempotencyLedgerTableData copyWithCompanion(
    IdempotencyLedgerTableCompanion data,
  ) {
    return IdempotencyLedgerTableData(
      actorId: data.actorId.present ? data.actorId.value : this.actorId,
      operation: data.operation.present ? data.operation.value : this.operation,
      requestId: data.requestId.present ? data.requestId.value : this.requestId,
      responseJson: data.responseJson.present
          ? data.responseJson.value
          : this.responseJson,
      createdAtUtc: data.createdAtUtc.present
          ? data.createdAtUtc.value
          : this.createdAtUtc,
    );
  }

  @override
  String toString() {
    return (StringBuffer('IdempotencyLedgerTableData(')
          ..write('actorId: $actorId, ')
          ..write('operation: $operation, ')
          ..write('requestId: $requestId, ')
          ..write('responseJson: $responseJson, ')
          ..write('createdAtUtc: $createdAtUtc')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(actorId, operation, requestId, responseJson, createdAtUtc);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is IdempotencyLedgerTableData &&
          other.actorId == this.actorId &&
          other.operation == this.operation &&
          other.requestId == this.requestId &&
          other.responseJson == this.responseJson &&
          other.createdAtUtc == this.createdAtUtc);
}

class IdempotencyLedgerTableCompanion
    extends UpdateCompanion<IdempotencyLedgerTableData> {
  final Value<String> actorId;
  final Value<String> operation;
  final Value<String> requestId;
  final Value<String> responseJson;
  final Value<DateTime> createdAtUtc;
  final Value<int> rowid;
  const IdempotencyLedgerTableCompanion({
    this.actorId = const Value.absent(),
    this.operation = const Value.absent(),
    this.requestId = const Value.absent(),
    this.responseJson = const Value.absent(),
    this.createdAtUtc = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  IdempotencyLedgerTableCompanion.insert({
    required String actorId,
    required String operation,
    required String requestId,
    required String responseJson,
    required DateTime createdAtUtc,
    this.rowid = const Value.absent(),
  }) : actorId = Value(actorId),
       operation = Value(operation),
       requestId = Value(requestId),
       responseJson = Value(responseJson),
       createdAtUtc = Value(createdAtUtc);
  static Insertable<IdempotencyLedgerTableData> custom({
    Expression<String>? actorId,
    Expression<String>? operation,
    Expression<String>? requestId,
    Expression<String>? responseJson,
    Expression<DateTime>? createdAtUtc,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (actorId != null) 'actor_id': actorId,
      if (operation != null) 'operation': operation,
      if (requestId != null) 'request_id': requestId,
      if (responseJson != null) 'response_json': responseJson,
      if (createdAtUtc != null) 'created_at_utc': createdAtUtc,
      if (rowid != null) 'rowid': rowid,
    });
  }

  IdempotencyLedgerTableCompanion copyWith({
    Value<String>? actorId,
    Value<String>? operation,
    Value<String>? requestId,
    Value<String>? responseJson,
    Value<DateTime>? createdAtUtc,
    Value<int>? rowid,
  }) {
    return IdempotencyLedgerTableCompanion(
      actorId: actorId ?? this.actorId,
      operation: operation ?? this.operation,
      requestId: requestId ?? this.requestId,
      responseJson: responseJson ?? this.responseJson,
      createdAtUtc: createdAtUtc ?? this.createdAtUtc,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (actorId.present) {
      map['actor_id'] = Variable<String>(actorId.value);
    }
    if (operation.present) {
      map['operation'] = Variable<String>(operation.value);
    }
    if (requestId.present) {
      map['request_id'] = Variable<String>(requestId.value);
    }
    if (responseJson.present) {
      map['response_json'] = Variable<String>(responseJson.value);
    }
    if (createdAtUtc.present) {
      map['created_at_utc'] = Variable<DateTime>(createdAtUtc.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('IdempotencyLedgerTableCompanion(')
          ..write('actorId: $actorId, ')
          ..write('operation: $operation, ')
          ..write('requestId: $requestId, ')
          ..write('responseJson: $responseJson, ')
          ..write('createdAtUtc: $createdAtUtc, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $DemoMetaTableTable extends DemoMetaTable
    with TableInfo<$DemoMetaTableTable, DemoMetaTableData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DemoMetaTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
    'key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _valueMeta = const VerificationMeta('value');
  @override
  late final GeneratedColumn<String> value = GeneratedColumn<String>(
    'value',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [key, value];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'demo_meta_table';
  @override
  VerificationContext validateIntegrity(
    Insertable<DemoMetaTableData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('key')) {
      context.handle(
        _keyMeta,
        key.isAcceptableOrUnknown(data['key']!, _keyMeta),
      );
    } else if (isInserting) {
      context.missing(_keyMeta);
    }
    if (data.containsKey('value')) {
      context.handle(
        _valueMeta,
        value.isAcceptableOrUnknown(data['value']!, _valueMeta),
      );
    } else if (isInserting) {
      context.missing(_valueMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {key};
  @override
  DemoMetaTableData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DemoMetaTableData(
      key: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}key'],
      )!,
      value: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}value'],
      )!,
    );
  }

  @override
  $DemoMetaTableTable createAlias(String alias) {
    return $DemoMetaTableTable(attachedDatabase, alias);
  }
}

class DemoMetaTableData extends DataClass
    implements Insertable<DemoMetaTableData> {
  final String key;
  final String value;
  const DemoMetaTableData({required this.key, required this.value});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    map['value'] = Variable<String>(value);
    return map;
  }

  DemoMetaTableCompanion toCompanion(bool nullToAbsent) {
    return DemoMetaTableCompanion(key: Value(key), value: Value(value));
  }

  factory DemoMetaTableData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DemoMetaTableData(
      key: serializer.fromJson<String>(json['key']),
      value: serializer.fromJson<String>(json['value']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'key': serializer.toJson<String>(key),
      'value': serializer.toJson<String>(value),
    };
  }

  DemoMetaTableData copyWith({String? key, String? value}) =>
      DemoMetaTableData(key: key ?? this.key, value: value ?? this.value);
  DemoMetaTableData copyWithCompanion(DemoMetaTableCompanion data) {
    return DemoMetaTableData(
      key: data.key.present ? data.key.value : this.key,
      value: data.value.present ? data.value.value : this.value,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DemoMetaTableData(')
          ..write('key: $key, ')
          ..write('value: $value')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(key, value);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DemoMetaTableData &&
          other.key == this.key &&
          other.value == this.value);
}

class DemoMetaTableCompanion extends UpdateCompanion<DemoMetaTableData> {
  final Value<String> key;
  final Value<String> value;
  final Value<int> rowid;
  const DemoMetaTableCompanion({
    this.key = const Value.absent(),
    this.value = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  DemoMetaTableCompanion.insert({
    required String key,
    required String value,
    this.rowid = const Value.absent(),
  }) : key = Value(key),
       value = Value(value);
  static Insertable<DemoMetaTableData> custom({
    Expression<String>? key,
    Expression<String>? value,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (key != null) 'key': key,
      if (value != null) 'value': value,
      if (rowid != null) 'rowid': rowid,
    });
  }

  DemoMetaTableCompanion copyWith({
    Value<String>? key,
    Value<String>? value,
    Value<int>? rowid,
  }) {
    return DemoMetaTableCompanion(
      key: key ?? this.key,
      value: value ?? this.value,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (key.present) {
      map['key'] = Variable<String>(key.value);
    }
    if (value.present) {
      map['value'] = Variable<String>(value.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DemoMetaTableCompanion(')
          ..write('key: $key, ')
          ..write('value: $value, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$DemoDatabase extends GeneratedDatabase {
  _$DemoDatabase(QueryExecutor e) : super(e);
  $DemoDatabaseManager get managers => $DemoDatabaseManager(this);
  late final $JobsTableTable jobsTable = $JobsTableTable(this);
  late final $ApplicationDraftsTableTable applicationDraftsTable =
      $ApplicationDraftsTableTable(this);
  late final $ApplicationsTableTable applicationsTable =
      $ApplicationsTableTable(this);
  late final $CvDocumentsTableTable cvDocumentsTable = $CvDocumentsTableTable(
    this,
  );
  late final $CvInsightsTableTable cvInsightsTable = $CvInsightsTableTable(
    this,
  );
  late final $DecisionsTableTable decisionsTable = $DecisionsTableTable(this);
  late final $QuestionsTableTable questionsTable = $QuestionsTableTable(this);
  late final $AssessmentsTableTable assessmentsTable = $AssessmentsTableTable(
    this,
  );
  late final $AssessmentSnapshotsTableTable assessmentSnapshotsTable =
      $AssessmentSnapshotsTableTable(this);
  late final $MonitoringPoliciesTableTable monitoringPoliciesTable =
      $MonitoringPoliciesTableTable(this);
  late final $InvitationsTableTable invitationsTable = $InvitationsTableTable(
    this,
  );
  late final $AttemptsTableTable attemptsTable = $AttemptsTableTable(this);
  late final $AnswerDraftsTableTable answerDraftsTable =
      $AnswerDraftsTableTable(this);
  late final $ExamResultsTableTable examResultsTable = $ExamResultsTableTable(
    this,
  );
  late final $IntegrityEventsTableTable integrityEventsTable =
      $IntegrityEventsTableTable(this);
  late final $IncidentReviewsTableTable incidentReviewsTable =
      $IncidentReviewsTableTable(this);
  late final $NotificationsTableTable notificationsTable =
      $NotificationsTableTable(this);
  late final $InterviewsTableTable interviewsTable = $InterviewsTableTable(
    this,
  );
  late final $AuditEventsTableTable auditEventsTable = $AuditEventsTableTable(
    this,
  );
  late final $IdempotencyLedgerTableTable idempotencyLedgerTable =
      $IdempotencyLedgerTableTable(this);
  late final $DemoMetaTableTable demoMetaTable = $DemoMetaTableTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    jobsTable,
    applicationDraftsTable,
    applicationsTable,
    cvDocumentsTable,
    cvInsightsTable,
    decisionsTable,
    questionsTable,
    assessmentsTable,
    assessmentSnapshotsTable,
    monitoringPoliciesTable,
    invitationsTable,
    attemptsTable,
    answerDraftsTable,
    examResultsTable,
    integrityEventsTable,
    incidentReviewsTable,
    notificationsTable,
    interviewsTable,
    auditEventsTable,
    idempotencyLedgerTable,
    demoMetaTable,
  ];
}

typedef $$JobsTableTableCreateCompanionBuilder = JobsTableCompanion Function({
  required String jobId,
  required String organizationId,
  required String status,
  required String category,
  required int version,
  required String payloadJson,
  required DateTime updatedAtUtc,
  Value<int> rowid,
});
typedef $$JobsTableTableUpdateCompanionBuilder = JobsTableCompanion Function({
  Value<String> jobId,
  Value<String> organizationId,
  Value<String> status,
  Value<String> category,
  Value<int> version,
  Value<String> payloadJson,
  Value<DateTime> updatedAtUtc,
  Value<int> rowid,
});

class $$JobsTableTableFilterComposer
    extends Composer<_$DemoDatabase, $JobsTableTable> {
  $$JobsTableTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get jobId => $composableBuilder(
    column: $table.jobId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get organizationId => $composableBuilder(
    column: $table.organizationId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAtUtc => $composableBuilder(
    column: $table.updatedAtUtc,
    builder: (column) => ColumnFilters(column),
  );
}

class $$JobsTableTableOrderingComposer
    extends Composer<_$DemoDatabase, $JobsTableTable> {
  $$JobsTableTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get jobId => $composableBuilder(
    column: $table.jobId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get organizationId => $composableBuilder(
    column: $table.organizationId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAtUtc => $composableBuilder(
    column: $table.updatedAtUtc,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$JobsTableTableAnnotationComposer
    extends Composer<_$DemoDatabase, $JobsTableTable> {
  $$JobsTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get jobId =>
      $composableBuilder(column: $table.jobId, builder: (column) => column);

  GeneratedColumn<String> get organizationId => $composableBuilder(
    column: $table.organizationId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get category =>
      $composableBuilder(column: $table.category, builder: (column) => column);

  GeneratedColumn<int> get version =>
      $composableBuilder(column: $table.version, builder: (column) => column);

  GeneratedColumn<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get updatedAtUtc => $composableBuilder(
    column: $table.updatedAtUtc,
    builder: (column) => column,
  );
}

class $$JobsTableTableTableManager
    extends
        RootTableManager<
          _$DemoDatabase,
          $JobsTableTable,
          JobsTableData,
          $$JobsTableTableFilterComposer,
          $$JobsTableTableOrderingComposer,
          $$JobsTableTableAnnotationComposer,
          $$JobsTableTableCreateCompanionBuilder,
          $$JobsTableTableUpdateCompanionBuilder,
          (
            JobsTableData,
            BaseReferences<_$DemoDatabase, $JobsTableTable, JobsTableData>,
          ),
          JobsTableData,
          PrefetchHooks Function()
        > {
  $$JobsTableTableTableManager(_$DemoDatabase db, $JobsTableTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$JobsTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$JobsTableTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$JobsTableTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> jobId = const Value.absent(),
                Value<String> organizationId = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<String> category = const Value.absent(),
                Value<int> version = const Value.absent(),
                Value<String> payloadJson = const Value.absent(),
                Value<DateTime> updatedAtUtc = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => JobsTableCompanion(
                jobId: jobId,
                organizationId: organizationId,
                status: status,
                category: category,
                version: version,
                payloadJson: payloadJson,
                updatedAtUtc: updatedAtUtc,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String jobId,
                required String organizationId,
                required String status,
                required String category,
                required int version,
                required String payloadJson,
                required DateTime updatedAtUtc,
                Value<int> rowid = const Value.absent(),
              }) => JobsTableCompanion.insert(
                jobId: jobId,
                organizationId: organizationId,
                status: status,
                category: category,
                version: version,
                payloadJson: payloadJson,
                updatedAtUtc: updatedAtUtc,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$JobsTableTable, JobsTableData>(table),
                  BaseReferences<
                    _$DemoDatabase,
                    $JobsTableTable,
                    JobsTableData
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$JobsTableTableProcessedTableManager =
    ProcessedTableManager<
      _$DemoDatabase,
      $JobsTableTable,
      JobsTableData,
      $$JobsTableTableFilterComposer,
      $$JobsTableTableOrderingComposer,
      $$JobsTableTableAnnotationComposer,
      $$JobsTableTableCreateCompanionBuilder,
      $$JobsTableTableUpdateCompanionBuilder,
      (
        JobsTableData,
        BaseReferences<_$DemoDatabase, $JobsTableTable, JobsTableData>,
      ),
      JobsTableData,
      PrefetchHooks Function()
    >;
typedef $$ApplicationDraftsTableTableCreateCompanionBuilder =
    ApplicationDraftsTableCompanion Function({
      required String candidateId,
      required String jobId,
      required String payloadJson,
      required DateTime updatedAtUtc,
      Value<int> rowid,
    });
typedef $$ApplicationDraftsTableTableUpdateCompanionBuilder =
    ApplicationDraftsTableCompanion Function({
      Value<String> candidateId,
      Value<String> jobId,
      Value<String> payloadJson,
      Value<DateTime> updatedAtUtc,
      Value<int> rowid,
    });

class $$ApplicationDraftsTableTableFilterComposer
    extends Composer<_$DemoDatabase, $ApplicationDraftsTableTable> {
  $$ApplicationDraftsTableTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get candidateId => $composableBuilder(
    column: $table.candidateId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get jobId => $composableBuilder(
    column: $table.jobId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAtUtc => $composableBuilder(
    column: $table.updatedAtUtc,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ApplicationDraftsTableTableOrderingComposer
    extends Composer<_$DemoDatabase, $ApplicationDraftsTableTable> {
  $$ApplicationDraftsTableTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get candidateId => $composableBuilder(
    column: $table.candidateId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get jobId => $composableBuilder(
    column: $table.jobId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAtUtc => $composableBuilder(
    column: $table.updatedAtUtc,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ApplicationDraftsTableTableAnnotationComposer
    extends Composer<_$DemoDatabase, $ApplicationDraftsTableTable> {
  $$ApplicationDraftsTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get candidateId => $composableBuilder(
    column: $table.candidateId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get jobId =>
      $composableBuilder(column: $table.jobId, builder: (column) => column);

  GeneratedColumn<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get updatedAtUtc => $composableBuilder(
    column: $table.updatedAtUtc,
    builder: (column) => column,
  );
}

class $$ApplicationDraftsTableTableTableManager
    extends
        RootTableManager<
          _$DemoDatabase,
          $ApplicationDraftsTableTable,
          ApplicationDraftsTableData,
          $$ApplicationDraftsTableTableFilterComposer,
          $$ApplicationDraftsTableTableOrderingComposer,
          $$ApplicationDraftsTableTableAnnotationComposer,
          $$ApplicationDraftsTableTableCreateCompanionBuilder,
          $$ApplicationDraftsTableTableUpdateCompanionBuilder,
          (
            ApplicationDraftsTableData,
            BaseReferences<
              _$DemoDatabase,
              $ApplicationDraftsTableTable,
              ApplicationDraftsTableData
            >,
          ),
          ApplicationDraftsTableData,
          PrefetchHooks Function()
        > {
  $$ApplicationDraftsTableTableTableManager(
    _$DemoDatabase db,
    $ApplicationDraftsTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ApplicationDraftsTableTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$ApplicationDraftsTableTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$ApplicationDraftsTableTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> candidateId = const Value.absent(),
                Value<String> jobId = const Value.absent(),
                Value<String> payloadJson = const Value.absent(),
                Value<DateTime> updatedAtUtc = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ApplicationDraftsTableCompanion(
                candidateId: candidateId,
                jobId: jobId,
                payloadJson: payloadJson,
                updatedAtUtc: updatedAtUtc,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String candidateId,
                required String jobId,
                required String payloadJson,
                required DateTime updatedAtUtc,
                Value<int> rowid = const Value.absent(),
              }) => ApplicationDraftsTableCompanion.insert(
                candidateId: candidateId,
                jobId: jobId,
                payloadJson: payloadJson,
                updatedAtUtc: updatedAtUtc,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<
                    $ApplicationDraftsTableTable,
                    ApplicationDraftsTableData
                  >(table),
                  BaseReferences<
                    _$DemoDatabase,
                    $ApplicationDraftsTableTable,
                    ApplicationDraftsTableData
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ApplicationDraftsTableTableProcessedTableManager =
    ProcessedTableManager<
      _$DemoDatabase,
      $ApplicationDraftsTableTable,
      ApplicationDraftsTableData,
      $$ApplicationDraftsTableTableFilterComposer,
      $$ApplicationDraftsTableTableOrderingComposer,
      $$ApplicationDraftsTableTableAnnotationComposer,
      $$ApplicationDraftsTableTableCreateCompanionBuilder,
      $$ApplicationDraftsTableTableUpdateCompanionBuilder,
      (
        ApplicationDraftsTableData,
        BaseReferences<
          _$DemoDatabase,
          $ApplicationDraftsTableTable,
          ApplicationDraftsTableData
        >,
      ),
      ApplicationDraftsTableData,
      PrefetchHooks Function()
    >;
typedef $$ApplicationsTableTableCreateCompanionBuilder =
    ApplicationsTableCompanion Function({
      required String applicationId,
      required String jobId,
      required String candidateId,
      required String status,
      required int version,
      required String payloadJson,
      required DateTime updatedAtUtc,
      Value<int> rowid,
    });
typedef $$ApplicationsTableTableUpdateCompanionBuilder =
    ApplicationsTableCompanion Function({
      Value<String> applicationId,
      Value<String> jobId,
      Value<String> candidateId,
      Value<String> status,
      Value<int> version,
      Value<String> payloadJson,
      Value<DateTime> updatedAtUtc,
      Value<int> rowid,
    });

class $$ApplicationsTableTableFilterComposer
    extends Composer<_$DemoDatabase, $ApplicationsTableTable> {
  $$ApplicationsTableTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get applicationId => $composableBuilder(
    column: $table.applicationId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get jobId => $composableBuilder(
    column: $table.jobId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get candidateId => $composableBuilder(
    column: $table.candidateId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAtUtc => $composableBuilder(
    column: $table.updatedAtUtc,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ApplicationsTableTableOrderingComposer
    extends Composer<_$DemoDatabase, $ApplicationsTableTable> {
  $$ApplicationsTableTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get applicationId => $composableBuilder(
    column: $table.applicationId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get jobId => $composableBuilder(
    column: $table.jobId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get candidateId => $composableBuilder(
    column: $table.candidateId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAtUtc => $composableBuilder(
    column: $table.updatedAtUtc,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ApplicationsTableTableAnnotationComposer
    extends Composer<_$DemoDatabase, $ApplicationsTableTable> {
  $$ApplicationsTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get applicationId => $composableBuilder(
    column: $table.applicationId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get jobId =>
      $composableBuilder(column: $table.jobId, builder: (column) => column);

  GeneratedColumn<String> get candidateId => $composableBuilder(
    column: $table.candidateId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<int> get version =>
      $composableBuilder(column: $table.version, builder: (column) => column);

  GeneratedColumn<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get updatedAtUtc => $composableBuilder(
    column: $table.updatedAtUtc,
    builder: (column) => column,
  );
}

class $$ApplicationsTableTableTableManager
    extends
        RootTableManager<
          _$DemoDatabase,
          $ApplicationsTableTable,
          ApplicationsTableData,
          $$ApplicationsTableTableFilterComposer,
          $$ApplicationsTableTableOrderingComposer,
          $$ApplicationsTableTableAnnotationComposer,
          $$ApplicationsTableTableCreateCompanionBuilder,
          $$ApplicationsTableTableUpdateCompanionBuilder,
          (
            ApplicationsTableData,
            BaseReferences<
              _$DemoDatabase,
              $ApplicationsTableTable,
              ApplicationsTableData
            >,
          ),
          ApplicationsTableData,
          PrefetchHooks Function()
        > {
  $$ApplicationsTableTableTableManager(
    _$DemoDatabase db,
    $ApplicationsTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ApplicationsTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ApplicationsTableTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ApplicationsTableTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> applicationId = const Value.absent(),
                Value<String> jobId = const Value.absent(),
                Value<String> candidateId = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<int> version = const Value.absent(),
                Value<String> payloadJson = const Value.absent(),
                Value<DateTime> updatedAtUtc = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ApplicationsTableCompanion(
                applicationId: applicationId,
                jobId: jobId,
                candidateId: candidateId,
                status: status,
                version: version,
                payloadJson: payloadJson,
                updatedAtUtc: updatedAtUtc,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String applicationId,
                required String jobId,
                required String candidateId,
                required String status,
                required int version,
                required String payloadJson,
                required DateTime updatedAtUtc,
                Value<int> rowid = const Value.absent(),
              }) => ApplicationsTableCompanion.insert(
                applicationId: applicationId,
                jobId: jobId,
                candidateId: candidateId,
                status: status,
                version: version,
                payloadJson: payloadJson,
                updatedAtUtc: updatedAtUtc,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ApplicationsTableTable, ApplicationsTableData>(
                    table,
                  ),
                  BaseReferences<
                    _$DemoDatabase,
                    $ApplicationsTableTable,
                    ApplicationsTableData
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ApplicationsTableTableProcessedTableManager =
    ProcessedTableManager<
      _$DemoDatabase,
      $ApplicationsTableTable,
      ApplicationsTableData,
      $$ApplicationsTableTableFilterComposer,
      $$ApplicationsTableTableOrderingComposer,
      $$ApplicationsTableTableAnnotationComposer,
      $$ApplicationsTableTableCreateCompanionBuilder,
      $$ApplicationsTableTableUpdateCompanionBuilder,
      (
        ApplicationsTableData,
        BaseReferences<
          _$DemoDatabase,
          $ApplicationsTableTable,
          ApplicationsTableData
        >,
      ),
      ApplicationsTableData,
      PrefetchHooks Function()
    >;
typedef $$CvDocumentsTableTableCreateCompanionBuilder =
    CvDocumentsTableCompanion Function({
      required String documentId,
      required String applicationId,
      required int version,
      required String processingState,
      required String payloadJson,
      Value<int> rowid,
    });
typedef $$CvDocumentsTableTableUpdateCompanionBuilder =
    CvDocumentsTableCompanion Function({
      Value<String> documentId,
      Value<String> applicationId,
      Value<int> version,
      Value<String> processingState,
      Value<String> payloadJson,
      Value<int> rowid,
    });

class $$CvDocumentsTableTableFilterComposer
    extends Composer<_$DemoDatabase, $CvDocumentsTableTable> {
  $$CvDocumentsTableTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get documentId => $composableBuilder(
    column: $table.documentId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get applicationId => $composableBuilder(
    column: $table.applicationId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get processingState => $composableBuilder(
    column: $table.processingState,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CvDocumentsTableTableOrderingComposer
    extends Composer<_$DemoDatabase, $CvDocumentsTableTable> {
  $$CvDocumentsTableTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get documentId => $composableBuilder(
    column: $table.documentId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get applicationId => $composableBuilder(
    column: $table.applicationId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get processingState => $composableBuilder(
    column: $table.processingState,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CvDocumentsTableTableAnnotationComposer
    extends Composer<_$DemoDatabase, $CvDocumentsTableTable> {
  $$CvDocumentsTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get documentId => $composableBuilder(
    column: $table.documentId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get applicationId => $composableBuilder(
    column: $table.applicationId,
    builder: (column) => column,
  );

  GeneratedColumn<int> get version =>
      $composableBuilder(column: $table.version, builder: (column) => column);

  GeneratedColumn<String> get processingState => $composableBuilder(
    column: $table.processingState,
    builder: (column) => column,
  );

  GeneratedColumn<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => column,
  );
}

class $$CvDocumentsTableTableTableManager
    extends
        RootTableManager<
          _$DemoDatabase,
          $CvDocumentsTableTable,
          CvDocumentsTableData,
          $$CvDocumentsTableTableFilterComposer,
          $$CvDocumentsTableTableOrderingComposer,
          $$CvDocumentsTableTableAnnotationComposer,
          $$CvDocumentsTableTableCreateCompanionBuilder,
          $$CvDocumentsTableTableUpdateCompanionBuilder,
          (
            CvDocumentsTableData,
            BaseReferences<
              _$DemoDatabase,
              $CvDocumentsTableTable,
              CvDocumentsTableData
            >,
          ),
          CvDocumentsTableData,
          PrefetchHooks Function()
        > {
  $$CvDocumentsTableTableTableManager(
    _$DemoDatabase db,
    $CvDocumentsTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CvDocumentsTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CvDocumentsTableTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CvDocumentsTableTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> documentId = const Value.absent(),
                Value<String> applicationId = const Value.absent(),
                Value<int> version = const Value.absent(),
                Value<String> processingState = const Value.absent(),
                Value<String> payloadJson = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CvDocumentsTableCompanion(
                documentId: documentId,
                applicationId: applicationId,
                version: version,
                processingState: processingState,
                payloadJson: payloadJson,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String documentId,
                required String applicationId,
                required int version,
                required String processingState,
                required String payloadJson,
                Value<int> rowid = const Value.absent(),
              }) => CvDocumentsTableCompanion.insert(
                documentId: documentId,
                applicationId: applicationId,
                version: version,
                processingState: processingState,
                payloadJson: payloadJson,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CvDocumentsTableTable, CvDocumentsTableData>(
                    table,
                  ),
                  BaseReferences<
                    _$DemoDatabase,
                    $CvDocumentsTableTable,
                    CvDocumentsTableData
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CvDocumentsTableTableProcessedTableManager =
    ProcessedTableManager<
      _$DemoDatabase,
      $CvDocumentsTableTable,
      CvDocumentsTableData,
      $$CvDocumentsTableTableFilterComposer,
      $$CvDocumentsTableTableOrderingComposer,
      $$CvDocumentsTableTableAnnotationComposer,
      $$CvDocumentsTableTableCreateCompanionBuilder,
      $$CvDocumentsTableTableUpdateCompanionBuilder,
      (
        CvDocumentsTableData,
        BaseReferences<
          _$DemoDatabase,
          $CvDocumentsTableTable,
          CvDocumentsTableData
        >,
      ),
      CvDocumentsTableData,
      PrefetchHooks Function()
    >;
typedef $$CvInsightsTableTableCreateCompanionBuilder =
    CvInsightsTableCompanion Function({
      required String insightId,
      required String applicationId,
      required int cvVersion,
      required String payloadJson,
      Value<int> rowid,
    });
typedef $$CvInsightsTableTableUpdateCompanionBuilder =
    CvInsightsTableCompanion Function({
      Value<String> insightId,
      Value<String> applicationId,
      Value<int> cvVersion,
      Value<String> payloadJson,
      Value<int> rowid,
    });

class $$CvInsightsTableTableFilterComposer
    extends Composer<_$DemoDatabase, $CvInsightsTableTable> {
  $$CvInsightsTableTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get insightId => $composableBuilder(
    column: $table.insightId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get applicationId => $composableBuilder(
    column: $table.applicationId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get cvVersion => $composableBuilder(
    column: $table.cvVersion,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CvInsightsTableTableOrderingComposer
    extends Composer<_$DemoDatabase, $CvInsightsTableTable> {
  $$CvInsightsTableTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get insightId => $composableBuilder(
    column: $table.insightId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get applicationId => $composableBuilder(
    column: $table.applicationId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get cvVersion => $composableBuilder(
    column: $table.cvVersion,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CvInsightsTableTableAnnotationComposer
    extends Composer<_$DemoDatabase, $CvInsightsTableTable> {
  $$CvInsightsTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get insightId =>
      $composableBuilder(column: $table.insightId, builder: (column) => column);

  GeneratedColumn<String> get applicationId => $composableBuilder(
    column: $table.applicationId,
    builder: (column) => column,
  );

  GeneratedColumn<int> get cvVersion =>
      $composableBuilder(column: $table.cvVersion, builder: (column) => column);

  GeneratedColumn<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => column,
  );
}

class $$CvInsightsTableTableTableManager
    extends
        RootTableManager<
          _$DemoDatabase,
          $CvInsightsTableTable,
          CvInsightsTableData,
          $$CvInsightsTableTableFilterComposer,
          $$CvInsightsTableTableOrderingComposer,
          $$CvInsightsTableTableAnnotationComposer,
          $$CvInsightsTableTableCreateCompanionBuilder,
          $$CvInsightsTableTableUpdateCompanionBuilder,
          (
            CvInsightsTableData,
            BaseReferences<
              _$DemoDatabase,
              $CvInsightsTableTable,
              CvInsightsTableData
            >,
          ),
          CvInsightsTableData,
          PrefetchHooks Function()
        > {
  $$CvInsightsTableTableTableManager(
    _$DemoDatabase db,
    $CvInsightsTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CvInsightsTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CvInsightsTableTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CvInsightsTableTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> insightId = const Value.absent(),
                Value<String> applicationId = const Value.absent(),
                Value<int> cvVersion = const Value.absent(),
                Value<String> payloadJson = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CvInsightsTableCompanion(
                insightId: insightId,
                applicationId: applicationId,
                cvVersion: cvVersion,
                payloadJson: payloadJson,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String insightId,
                required String applicationId,
                required int cvVersion,
                required String payloadJson,
                Value<int> rowid = const Value.absent(),
              }) => CvInsightsTableCompanion.insert(
                insightId: insightId,
                applicationId: applicationId,
                cvVersion: cvVersion,
                payloadJson: payloadJson,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CvInsightsTableTable, CvInsightsTableData>(
                    table,
                  ),
                  BaseReferences<
                    _$DemoDatabase,
                    $CvInsightsTableTable,
                    CvInsightsTableData
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CvInsightsTableTableProcessedTableManager =
    ProcessedTableManager<
      _$DemoDatabase,
      $CvInsightsTableTable,
      CvInsightsTableData,
      $$CvInsightsTableTableFilterComposer,
      $$CvInsightsTableTableOrderingComposer,
      $$CvInsightsTableTableAnnotationComposer,
      $$CvInsightsTableTableCreateCompanionBuilder,
      $$CvInsightsTableTableUpdateCompanionBuilder,
      (
        CvInsightsTableData,
        BaseReferences<
          _$DemoDatabase,
          $CvInsightsTableTable,
          CvInsightsTableData
        >,
      ),
      CvInsightsTableData,
      PrefetchHooks Function()
    >;
typedef $$DecisionsTableTableCreateCompanionBuilder =
    DecisionsTableCompanion Function({
      required String decisionId,
      required String applicationId,
      required DateTime createdAtUtc,
      required String payloadJson,
      Value<int> rowid,
    });
typedef $$DecisionsTableTableUpdateCompanionBuilder =
    DecisionsTableCompanion Function({
      Value<String> decisionId,
      Value<String> applicationId,
      Value<DateTime> createdAtUtc,
      Value<String> payloadJson,
      Value<int> rowid,
    });

class $$DecisionsTableTableFilterComposer
    extends Composer<_$DemoDatabase, $DecisionsTableTable> {
  $$DecisionsTableTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get decisionId => $composableBuilder(
    column: $table.decisionId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get applicationId => $composableBuilder(
    column: $table.applicationId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAtUtc => $composableBuilder(
    column: $table.createdAtUtc,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnFilters(column),
  );
}

class $$DecisionsTableTableOrderingComposer
    extends Composer<_$DemoDatabase, $DecisionsTableTable> {
  $$DecisionsTableTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get decisionId => $composableBuilder(
    column: $table.decisionId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get applicationId => $composableBuilder(
    column: $table.applicationId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAtUtc => $composableBuilder(
    column: $table.createdAtUtc,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$DecisionsTableTableAnnotationComposer
    extends Composer<_$DemoDatabase, $DecisionsTableTable> {
  $$DecisionsTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get decisionId => $composableBuilder(
    column: $table.decisionId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get applicationId => $composableBuilder(
    column: $table.applicationId,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAtUtc => $composableBuilder(
    column: $table.createdAtUtc,
    builder: (column) => column,
  );

  GeneratedColumn<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => column,
  );
}

class $$DecisionsTableTableTableManager
    extends
        RootTableManager<
          _$DemoDatabase,
          $DecisionsTableTable,
          DecisionsTableData,
          $$DecisionsTableTableFilterComposer,
          $$DecisionsTableTableOrderingComposer,
          $$DecisionsTableTableAnnotationComposer,
          $$DecisionsTableTableCreateCompanionBuilder,
          $$DecisionsTableTableUpdateCompanionBuilder,
          (
            DecisionsTableData,
            BaseReferences<
              _$DemoDatabase,
              $DecisionsTableTable,
              DecisionsTableData
            >,
          ),
          DecisionsTableData,
          PrefetchHooks Function()
        > {
  $$DecisionsTableTableTableManager(
    _$DemoDatabase db,
    $DecisionsTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DecisionsTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$DecisionsTableTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$DecisionsTableTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> decisionId = const Value.absent(),
                Value<String> applicationId = const Value.absent(),
                Value<DateTime> createdAtUtc = const Value.absent(),
                Value<String> payloadJson = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DecisionsTableCompanion(
                decisionId: decisionId,
                applicationId: applicationId,
                createdAtUtc: createdAtUtc,
                payloadJson: payloadJson,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String decisionId,
                required String applicationId,
                required DateTime createdAtUtc,
                required String payloadJson,
                Value<int> rowid = const Value.absent(),
              }) => DecisionsTableCompanion.insert(
                decisionId: decisionId,
                applicationId: applicationId,
                createdAtUtc: createdAtUtc,
                payloadJson: payloadJson,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$DecisionsTableTable, DecisionsTableData>(table),
                  BaseReferences<
                    _$DemoDatabase,
                    $DecisionsTableTable,
                    DecisionsTableData
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$DecisionsTableTableProcessedTableManager =
    ProcessedTableManager<
      _$DemoDatabase,
      $DecisionsTableTable,
      DecisionsTableData,
      $$DecisionsTableTableFilterComposer,
      $$DecisionsTableTableOrderingComposer,
      $$DecisionsTableTableAnnotationComposer,
      $$DecisionsTableTableCreateCompanionBuilder,
      $$DecisionsTableTableUpdateCompanionBuilder,
      (
        DecisionsTableData,
        BaseReferences<
          _$DemoDatabase,
          $DecisionsTableTable,
          DecisionsTableData
        >,
      ),
      DecisionsTableData,
      PrefetchHooks Function()
    >;
typedef $$QuestionsTableTableCreateCompanionBuilder =
    QuestionsTableCompanion Function({
      required String questionId,
      required String category,
      required String payloadJson,
      Value<int> rowid,
    });
typedef $$QuestionsTableTableUpdateCompanionBuilder =
    QuestionsTableCompanion Function({
      Value<String> questionId,
      Value<String> category,
      Value<String> payloadJson,
      Value<int> rowid,
    });

class $$QuestionsTableTableFilterComposer
    extends Composer<_$DemoDatabase, $QuestionsTableTable> {
  $$QuestionsTableTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get questionId => $composableBuilder(
    column: $table.questionId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnFilters(column),
  );
}

class $$QuestionsTableTableOrderingComposer
    extends Composer<_$DemoDatabase, $QuestionsTableTable> {
  $$QuestionsTableTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get questionId => $composableBuilder(
    column: $table.questionId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$QuestionsTableTableAnnotationComposer
    extends Composer<_$DemoDatabase, $QuestionsTableTable> {
  $$QuestionsTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get questionId => $composableBuilder(
    column: $table.questionId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get category =>
      $composableBuilder(column: $table.category, builder: (column) => column);

  GeneratedColumn<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => column,
  );
}

class $$QuestionsTableTableTableManager
    extends
        RootTableManager<
          _$DemoDatabase,
          $QuestionsTableTable,
          QuestionsTableData,
          $$QuestionsTableTableFilterComposer,
          $$QuestionsTableTableOrderingComposer,
          $$QuestionsTableTableAnnotationComposer,
          $$QuestionsTableTableCreateCompanionBuilder,
          $$QuestionsTableTableUpdateCompanionBuilder,
          (
            QuestionsTableData,
            BaseReferences<
              _$DemoDatabase,
              $QuestionsTableTable,
              QuestionsTableData
            >,
          ),
          QuestionsTableData,
          PrefetchHooks Function()
        > {
  $$QuestionsTableTableTableManager(
    _$DemoDatabase db,
    $QuestionsTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$QuestionsTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$QuestionsTableTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$QuestionsTableTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> questionId = const Value.absent(),
                Value<String> category = const Value.absent(),
                Value<String> payloadJson = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => QuestionsTableCompanion(
                questionId: questionId,
                category: category,
                payloadJson: payloadJson,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String questionId,
                required String category,
                required String payloadJson,
                Value<int> rowid = const Value.absent(),
              }) => QuestionsTableCompanion.insert(
                questionId: questionId,
                category: category,
                payloadJson: payloadJson,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$QuestionsTableTable, QuestionsTableData>(table),
                  BaseReferences<
                    _$DemoDatabase,
                    $QuestionsTableTable,
                    QuestionsTableData
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$QuestionsTableTableProcessedTableManager =
    ProcessedTableManager<
      _$DemoDatabase,
      $QuestionsTableTable,
      QuestionsTableData,
      $$QuestionsTableTableFilterComposer,
      $$QuestionsTableTableOrderingComposer,
      $$QuestionsTableTableAnnotationComposer,
      $$QuestionsTableTableCreateCompanionBuilder,
      $$QuestionsTableTableUpdateCompanionBuilder,
      (
        QuestionsTableData,
        BaseReferences<
          _$DemoDatabase,
          $QuestionsTableTable,
          QuestionsTableData
        >,
      ),
      QuestionsTableData,
      PrefetchHooks Function()
    >;
typedef $$AssessmentsTableTableCreateCompanionBuilder =
    AssessmentsTableCompanion Function({
      required String assessmentId,
      required String jobId,
      required int version,
      required String publishedState,
      required String payloadJson,
      Value<int> rowid,
    });
typedef $$AssessmentsTableTableUpdateCompanionBuilder =
    AssessmentsTableCompanion Function({
      Value<String> assessmentId,
      Value<String> jobId,
      Value<int> version,
      Value<String> publishedState,
      Value<String> payloadJson,
      Value<int> rowid,
    });

class $$AssessmentsTableTableFilterComposer
    extends Composer<_$DemoDatabase, $AssessmentsTableTable> {
  $$AssessmentsTableTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get assessmentId => $composableBuilder(
    column: $table.assessmentId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get jobId => $composableBuilder(
    column: $table.jobId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get publishedState => $composableBuilder(
    column: $table.publishedState,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnFilters(column),
  );
}

class $$AssessmentsTableTableOrderingComposer
    extends Composer<_$DemoDatabase, $AssessmentsTableTable> {
  $$AssessmentsTableTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get assessmentId => $composableBuilder(
    column: $table.assessmentId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get jobId => $composableBuilder(
    column: $table.jobId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get publishedState => $composableBuilder(
    column: $table.publishedState,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$AssessmentsTableTableAnnotationComposer
    extends Composer<_$DemoDatabase, $AssessmentsTableTable> {
  $$AssessmentsTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get assessmentId => $composableBuilder(
    column: $table.assessmentId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get jobId =>
      $composableBuilder(column: $table.jobId, builder: (column) => column);

  GeneratedColumn<int> get version =>
      $composableBuilder(column: $table.version, builder: (column) => column);

  GeneratedColumn<String> get publishedState => $composableBuilder(
    column: $table.publishedState,
    builder: (column) => column,
  );

  GeneratedColumn<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => column,
  );
}

class $$AssessmentsTableTableTableManager
    extends
        RootTableManager<
          _$DemoDatabase,
          $AssessmentsTableTable,
          AssessmentsTableData,
          $$AssessmentsTableTableFilterComposer,
          $$AssessmentsTableTableOrderingComposer,
          $$AssessmentsTableTableAnnotationComposer,
          $$AssessmentsTableTableCreateCompanionBuilder,
          $$AssessmentsTableTableUpdateCompanionBuilder,
          (
            AssessmentsTableData,
            BaseReferences<
              _$DemoDatabase,
              $AssessmentsTableTable,
              AssessmentsTableData
            >,
          ),
          AssessmentsTableData,
          PrefetchHooks Function()
        > {
  $$AssessmentsTableTableTableManager(
    _$DemoDatabase db,
    $AssessmentsTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AssessmentsTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AssessmentsTableTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AssessmentsTableTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> assessmentId = const Value.absent(),
                Value<String> jobId = const Value.absent(),
                Value<int> version = const Value.absent(),
                Value<String> publishedState = const Value.absent(),
                Value<String> payloadJson = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => AssessmentsTableCompanion(
                assessmentId: assessmentId,
                jobId: jobId,
                version: version,
                publishedState: publishedState,
                payloadJson: payloadJson,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String assessmentId,
                required String jobId,
                required int version,
                required String publishedState,
                required String payloadJson,
                Value<int> rowid = const Value.absent(),
              }) => AssessmentsTableCompanion.insert(
                assessmentId: assessmentId,
                jobId: jobId,
                version: version,
                publishedState: publishedState,
                payloadJson: payloadJson,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$AssessmentsTableTable, AssessmentsTableData>(
                    table,
                  ),
                  BaseReferences<
                    _$DemoDatabase,
                    $AssessmentsTableTable,
                    AssessmentsTableData
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$AssessmentsTableTableProcessedTableManager =
    ProcessedTableManager<
      _$DemoDatabase,
      $AssessmentsTableTable,
      AssessmentsTableData,
      $$AssessmentsTableTableFilterComposer,
      $$AssessmentsTableTableOrderingComposer,
      $$AssessmentsTableTableAnnotationComposer,
      $$AssessmentsTableTableCreateCompanionBuilder,
      $$AssessmentsTableTableUpdateCompanionBuilder,
      (
        AssessmentsTableData,
        BaseReferences<
          _$DemoDatabase,
          $AssessmentsTableTable,
          AssessmentsTableData
        >,
      ),
      AssessmentsTableData,
      PrefetchHooks Function()
    >;
typedef $$AssessmentSnapshotsTableTableCreateCompanionBuilder =
    AssessmentSnapshotsTableCompanion Function({
      required String assessmentId,
      required int version,
      required String assessmentJson,
      required String questionsJson,
      Value<int> rowid,
    });
typedef $$AssessmentSnapshotsTableTableUpdateCompanionBuilder =
    AssessmentSnapshotsTableCompanion Function({
      Value<String> assessmentId,
      Value<int> version,
      Value<String> assessmentJson,
      Value<String> questionsJson,
      Value<int> rowid,
    });

class $$AssessmentSnapshotsTableTableFilterComposer
    extends Composer<_$DemoDatabase, $AssessmentSnapshotsTableTable> {
  $$AssessmentSnapshotsTableTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get assessmentId => $composableBuilder(
    column: $table.assessmentId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get assessmentJson => $composableBuilder(
    column: $table.assessmentJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get questionsJson => $composableBuilder(
    column: $table.questionsJson,
    builder: (column) => ColumnFilters(column),
  );
}

class $$AssessmentSnapshotsTableTableOrderingComposer
    extends Composer<_$DemoDatabase, $AssessmentSnapshotsTableTable> {
  $$AssessmentSnapshotsTableTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get assessmentId => $composableBuilder(
    column: $table.assessmentId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get assessmentJson => $composableBuilder(
    column: $table.assessmentJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get questionsJson => $composableBuilder(
    column: $table.questionsJson,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$AssessmentSnapshotsTableTableAnnotationComposer
    extends Composer<_$DemoDatabase, $AssessmentSnapshotsTableTable> {
  $$AssessmentSnapshotsTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get assessmentId => $composableBuilder(
    column: $table.assessmentId,
    builder: (column) => column,
  );

  GeneratedColumn<int> get version =>
      $composableBuilder(column: $table.version, builder: (column) => column);

  GeneratedColumn<String> get assessmentJson => $composableBuilder(
    column: $table.assessmentJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get questionsJson => $composableBuilder(
    column: $table.questionsJson,
    builder: (column) => column,
  );
}

class $$AssessmentSnapshotsTableTableTableManager
    extends
        RootTableManager<
          _$DemoDatabase,
          $AssessmentSnapshotsTableTable,
          AssessmentSnapshotsTableData,
          $$AssessmentSnapshotsTableTableFilterComposer,
          $$AssessmentSnapshotsTableTableOrderingComposer,
          $$AssessmentSnapshotsTableTableAnnotationComposer,
          $$AssessmentSnapshotsTableTableCreateCompanionBuilder,
          $$AssessmentSnapshotsTableTableUpdateCompanionBuilder,
          (
            AssessmentSnapshotsTableData,
            BaseReferences<
              _$DemoDatabase,
              $AssessmentSnapshotsTableTable,
              AssessmentSnapshotsTableData
            >,
          ),
          AssessmentSnapshotsTableData,
          PrefetchHooks Function()
        > {
  $$AssessmentSnapshotsTableTableTableManager(
    _$DemoDatabase db,
    $AssessmentSnapshotsTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AssessmentSnapshotsTableTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$AssessmentSnapshotsTableTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$AssessmentSnapshotsTableTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> assessmentId = const Value.absent(),
                Value<int> version = const Value.absent(),
                Value<String> assessmentJson = const Value.absent(),
                Value<String> questionsJson = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => AssessmentSnapshotsTableCompanion(
                assessmentId: assessmentId,
                version: version,
                assessmentJson: assessmentJson,
                questionsJson: questionsJson,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String assessmentId,
                required int version,
                required String assessmentJson,
                required String questionsJson,
                Value<int> rowid = const Value.absent(),
              }) => AssessmentSnapshotsTableCompanion.insert(
                assessmentId: assessmentId,
                version: version,
                assessmentJson: assessmentJson,
                questionsJson: questionsJson,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<
                    $AssessmentSnapshotsTableTable,
                    AssessmentSnapshotsTableData
                  >(table),
                  BaseReferences<
                    _$DemoDatabase,
                    $AssessmentSnapshotsTableTable,
                    AssessmentSnapshotsTableData
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$AssessmentSnapshotsTableTableProcessedTableManager =
    ProcessedTableManager<
      _$DemoDatabase,
      $AssessmentSnapshotsTableTable,
      AssessmentSnapshotsTableData,
      $$AssessmentSnapshotsTableTableFilterComposer,
      $$AssessmentSnapshotsTableTableOrderingComposer,
      $$AssessmentSnapshotsTableTableAnnotationComposer,
      $$AssessmentSnapshotsTableTableCreateCompanionBuilder,
      $$AssessmentSnapshotsTableTableUpdateCompanionBuilder,
      (
        AssessmentSnapshotsTableData,
        BaseReferences<
          _$DemoDatabase,
          $AssessmentSnapshotsTableTable,
          AssessmentSnapshotsTableData
        >,
      ),
      AssessmentSnapshotsTableData,
      PrefetchHooks Function()
    >;
typedef $$MonitoringPoliciesTableTableCreateCompanionBuilder =
    MonitoringPoliciesTableCompanion Function({
      required String policyId,
      required int version,
      required String payloadJson,
      Value<int> rowid,
    });
typedef $$MonitoringPoliciesTableTableUpdateCompanionBuilder =
    MonitoringPoliciesTableCompanion Function({
      Value<String> policyId,
      Value<int> version,
      Value<String> payloadJson,
      Value<int> rowid,
    });

class $$MonitoringPoliciesTableTableFilterComposer
    extends Composer<_$DemoDatabase, $MonitoringPoliciesTableTable> {
  $$MonitoringPoliciesTableTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get policyId => $composableBuilder(
    column: $table.policyId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnFilters(column),
  );
}

class $$MonitoringPoliciesTableTableOrderingComposer
    extends Composer<_$DemoDatabase, $MonitoringPoliciesTableTable> {
  $$MonitoringPoliciesTableTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get policyId => $composableBuilder(
    column: $table.policyId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$MonitoringPoliciesTableTableAnnotationComposer
    extends Composer<_$DemoDatabase, $MonitoringPoliciesTableTable> {
  $$MonitoringPoliciesTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get policyId =>
      $composableBuilder(column: $table.policyId, builder: (column) => column);

  GeneratedColumn<int> get version =>
      $composableBuilder(column: $table.version, builder: (column) => column);

  GeneratedColumn<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => column,
  );
}

class $$MonitoringPoliciesTableTableTableManager
    extends
        RootTableManager<
          _$DemoDatabase,
          $MonitoringPoliciesTableTable,
          MonitoringPoliciesTableData,
          $$MonitoringPoliciesTableTableFilterComposer,
          $$MonitoringPoliciesTableTableOrderingComposer,
          $$MonitoringPoliciesTableTableAnnotationComposer,
          $$MonitoringPoliciesTableTableCreateCompanionBuilder,
          $$MonitoringPoliciesTableTableUpdateCompanionBuilder,
          (
            MonitoringPoliciesTableData,
            BaseReferences<
              _$DemoDatabase,
              $MonitoringPoliciesTableTable,
              MonitoringPoliciesTableData
            >,
          ),
          MonitoringPoliciesTableData,
          PrefetchHooks Function()
        > {
  $$MonitoringPoliciesTableTableTableManager(
    _$DemoDatabase db,
    $MonitoringPoliciesTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$MonitoringPoliciesTableTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$MonitoringPoliciesTableTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$MonitoringPoliciesTableTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> policyId = const Value.absent(),
                Value<int> version = const Value.absent(),
                Value<String> payloadJson = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => MonitoringPoliciesTableCompanion(
                policyId: policyId,
                version: version,
                payloadJson: payloadJson,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String policyId,
                required int version,
                required String payloadJson,
                Value<int> rowid = const Value.absent(),
              }) => MonitoringPoliciesTableCompanion.insert(
                policyId: policyId,
                version: version,
                payloadJson: payloadJson,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<
                    $MonitoringPoliciesTableTable,
                    MonitoringPoliciesTableData
                  >(table),
                  BaseReferences<
                    _$DemoDatabase,
                    $MonitoringPoliciesTableTable,
                    MonitoringPoliciesTableData
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$MonitoringPoliciesTableTableProcessedTableManager =
    ProcessedTableManager<
      _$DemoDatabase,
      $MonitoringPoliciesTableTable,
      MonitoringPoliciesTableData,
      $$MonitoringPoliciesTableTableFilterComposer,
      $$MonitoringPoliciesTableTableOrderingComposer,
      $$MonitoringPoliciesTableTableAnnotationComposer,
      $$MonitoringPoliciesTableTableCreateCompanionBuilder,
      $$MonitoringPoliciesTableTableUpdateCompanionBuilder,
      (
        MonitoringPoliciesTableData,
        BaseReferences<
          _$DemoDatabase,
          $MonitoringPoliciesTableTable,
          MonitoringPoliciesTableData
        >,
      ),
      MonitoringPoliciesTableData,
      PrefetchHooks Function()
    >;
typedef $$InvitationsTableTableCreateCompanionBuilder =
    InvitationsTableCompanion Function({
      required String invitationId,
      required String applicationId,
      required String candidateId,
      required String assessmentId,
      required int assessmentVersion,
      required String status,
      required String payloadJson,
      Value<int> rowid,
    });
typedef $$InvitationsTableTableUpdateCompanionBuilder =
    InvitationsTableCompanion Function({
      Value<String> invitationId,
      Value<String> applicationId,
      Value<String> candidateId,
      Value<String> assessmentId,
      Value<int> assessmentVersion,
      Value<String> status,
      Value<String> payloadJson,
      Value<int> rowid,
    });

class $$InvitationsTableTableFilterComposer
    extends Composer<_$DemoDatabase, $InvitationsTableTable> {
  $$InvitationsTableTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get invitationId => $composableBuilder(
    column: $table.invitationId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get applicationId => $composableBuilder(
    column: $table.applicationId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get candidateId => $composableBuilder(
    column: $table.candidateId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get assessmentId => $composableBuilder(
    column: $table.assessmentId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get assessmentVersion => $composableBuilder(
    column: $table.assessmentVersion,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnFilters(column),
  );
}

class $$InvitationsTableTableOrderingComposer
    extends Composer<_$DemoDatabase, $InvitationsTableTable> {
  $$InvitationsTableTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get invitationId => $composableBuilder(
    column: $table.invitationId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get applicationId => $composableBuilder(
    column: $table.applicationId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get candidateId => $composableBuilder(
    column: $table.candidateId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get assessmentId => $composableBuilder(
    column: $table.assessmentId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get assessmentVersion => $composableBuilder(
    column: $table.assessmentVersion,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$InvitationsTableTableAnnotationComposer
    extends Composer<_$DemoDatabase, $InvitationsTableTable> {
  $$InvitationsTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get invitationId => $composableBuilder(
    column: $table.invitationId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get applicationId => $composableBuilder(
    column: $table.applicationId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get candidateId => $composableBuilder(
    column: $table.candidateId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get assessmentId => $composableBuilder(
    column: $table.assessmentId,
    builder: (column) => column,
  );

  GeneratedColumn<int> get assessmentVersion => $composableBuilder(
    column: $table.assessmentVersion,
    builder: (column) => column,
  );

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => column,
  );
}

class $$InvitationsTableTableTableManager
    extends
        RootTableManager<
          _$DemoDatabase,
          $InvitationsTableTable,
          InvitationsTableData,
          $$InvitationsTableTableFilterComposer,
          $$InvitationsTableTableOrderingComposer,
          $$InvitationsTableTableAnnotationComposer,
          $$InvitationsTableTableCreateCompanionBuilder,
          $$InvitationsTableTableUpdateCompanionBuilder,
          (
            InvitationsTableData,
            BaseReferences<
              _$DemoDatabase,
              $InvitationsTableTable,
              InvitationsTableData
            >,
          ),
          InvitationsTableData,
          PrefetchHooks Function()
        > {
  $$InvitationsTableTableTableManager(
    _$DemoDatabase db,
    $InvitationsTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$InvitationsTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$InvitationsTableTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$InvitationsTableTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> invitationId = const Value.absent(),
                Value<String> applicationId = const Value.absent(),
                Value<String> candidateId = const Value.absent(),
                Value<String> assessmentId = const Value.absent(),
                Value<int> assessmentVersion = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<String> payloadJson = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => InvitationsTableCompanion(
                invitationId: invitationId,
                applicationId: applicationId,
                candidateId: candidateId,
                assessmentId: assessmentId,
                assessmentVersion: assessmentVersion,
                status: status,
                payloadJson: payloadJson,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String invitationId,
                required String applicationId,
                required String candidateId,
                required String assessmentId,
                required int assessmentVersion,
                required String status,
                required String payloadJson,
                Value<int> rowid = const Value.absent(),
              }) => InvitationsTableCompanion.insert(
                invitationId: invitationId,
                applicationId: applicationId,
                candidateId: candidateId,
                assessmentId: assessmentId,
                assessmentVersion: assessmentVersion,
                status: status,
                payloadJson: payloadJson,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$InvitationsTableTable, InvitationsTableData>(
                    table,
                  ),
                  BaseReferences<
                    _$DemoDatabase,
                    $InvitationsTableTable,
                    InvitationsTableData
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$InvitationsTableTableProcessedTableManager =
    ProcessedTableManager<
      _$DemoDatabase,
      $InvitationsTableTable,
      InvitationsTableData,
      $$InvitationsTableTableFilterComposer,
      $$InvitationsTableTableOrderingComposer,
      $$InvitationsTableTableAnnotationComposer,
      $$InvitationsTableTableCreateCompanionBuilder,
      $$InvitationsTableTableUpdateCompanionBuilder,
      (
        InvitationsTableData,
        BaseReferences<
          _$DemoDatabase,
          $InvitationsTableTable,
          InvitationsTableData
        >,
      ),
      InvitationsTableData,
      PrefetchHooks Function()
    >;
typedef $$AttemptsTableTableCreateCompanionBuilder =
    AttemptsTableCompanion Function({
      required String attemptId,
      required String invitationId,
      required String candidateId,
      required String assessmentId,
      required int assessmentVersion,
      required String state,
      required int revision,
      required String payloadJson,
      required String pinnedQuestionsJson,
      required String acceptedAnswersJson,
      Value<int> rowid,
    });
typedef $$AttemptsTableTableUpdateCompanionBuilder =
    AttemptsTableCompanion Function({
      Value<String> attemptId,
      Value<String> invitationId,
      Value<String> candidateId,
      Value<String> assessmentId,
      Value<int> assessmentVersion,
      Value<String> state,
      Value<int> revision,
      Value<String> payloadJson,
      Value<String> pinnedQuestionsJson,
      Value<String> acceptedAnswersJson,
      Value<int> rowid,
    });

class $$AttemptsTableTableFilterComposer
    extends Composer<_$DemoDatabase, $AttemptsTableTable> {
  $$AttemptsTableTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get attemptId => $composableBuilder(
    column: $table.attemptId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get invitationId => $composableBuilder(
    column: $table.invitationId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get candidateId => $composableBuilder(
    column: $table.candidateId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get assessmentId => $composableBuilder(
    column: $table.assessmentId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get assessmentVersion => $composableBuilder(
    column: $table.assessmentVersion,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get state => $composableBuilder(
    column: $table.state,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get revision => $composableBuilder(
    column: $table.revision,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get pinnedQuestionsJson => $composableBuilder(
    column: $table.pinnedQuestionsJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get acceptedAnswersJson => $composableBuilder(
    column: $table.acceptedAnswersJson,
    builder: (column) => ColumnFilters(column),
  );
}

class $$AttemptsTableTableOrderingComposer
    extends Composer<_$DemoDatabase, $AttemptsTableTable> {
  $$AttemptsTableTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get attemptId => $composableBuilder(
    column: $table.attemptId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get invitationId => $composableBuilder(
    column: $table.invitationId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get candidateId => $composableBuilder(
    column: $table.candidateId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get assessmentId => $composableBuilder(
    column: $table.assessmentId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get assessmentVersion => $composableBuilder(
    column: $table.assessmentVersion,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get state => $composableBuilder(
    column: $table.state,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get revision => $composableBuilder(
    column: $table.revision,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get pinnedQuestionsJson => $composableBuilder(
    column: $table.pinnedQuestionsJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get acceptedAnswersJson => $composableBuilder(
    column: $table.acceptedAnswersJson,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$AttemptsTableTableAnnotationComposer
    extends Composer<_$DemoDatabase, $AttemptsTableTable> {
  $$AttemptsTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get attemptId =>
      $composableBuilder(column: $table.attemptId, builder: (column) => column);

  GeneratedColumn<String> get invitationId => $composableBuilder(
    column: $table.invitationId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get candidateId => $composableBuilder(
    column: $table.candidateId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get assessmentId => $composableBuilder(
    column: $table.assessmentId,
    builder: (column) => column,
  );

  GeneratedColumn<int> get assessmentVersion => $composableBuilder(
    column: $table.assessmentVersion,
    builder: (column) => column,
  );

  GeneratedColumn<String> get state =>
      $composableBuilder(column: $table.state, builder: (column) => column);

  GeneratedColumn<int> get revision =>
      $composableBuilder(column: $table.revision, builder: (column) => column);

  GeneratedColumn<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get pinnedQuestionsJson => $composableBuilder(
    column: $table.pinnedQuestionsJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get acceptedAnswersJson => $composableBuilder(
    column: $table.acceptedAnswersJson,
    builder: (column) => column,
  );
}

class $$AttemptsTableTableTableManager
    extends
        RootTableManager<
          _$DemoDatabase,
          $AttemptsTableTable,
          AttemptsTableData,
          $$AttemptsTableTableFilterComposer,
          $$AttemptsTableTableOrderingComposer,
          $$AttemptsTableTableAnnotationComposer,
          $$AttemptsTableTableCreateCompanionBuilder,
          $$AttemptsTableTableUpdateCompanionBuilder,
          (
            AttemptsTableData,
            BaseReferences<
              _$DemoDatabase,
              $AttemptsTableTable,
              AttemptsTableData
            >,
          ),
          AttemptsTableData,
          PrefetchHooks Function()
        > {
  $$AttemptsTableTableTableManager(_$DemoDatabase db, $AttemptsTableTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AttemptsTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AttemptsTableTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AttemptsTableTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> attemptId = const Value.absent(),
                Value<String> invitationId = const Value.absent(),
                Value<String> candidateId = const Value.absent(),
                Value<String> assessmentId = const Value.absent(),
                Value<int> assessmentVersion = const Value.absent(),
                Value<String> state = const Value.absent(),
                Value<int> revision = const Value.absent(),
                Value<String> payloadJson = const Value.absent(),
                Value<String> pinnedQuestionsJson = const Value.absent(),
                Value<String> acceptedAnswersJson = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => AttemptsTableCompanion(
                attemptId: attemptId,
                invitationId: invitationId,
                candidateId: candidateId,
                assessmentId: assessmentId,
                assessmentVersion: assessmentVersion,
                state: state,
                revision: revision,
                payloadJson: payloadJson,
                pinnedQuestionsJson: pinnedQuestionsJson,
                acceptedAnswersJson: acceptedAnswersJson,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String attemptId,
                required String invitationId,
                required String candidateId,
                required String assessmentId,
                required int assessmentVersion,
                required String state,
                required int revision,
                required String payloadJson,
                required String pinnedQuestionsJson,
                required String acceptedAnswersJson,
                Value<int> rowid = const Value.absent(),
              }) => AttemptsTableCompanion.insert(
                attemptId: attemptId,
                invitationId: invitationId,
                candidateId: candidateId,
                assessmentId: assessmentId,
                assessmentVersion: assessmentVersion,
                state: state,
                revision: revision,
                payloadJson: payloadJson,
                pinnedQuestionsJson: pinnedQuestionsJson,
                acceptedAnswersJson: acceptedAnswersJson,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$AttemptsTableTable, AttemptsTableData>(table),
                  BaseReferences<
                    _$DemoDatabase,
                    $AttemptsTableTable,
                    AttemptsTableData
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$AttemptsTableTableProcessedTableManager =
    ProcessedTableManager<
      _$DemoDatabase,
      $AttemptsTableTable,
      AttemptsTableData,
      $$AttemptsTableTableFilterComposer,
      $$AttemptsTableTableOrderingComposer,
      $$AttemptsTableTableAnnotationComposer,
      $$AttemptsTableTableCreateCompanionBuilder,
      $$AttemptsTableTableUpdateCompanionBuilder,
      (
        AttemptsTableData,
        BaseReferences<_$DemoDatabase, $AttemptsTableTable, AttemptsTableData>,
      ),
      AttemptsTableData,
      PrefetchHooks Function()
    >;
typedef $$AnswerDraftsTableTableCreateCompanionBuilder =
    AnswerDraftsTableCompanion Function({
      required String attemptId,
      required String attemptQuestionId,
      required int sequence,
      required String payloadJson,
      Value<int> rowid,
    });
typedef $$AnswerDraftsTableTableUpdateCompanionBuilder =
    AnswerDraftsTableCompanion Function({
      Value<String> attemptId,
      Value<String> attemptQuestionId,
      Value<int> sequence,
      Value<String> payloadJson,
      Value<int> rowid,
    });

class $$AnswerDraftsTableTableFilterComposer
    extends Composer<_$DemoDatabase, $AnswerDraftsTableTable> {
  $$AnswerDraftsTableTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get attemptId => $composableBuilder(
    column: $table.attemptId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get attemptQuestionId => $composableBuilder(
    column: $table.attemptQuestionId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sequence => $composableBuilder(
    column: $table.sequence,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnFilters(column),
  );
}

class $$AnswerDraftsTableTableOrderingComposer
    extends Composer<_$DemoDatabase, $AnswerDraftsTableTable> {
  $$AnswerDraftsTableTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get attemptId => $composableBuilder(
    column: $table.attemptId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get attemptQuestionId => $composableBuilder(
    column: $table.attemptQuestionId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sequence => $composableBuilder(
    column: $table.sequence,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$AnswerDraftsTableTableAnnotationComposer
    extends Composer<_$DemoDatabase, $AnswerDraftsTableTable> {
  $$AnswerDraftsTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get attemptId =>
      $composableBuilder(column: $table.attemptId, builder: (column) => column);

  GeneratedColumn<String> get attemptQuestionId => $composableBuilder(
    column: $table.attemptQuestionId,
    builder: (column) => column,
  );

  GeneratedColumn<int> get sequence =>
      $composableBuilder(column: $table.sequence, builder: (column) => column);

  GeneratedColumn<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => column,
  );
}

class $$AnswerDraftsTableTableTableManager
    extends
        RootTableManager<
          _$DemoDatabase,
          $AnswerDraftsTableTable,
          AnswerDraftsTableData,
          $$AnswerDraftsTableTableFilterComposer,
          $$AnswerDraftsTableTableOrderingComposer,
          $$AnswerDraftsTableTableAnnotationComposer,
          $$AnswerDraftsTableTableCreateCompanionBuilder,
          $$AnswerDraftsTableTableUpdateCompanionBuilder,
          (
            AnswerDraftsTableData,
            BaseReferences<
              _$DemoDatabase,
              $AnswerDraftsTableTable,
              AnswerDraftsTableData
            >,
          ),
          AnswerDraftsTableData,
          PrefetchHooks Function()
        > {
  $$AnswerDraftsTableTableTableManager(
    _$DemoDatabase db,
    $AnswerDraftsTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AnswerDraftsTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AnswerDraftsTableTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AnswerDraftsTableTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> attemptId = const Value.absent(),
                Value<String> attemptQuestionId = const Value.absent(),
                Value<int> sequence = const Value.absent(),
                Value<String> payloadJson = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => AnswerDraftsTableCompanion(
                attemptId: attemptId,
                attemptQuestionId: attemptQuestionId,
                sequence: sequence,
                payloadJson: payloadJson,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String attemptId,
                required String attemptQuestionId,
                required int sequence,
                required String payloadJson,
                Value<int> rowid = const Value.absent(),
              }) => AnswerDraftsTableCompanion.insert(
                attemptId: attemptId,
                attemptQuestionId: attemptQuestionId,
                sequence: sequence,
                payloadJson: payloadJson,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$AnswerDraftsTableTable, AnswerDraftsTableData>(
                    table,
                  ),
                  BaseReferences<
                    _$DemoDatabase,
                    $AnswerDraftsTableTable,
                    AnswerDraftsTableData
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$AnswerDraftsTableTableProcessedTableManager =
    ProcessedTableManager<
      _$DemoDatabase,
      $AnswerDraftsTableTable,
      AnswerDraftsTableData,
      $$AnswerDraftsTableTableFilterComposer,
      $$AnswerDraftsTableTableOrderingComposer,
      $$AnswerDraftsTableTableAnnotationComposer,
      $$AnswerDraftsTableTableCreateCompanionBuilder,
      $$AnswerDraftsTableTableUpdateCompanionBuilder,
      (
        AnswerDraftsTableData,
        BaseReferences<
          _$DemoDatabase,
          $AnswerDraftsTableTable,
          AnswerDraftsTableData
        >,
      ),
      AnswerDraftsTableData,
      PrefetchHooks Function()
    >;
typedef $$ExamResultsTableTableCreateCompanionBuilder =
    ExamResultsTableCompanion Function({
      required String attemptId,
      required String applicationId,
      required String assessmentId,
      required String candidateId,
      required String publicationStatus,
      required String payloadJson,
      Value<int> rowid,
    });
typedef $$ExamResultsTableTableUpdateCompanionBuilder =
    ExamResultsTableCompanion Function({
      Value<String> attemptId,
      Value<String> applicationId,
      Value<String> assessmentId,
      Value<String> candidateId,
      Value<String> publicationStatus,
      Value<String> payloadJson,
      Value<int> rowid,
    });

class $$ExamResultsTableTableFilterComposer
    extends Composer<_$DemoDatabase, $ExamResultsTableTable> {
  $$ExamResultsTableTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get attemptId => $composableBuilder(
    column: $table.attemptId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get applicationId => $composableBuilder(
    column: $table.applicationId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get assessmentId => $composableBuilder(
    column: $table.assessmentId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get candidateId => $composableBuilder(
    column: $table.candidateId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get publicationStatus => $composableBuilder(
    column: $table.publicationStatus,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ExamResultsTableTableOrderingComposer
    extends Composer<_$DemoDatabase, $ExamResultsTableTable> {
  $$ExamResultsTableTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get attemptId => $composableBuilder(
    column: $table.attemptId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get applicationId => $composableBuilder(
    column: $table.applicationId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get assessmentId => $composableBuilder(
    column: $table.assessmentId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get candidateId => $composableBuilder(
    column: $table.candidateId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get publicationStatus => $composableBuilder(
    column: $table.publicationStatus,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ExamResultsTableTableAnnotationComposer
    extends Composer<_$DemoDatabase, $ExamResultsTableTable> {
  $$ExamResultsTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get attemptId =>
      $composableBuilder(column: $table.attemptId, builder: (column) => column);

  GeneratedColumn<String> get applicationId => $composableBuilder(
    column: $table.applicationId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get assessmentId => $composableBuilder(
    column: $table.assessmentId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get candidateId => $composableBuilder(
    column: $table.candidateId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get publicationStatus => $composableBuilder(
    column: $table.publicationStatus,
    builder: (column) => column,
  );

  GeneratedColumn<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => column,
  );
}

class $$ExamResultsTableTableTableManager
    extends
        RootTableManager<
          _$DemoDatabase,
          $ExamResultsTableTable,
          ExamResultsTableData,
          $$ExamResultsTableTableFilterComposer,
          $$ExamResultsTableTableOrderingComposer,
          $$ExamResultsTableTableAnnotationComposer,
          $$ExamResultsTableTableCreateCompanionBuilder,
          $$ExamResultsTableTableUpdateCompanionBuilder,
          (
            ExamResultsTableData,
            BaseReferences<
              _$DemoDatabase,
              $ExamResultsTableTable,
              ExamResultsTableData
            >,
          ),
          ExamResultsTableData,
          PrefetchHooks Function()
        > {
  $$ExamResultsTableTableTableManager(
    _$DemoDatabase db,
    $ExamResultsTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ExamResultsTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ExamResultsTableTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ExamResultsTableTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> attemptId = const Value.absent(),
                Value<String> applicationId = const Value.absent(),
                Value<String> assessmentId = const Value.absent(),
                Value<String> candidateId = const Value.absent(),
                Value<String> publicationStatus = const Value.absent(),
                Value<String> payloadJson = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ExamResultsTableCompanion(
                attemptId: attemptId,
                applicationId: applicationId,
                assessmentId: assessmentId,
                candidateId: candidateId,
                publicationStatus: publicationStatus,
                payloadJson: payloadJson,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String attemptId,
                required String applicationId,
                required String assessmentId,
                required String candidateId,
                required String publicationStatus,
                required String payloadJson,
                Value<int> rowid = const Value.absent(),
              }) => ExamResultsTableCompanion.insert(
                attemptId: attemptId,
                applicationId: applicationId,
                assessmentId: assessmentId,
                candidateId: candidateId,
                publicationStatus: publicationStatus,
                payloadJson: payloadJson,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ExamResultsTableTable, ExamResultsTableData>(
                    table,
                  ),
                  BaseReferences<
                    _$DemoDatabase,
                    $ExamResultsTableTable,
                    ExamResultsTableData
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ExamResultsTableTableProcessedTableManager =
    ProcessedTableManager<
      _$DemoDatabase,
      $ExamResultsTableTable,
      ExamResultsTableData,
      $$ExamResultsTableTableFilterComposer,
      $$ExamResultsTableTableOrderingComposer,
      $$ExamResultsTableTableAnnotationComposer,
      $$ExamResultsTableTableCreateCompanionBuilder,
      $$ExamResultsTableTableUpdateCompanionBuilder,
      (
        ExamResultsTableData,
        BaseReferences<
          _$DemoDatabase,
          $ExamResultsTableTable,
          ExamResultsTableData
        >,
      ),
      ExamResultsTableData,
      PrefetchHooks Function()
    >;
typedef $$IntegrityEventsTableTableCreateCompanionBuilder =
    IntegrityEventsTableCompanion Function({
      required String eventId,
      required String sessionId,
      required String attemptId,
      required int sequence,
      required String type,
      required String payloadJson,
      Value<int> rowid,
    });
typedef $$IntegrityEventsTableTableUpdateCompanionBuilder =
    IntegrityEventsTableCompanion Function({
      Value<String> eventId,
      Value<String> sessionId,
      Value<String> attemptId,
      Value<int> sequence,
      Value<String> type,
      Value<String> payloadJson,
      Value<int> rowid,
    });

class $$IntegrityEventsTableTableFilterComposer
    extends Composer<_$DemoDatabase, $IntegrityEventsTableTable> {
  $$IntegrityEventsTableTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get eventId => $composableBuilder(
    column: $table.eventId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sessionId => $composableBuilder(
    column: $table.sessionId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get attemptId => $composableBuilder(
    column: $table.attemptId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sequence => $composableBuilder(
    column: $table.sequence,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnFilters(column),
  );
}

class $$IntegrityEventsTableTableOrderingComposer
    extends Composer<_$DemoDatabase, $IntegrityEventsTableTable> {
  $$IntegrityEventsTableTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get eventId => $composableBuilder(
    column: $table.eventId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sessionId => $composableBuilder(
    column: $table.sessionId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get attemptId => $composableBuilder(
    column: $table.attemptId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sequence => $composableBuilder(
    column: $table.sequence,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$IntegrityEventsTableTableAnnotationComposer
    extends Composer<_$DemoDatabase, $IntegrityEventsTableTable> {
  $$IntegrityEventsTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get eventId =>
      $composableBuilder(column: $table.eventId, builder: (column) => column);

  GeneratedColumn<String> get sessionId =>
      $composableBuilder(column: $table.sessionId, builder: (column) => column);

  GeneratedColumn<String> get attemptId =>
      $composableBuilder(column: $table.attemptId, builder: (column) => column);

  GeneratedColumn<int> get sequence =>
      $composableBuilder(column: $table.sequence, builder: (column) => column);

  GeneratedColumn<String> get type =>
      $composableBuilder(column: $table.type, builder: (column) => column);

  GeneratedColumn<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => column,
  );
}

class $$IntegrityEventsTableTableTableManager
    extends
        RootTableManager<
          _$DemoDatabase,
          $IntegrityEventsTableTable,
          IntegrityEventsTableData,
          $$IntegrityEventsTableTableFilterComposer,
          $$IntegrityEventsTableTableOrderingComposer,
          $$IntegrityEventsTableTableAnnotationComposer,
          $$IntegrityEventsTableTableCreateCompanionBuilder,
          $$IntegrityEventsTableTableUpdateCompanionBuilder,
          (
            IntegrityEventsTableData,
            BaseReferences<
              _$DemoDatabase,
              $IntegrityEventsTableTable,
              IntegrityEventsTableData
            >,
          ),
          IntegrityEventsTableData,
          PrefetchHooks Function()
        > {
  $$IntegrityEventsTableTableTableManager(
    _$DemoDatabase db,
    $IntegrityEventsTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$IntegrityEventsTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$IntegrityEventsTableTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$IntegrityEventsTableTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> eventId = const Value.absent(),
                Value<String> sessionId = const Value.absent(),
                Value<String> attemptId = const Value.absent(),
                Value<int> sequence = const Value.absent(),
                Value<String> type = const Value.absent(),
                Value<String> payloadJson = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => IntegrityEventsTableCompanion(
                eventId: eventId,
                sessionId: sessionId,
                attemptId: attemptId,
                sequence: sequence,
                type: type,
                payloadJson: payloadJson,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String eventId,
                required String sessionId,
                required String attemptId,
                required int sequence,
                required String type,
                required String payloadJson,
                Value<int> rowid = const Value.absent(),
              }) => IntegrityEventsTableCompanion.insert(
                eventId: eventId,
                sessionId: sessionId,
                attemptId: attemptId,
                sequence: sequence,
                type: type,
                payloadJson: payloadJson,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<
                    $IntegrityEventsTableTable,
                    IntegrityEventsTableData
                  >(table),
                  BaseReferences<
                    _$DemoDatabase,
                    $IntegrityEventsTableTable,
                    IntegrityEventsTableData
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$IntegrityEventsTableTableProcessedTableManager =
    ProcessedTableManager<
      _$DemoDatabase,
      $IntegrityEventsTableTable,
      IntegrityEventsTableData,
      $$IntegrityEventsTableTableFilterComposer,
      $$IntegrityEventsTableTableOrderingComposer,
      $$IntegrityEventsTableTableAnnotationComposer,
      $$IntegrityEventsTableTableCreateCompanionBuilder,
      $$IntegrityEventsTableTableUpdateCompanionBuilder,
      (
        IntegrityEventsTableData,
        BaseReferences<
          _$DemoDatabase,
          $IntegrityEventsTableTable,
          IntegrityEventsTableData
        >,
      ),
      IntegrityEventsTableData,
      PrefetchHooks Function()
    >;
typedef $$IncidentReviewsTableTableCreateCompanionBuilder =
    IncidentReviewsTableCompanion Function({
      required String eventId,
      required int reviewVersion,
      required String payloadJson,
      Value<int> rowid,
    });
typedef $$IncidentReviewsTableTableUpdateCompanionBuilder =
    IncidentReviewsTableCompanion Function({
      Value<String> eventId,
      Value<int> reviewVersion,
      Value<String> payloadJson,
      Value<int> rowid,
    });

class $$IncidentReviewsTableTableFilterComposer
    extends Composer<_$DemoDatabase, $IncidentReviewsTableTable> {
  $$IncidentReviewsTableTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get eventId => $composableBuilder(
    column: $table.eventId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get reviewVersion => $composableBuilder(
    column: $table.reviewVersion,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnFilters(column),
  );
}

class $$IncidentReviewsTableTableOrderingComposer
    extends Composer<_$DemoDatabase, $IncidentReviewsTableTable> {
  $$IncidentReviewsTableTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get eventId => $composableBuilder(
    column: $table.eventId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get reviewVersion => $composableBuilder(
    column: $table.reviewVersion,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$IncidentReviewsTableTableAnnotationComposer
    extends Composer<_$DemoDatabase, $IncidentReviewsTableTable> {
  $$IncidentReviewsTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get eventId =>
      $composableBuilder(column: $table.eventId, builder: (column) => column);

  GeneratedColumn<int> get reviewVersion => $composableBuilder(
    column: $table.reviewVersion,
    builder: (column) => column,
  );

  GeneratedColumn<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => column,
  );
}

class $$IncidentReviewsTableTableTableManager
    extends
        RootTableManager<
          _$DemoDatabase,
          $IncidentReviewsTableTable,
          IncidentReviewsTableData,
          $$IncidentReviewsTableTableFilterComposer,
          $$IncidentReviewsTableTableOrderingComposer,
          $$IncidentReviewsTableTableAnnotationComposer,
          $$IncidentReviewsTableTableCreateCompanionBuilder,
          $$IncidentReviewsTableTableUpdateCompanionBuilder,
          (
            IncidentReviewsTableData,
            BaseReferences<
              _$DemoDatabase,
              $IncidentReviewsTableTable,
              IncidentReviewsTableData
            >,
          ),
          IncidentReviewsTableData,
          PrefetchHooks Function()
        > {
  $$IncidentReviewsTableTableTableManager(
    _$DemoDatabase db,
    $IncidentReviewsTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$IncidentReviewsTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$IncidentReviewsTableTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$IncidentReviewsTableTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> eventId = const Value.absent(),
                Value<int> reviewVersion = const Value.absent(),
                Value<String> payloadJson = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => IncidentReviewsTableCompanion(
                eventId: eventId,
                reviewVersion: reviewVersion,
                payloadJson: payloadJson,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String eventId,
                required int reviewVersion,
                required String payloadJson,
                Value<int> rowid = const Value.absent(),
              }) => IncidentReviewsTableCompanion.insert(
                eventId: eventId,
                reviewVersion: reviewVersion,
                payloadJson: payloadJson,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<
                    $IncidentReviewsTableTable,
                    IncidentReviewsTableData
                  >(table),
                  BaseReferences<
                    _$DemoDatabase,
                    $IncidentReviewsTableTable,
                    IncidentReviewsTableData
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$IncidentReviewsTableTableProcessedTableManager =
    ProcessedTableManager<
      _$DemoDatabase,
      $IncidentReviewsTableTable,
      IncidentReviewsTableData,
      $$IncidentReviewsTableTableFilterComposer,
      $$IncidentReviewsTableTableOrderingComposer,
      $$IncidentReviewsTableTableAnnotationComposer,
      $$IncidentReviewsTableTableCreateCompanionBuilder,
      $$IncidentReviewsTableTableUpdateCompanionBuilder,
      (
        IncidentReviewsTableData,
        BaseReferences<
          _$DemoDatabase,
          $IncidentReviewsTableTable,
          IncidentReviewsTableData
        >,
      ),
      IncidentReviewsTableData,
      PrefetchHooks Function()
    >;
typedef $$NotificationsTableTableCreateCompanionBuilder =
    NotificationsTableCompanion Function({
      required String notificationId,
      required String recipientId,
      Value<bool> isOutbox,
      Value<String?> dedupKey,
      required DateTime createdAtUtc,
      required String payloadJson,
      Value<int> rowid,
    });
typedef $$NotificationsTableTableUpdateCompanionBuilder =
    NotificationsTableCompanion Function({
      Value<String> notificationId,
      Value<String> recipientId,
      Value<bool> isOutbox,
      Value<String?> dedupKey,
      Value<DateTime> createdAtUtc,
      Value<String> payloadJson,
      Value<int> rowid,
    });

class $$NotificationsTableTableFilterComposer
    extends Composer<_$DemoDatabase, $NotificationsTableTable> {
  $$NotificationsTableTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get notificationId => $composableBuilder(
    column: $table.notificationId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get recipientId => $composableBuilder(
    column: $table.recipientId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isOutbox => $composableBuilder(
    column: $table.isOutbox,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get dedupKey => $composableBuilder(
    column: $table.dedupKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAtUtc => $composableBuilder(
    column: $table.createdAtUtc,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnFilters(column),
  );
}

class $$NotificationsTableTableOrderingComposer
    extends Composer<_$DemoDatabase, $NotificationsTableTable> {
  $$NotificationsTableTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get notificationId => $composableBuilder(
    column: $table.notificationId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get recipientId => $composableBuilder(
    column: $table.recipientId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isOutbox => $composableBuilder(
    column: $table.isOutbox,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get dedupKey => $composableBuilder(
    column: $table.dedupKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAtUtc => $composableBuilder(
    column: $table.createdAtUtc,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$NotificationsTableTableAnnotationComposer
    extends Composer<_$DemoDatabase, $NotificationsTableTable> {
  $$NotificationsTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get notificationId => $composableBuilder(
    column: $table.notificationId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get recipientId => $composableBuilder(
    column: $table.recipientId,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isOutbox =>
      $composableBuilder(column: $table.isOutbox, builder: (column) => column);

  GeneratedColumn<String> get dedupKey =>
      $composableBuilder(column: $table.dedupKey, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAtUtc => $composableBuilder(
    column: $table.createdAtUtc,
    builder: (column) => column,
  );

  GeneratedColumn<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => column,
  );
}

class $$NotificationsTableTableTableManager
    extends
        RootTableManager<
          _$DemoDatabase,
          $NotificationsTableTable,
          NotificationsTableData,
          $$NotificationsTableTableFilterComposer,
          $$NotificationsTableTableOrderingComposer,
          $$NotificationsTableTableAnnotationComposer,
          $$NotificationsTableTableCreateCompanionBuilder,
          $$NotificationsTableTableUpdateCompanionBuilder,
          (
            NotificationsTableData,
            BaseReferences<
              _$DemoDatabase,
              $NotificationsTableTable,
              NotificationsTableData
            >,
          ),
          NotificationsTableData,
          PrefetchHooks Function()
        > {
  $$NotificationsTableTableTableManager(
    _$DemoDatabase db,
    $NotificationsTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$NotificationsTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$NotificationsTableTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$NotificationsTableTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> notificationId = const Value.absent(),
                Value<String> recipientId = const Value.absent(),
                Value<bool> isOutbox = const Value.absent(),
                Value<String?> dedupKey = const Value.absent(),
                Value<DateTime> createdAtUtc = const Value.absent(),
                Value<String> payloadJson = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => NotificationsTableCompanion(
                notificationId: notificationId,
                recipientId: recipientId,
                isOutbox: isOutbox,
                dedupKey: dedupKey,
                createdAtUtc: createdAtUtc,
                payloadJson: payloadJson,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String notificationId,
                required String recipientId,
                Value<bool> isOutbox = const Value.absent(),
                Value<String?> dedupKey = const Value.absent(),
                required DateTime createdAtUtc,
                required String payloadJson,
                Value<int> rowid = const Value.absent(),
              }) => NotificationsTableCompanion.insert(
                notificationId: notificationId,
                recipientId: recipientId,
                isOutbox: isOutbox,
                dedupKey: dedupKey,
                createdAtUtc: createdAtUtc,
                payloadJson: payloadJson,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$NotificationsTableTable, NotificationsTableData>(
                    table,
                  ),
                  BaseReferences<
                    _$DemoDatabase,
                    $NotificationsTableTable,
                    NotificationsTableData
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$NotificationsTableTableProcessedTableManager =
    ProcessedTableManager<
      _$DemoDatabase,
      $NotificationsTableTable,
      NotificationsTableData,
      $$NotificationsTableTableFilterComposer,
      $$NotificationsTableTableOrderingComposer,
      $$NotificationsTableTableAnnotationComposer,
      $$NotificationsTableTableCreateCompanionBuilder,
      $$NotificationsTableTableUpdateCompanionBuilder,
      (
        NotificationsTableData,
        BaseReferences<
          _$DemoDatabase,
          $NotificationsTableTable,
          NotificationsTableData
        >,
      ),
      NotificationsTableData,
      PrefetchHooks Function()
    >;
typedef $$InterviewsTableTableCreateCompanionBuilder =
    InterviewsTableCompanion Function({
      required String interviewId,
      required String applicationId,
      required String status,
      required String payloadJson,
      Value<int> rowid,
    });
typedef $$InterviewsTableTableUpdateCompanionBuilder =
    InterviewsTableCompanion Function({
      Value<String> interviewId,
      Value<String> applicationId,
      Value<String> status,
      Value<String> payloadJson,
      Value<int> rowid,
    });

class $$InterviewsTableTableFilterComposer
    extends Composer<_$DemoDatabase, $InterviewsTableTable> {
  $$InterviewsTableTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get interviewId => $composableBuilder(
    column: $table.interviewId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get applicationId => $composableBuilder(
    column: $table.applicationId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnFilters(column),
  );
}

class $$InterviewsTableTableOrderingComposer
    extends Composer<_$DemoDatabase, $InterviewsTableTable> {
  $$InterviewsTableTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get interviewId => $composableBuilder(
    column: $table.interviewId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get applicationId => $composableBuilder(
    column: $table.applicationId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$InterviewsTableTableAnnotationComposer
    extends Composer<_$DemoDatabase, $InterviewsTableTable> {
  $$InterviewsTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get interviewId => $composableBuilder(
    column: $table.interviewId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get applicationId => $composableBuilder(
    column: $table.applicationId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => column,
  );
}

class $$InterviewsTableTableTableManager
    extends
        RootTableManager<
          _$DemoDatabase,
          $InterviewsTableTable,
          InterviewsTableData,
          $$InterviewsTableTableFilterComposer,
          $$InterviewsTableTableOrderingComposer,
          $$InterviewsTableTableAnnotationComposer,
          $$InterviewsTableTableCreateCompanionBuilder,
          $$InterviewsTableTableUpdateCompanionBuilder,
          (
            InterviewsTableData,
            BaseReferences<
              _$DemoDatabase,
              $InterviewsTableTable,
              InterviewsTableData
            >,
          ),
          InterviewsTableData,
          PrefetchHooks Function()
        > {
  $$InterviewsTableTableTableManager(
    _$DemoDatabase db,
    $InterviewsTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$InterviewsTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$InterviewsTableTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$InterviewsTableTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> interviewId = const Value.absent(),
                Value<String> applicationId = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<String> payloadJson = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => InterviewsTableCompanion(
                interviewId: interviewId,
                applicationId: applicationId,
                status: status,
                payloadJson: payloadJson,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String interviewId,
                required String applicationId,
                required String status,
                required String payloadJson,
                Value<int> rowid = const Value.absent(),
              }) => InterviewsTableCompanion.insert(
                interviewId: interviewId,
                applicationId: applicationId,
                status: status,
                payloadJson: payloadJson,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$InterviewsTableTable, InterviewsTableData>(
                    table,
                  ),
                  BaseReferences<
                    _$DemoDatabase,
                    $InterviewsTableTable,
                    InterviewsTableData
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$InterviewsTableTableProcessedTableManager =
    ProcessedTableManager<
      _$DemoDatabase,
      $InterviewsTableTable,
      InterviewsTableData,
      $$InterviewsTableTableFilterComposer,
      $$InterviewsTableTableOrderingComposer,
      $$InterviewsTableTableAnnotationComposer,
      $$InterviewsTableTableCreateCompanionBuilder,
      $$InterviewsTableTableUpdateCompanionBuilder,
      (
        InterviewsTableData,
        BaseReferences<
          _$DemoDatabase,
          $InterviewsTableTable,
          InterviewsTableData
        >,
      ),
      InterviewsTableData,
      PrefetchHooks Function()
    >;
typedef $$AuditEventsTableTableCreateCompanionBuilder =
    AuditEventsTableCompanion Function({
      required String auditId,
      required String targetType,
      required String targetId,
      required DateTime createdAtUtc,
      required String payloadJson,
      Value<int> rowid,
    });
typedef $$AuditEventsTableTableUpdateCompanionBuilder =
    AuditEventsTableCompanion Function({
      Value<String> auditId,
      Value<String> targetType,
      Value<String> targetId,
      Value<DateTime> createdAtUtc,
      Value<String> payloadJson,
      Value<int> rowid,
    });

class $$AuditEventsTableTableFilterComposer
    extends Composer<_$DemoDatabase, $AuditEventsTableTable> {
  $$AuditEventsTableTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get auditId => $composableBuilder(
    column: $table.auditId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get targetType => $composableBuilder(
    column: $table.targetType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get targetId => $composableBuilder(
    column: $table.targetId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAtUtc => $composableBuilder(
    column: $table.createdAtUtc,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnFilters(column),
  );
}

class $$AuditEventsTableTableOrderingComposer
    extends Composer<_$DemoDatabase, $AuditEventsTableTable> {
  $$AuditEventsTableTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get auditId => $composableBuilder(
    column: $table.auditId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get targetType => $composableBuilder(
    column: $table.targetType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get targetId => $composableBuilder(
    column: $table.targetId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAtUtc => $composableBuilder(
    column: $table.createdAtUtc,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$AuditEventsTableTableAnnotationComposer
    extends Composer<_$DemoDatabase, $AuditEventsTableTable> {
  $$AuditEventsTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get auditId =>
      $composableBuilder(column: $table.auditId, builder: (column) => column);

  GeneratedColumn<String> get targetType => $composableBuilder(
    column: $table.targetType,
    builder: (column) => column,
  );

  GeneratedColumn<String> get targetId =>
      $composableBuilder(column: $table.targetId, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAtUtc => $composableBuilder(
    column: $table.createdAtUtc,
    builder: (column) => column,
  );

  GeneratedColumn<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => column,
  );
}

class $$AuditEventsTableTableTableManager
    extends
        RootTableManager<
          _$DemoDatabase,
          $AuditEventsTableTable,
          AuditEventsTableData,
          $$AuditEventsTableTableFilterComposer,
          $$AuditEventsTableTableOrderingComposer,
          $$AuditEventsTableTableAnnotationComposer,
          $$AuditEventsTableTableCreateCompanionBuilder,
          $$AuditEventsTableTableUpdateCompanionBuilder,
          (
            AuditEventsTableData,
            BaseReferences<
              _$DemoDatabase,
              $AuditEventsTableTable,
              AuditEventsTableData
            >,
          ),
          AuditEventsTableData,
          PrefetchHooks Function()
        > {
  $$AuditEventsTableTableTableManager(
    _$DemoDatabase db,
    $AuditEventsTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AuditEventsTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AuditEventsTableTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AuditEventsTableTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> auditId = const Value.absent(),
                Value<String> targetType = const Value.absent(),
                Value<String> targetId = const Value.absent(),
                Value<DateTime> createdAtUtc = const Value.absent(),
                Value<String> payloadJson = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => AuditEventsTableCompanion(
                auditId: auditId,
                targetType: targetType,
                targetId: targetId,
                createdAtUtc: createdAtUtc,
                payloadJson: payloadJson,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String auditId,
                required String targetType,
                required String targetId,
                required DateTime createdAtUtc,
                required String payloadJson,
                Value<int> rowid = const Value.absent(),
              }) => AuditEventsTableCompanion.insert(
                auditId: auditId,
                targetType: targetType,
                targetId: targetId,
                createdAtUtc: createdAtUtc,
                payloadJson: payloadJson,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$AuditEventsTableTable, AuditEventsTableData>(
                    table,
                  ),
                  BaseReferences<
                    _$DemoDatabase,
                    $AuditEventsTableTable,
                    AuditEventsTableData
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$AuditEventsTableTableProcessedTableManager =
    ProcessedTableManager<
      _$DemoDatabase,
      $AuditEventsTableTable,
      AuditEventsTableData,
      $$AuditEventsTableTableFilterComposer,
      $$AuditEventsTableTableOrderingComposer,
      $$AuditEventsTableTableAnnotationComposer,
      $$AuditEventsTableTableCreateCompanionBuilder,
      $$AuditEventsTableTableUpdateCompanionBuilder,
      (
        AuditEventsTableData,
        BaseReferences<
          _$DemoDatabase,
          $AuditEventsTableTable,
          AuditEventsTableData
        >,
      ),
      AuditEventsTableData,
      PrefetchHooks Function()
    >;
typedef $$IdempotencyLedgerTableTableCreateCompanionBuilder =
    IdempotencyLedgerTableCompanion Function({
      required String actorId,
      required String operation,
      required String requestId,
      required String responseJson,
      required DateTime createdAtUtc,
      Value<int> rowid,
    });
typedef $$IdempotencyLedgerTableTableUpdateCompanionBuilder =
    IdempotencyLedgerTableCompanion Function({
      Value<String> actorId,
      Value<String> operation,
      Value<String> requestId,
      Value<String> responseJson,
      Value<DateTime> createdAtUtc,
      Value<int> rowid,
    });

class $$IdempotencyLedgerTableTableFilterComposer
    extends Composer<_$DemoDatabase, $IdempotencyLedgerTableTable> {
  $$IdempotencyLedgerTableTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get actorId => $composableBuilder(
    column: $table.actorId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get operation => $composableBuilder(
    column: $table.operation,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get requestId => $composableBuilder(
    column: $table.requestId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get responseJson => $composableBuilder(
    column: $table.responseJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAtUtc => $composableBuilder(
    column: $table.createdAtUtc,
    builder: (column) => ColumnFilters(column),
  );
}

class $$IdempotencyLedgerTableTableOrderingComposer
    extends Composer<_$DemoDatabase, $IdempotencyLedgerTableTable> {
  $$IdempotencyLedgerTableTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get actorId => $composableBuilder(
    column: $table.actorId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get operation => $composableBuilder(
    column: $table.operation,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get requestId => $composableBuilder(
    column: $table.requestId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get responseJson => $composableBuilder(
    column: $table.responseJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAtUtc => $composableBuilder(
    column: $table.createdAtUtc,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$IdempotencyLedgerTableTableAnnotationComposer
    extends Composer<_$DemoDatabase, $IdempotencyLedgerTableTable> {
  $$IdempotencyLedgerTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get actorId =>
      $composableBuilder(column: $table.actorId, builder: (column) => column);

  GeneratedColumn<String> get operation =>
      $composableBuilder(column: $table.operation, builder: (column) => column);

  GeneratedColumn<String> get requestId =>
      $composableBuilder(column: $table.requestId, builder: (column) => column);

  GeneratedColumn<String> get responseJson => $composableBuilder(
    column: $table.responseJson,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAtUtc => $composableBuilder(
    column: $table.createdAtUtc,
    builder: (column) => column,
  );
}

class $$IdempotencyLedgerTableTableTableManager
    extends
        RootTableManager<
          _$DemoDatabase,
          $IdempotencyLedgerTableTable,
          IdempotencyLedgerTableData,
          $$IdempotencyLedgerTableTableFilterComposer,
          $$IdempotencyLedgerTableTableOrderingComposer,
          $$IdempotencyLedgerTableTableAnnotationComposer,
          $$IdempotencyLedgerTableTableCreateCompanionBuilder,
          $$IdempotencyLedgerTableTableUpdateCompanionBuilder,
          (
            IdempotencyLedgerTableData,
            BaseReferences<
              _$DemoDatabase,
              $IdempotencyLedgerTableTable,
              IdempotencyLedgerTableData
            >,
          ),
          IdempotencyLedgerTableData,
          PrefetchHooks Function()
        > {
  $$IdempotencyLedgerTableTableTableManager(
    _$DemoDatabase db,
    $IdempotencyLedgerTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$IdempotencyLedgerTableTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$IdempotencyLedgerTableTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$IdempotencyLedgerTableTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> actorId = const Value.absent(),
                Value<String> operation = const Value.absent(),
                Value<String> requestId = const Value.absent(),
                Value<String> responseJson = const Value.absent(),
                Value<DateTime> createdAtUtc = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => IdempotencyLedgerTableCompanion(
                actorId: actorId,
                operation: operation,
                requestId: requestId,
                responseJson: responseJson,
                createdAtUtc: createdAtUtc,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String actorId,
                required String operation,
                required String requestId,
                required String responseJson,
                required DateTime createdAtUtc,
                Value<int> rowid = const Value.absent(),
              }) => IdempotencyLedgerTableCompanion.insert(
                actorId: actorId,
                operation: operation,
                requestId: requestId,
                responseJson: responseJson,
                createdAtUtc: createdAtUtc,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<
                    $IdempotencyLedgerTableTable,
                    IdempotencyLedgerTableData
                  >(table),
                  BaseReferences<
                    _$DemoDatabase,
                    $IdempotencyLedgerTableTable,
                    IdempotencyLedgerTableData
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$IdempotencyLedgerTableTableProcessedTableManager =
    ProcessedTableManager<
      _$DemoDatabase,
      $IdempotencyLedgerTableTable,
      IdempotencyLedgerTableData,
      $$IdempotencyLedgerTableTableFilterComposer,
      $$IdempotencyLedgerTableTableOrderingComposer,
      $$IdempotencyLedgerTableTableAnnotationComposer,
      $$IdempotencyLedgerTableTableCreateCompanionBuilder,
      $$IdempotencyLedgerTableTableUpdateCompanionBuilder,
      (
        IdempotencyLedgerTableData,
        BaseReferences<
          _$DemoDatabase,
          $IdempotencyLedgerTableTable,
          IdempotencyLedgerTableData
        >,
      ),
      IdempotencyLedgerTableData,
      PrefetchHooks Function()
    >;
typedef $$DemoMetaTableTableCreateCompanionBuilder =
    DemoMetaTableCompanion Function({
      required String key,
      required String value,
      Value<int> rowid,
    });
typedef $$DemoMetaTableTableUpdateCompanionBuilder =
    DemoMetaTableCompanion Function({
      Value<String> key,
      Value<String> value,
      Value<int> rowid,
    });

class $$DemoMetaTableTableFilterComposer
    extends Composer<_$DemoDatabase, $DemoMetaTableTable> {
  $$DemoMetaTableTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnFilters(column),
  );
}

class $$DemoMetaTableTableOrderingComposer
    extends Composer<_$DemoDatabase, $DemoMetaTableTable> {
  $$DemoMetaTableTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$DemoMetaTableTableAnnotationComposer
    extends Composer<_$DemoDatabase, $DemoMetaTableTable> {
  $$DemoMetaTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);
}

class $$DemoMetaTableTableTableManager
    extends
        RootTableManager<
          _$DemoDatabase,
          $DemoMetaTableTable,
          DemoMetaTableData,
          $$DemoMetaTableTableFilterComposer,
          $$DemoMetaTableTableOrderingComposer,
          $$DemoMetaTableTableAnnotationComposer,
          $$DemoMetaTableTableCreateCompanionBuilder,
          $$DemoMetaTableTableUpdateCompanionBuilder,
          (
            DemoMetaTableData,
            BaseReferences<
              _$DemoDatabase,
              $DemoMetaTableTable,
              DemoMetaTableData
            >,
          ),
          DemoMetaTableData,
          PrefetchHooks Function()
        > {
  $$DemoMetaTableTableTableManager(_$DemoDatabase db, $DemoMetaTableTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DemoMetaTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$DemoMetaTableTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$DemoMetaTableTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> key = const Value.absent(),
            Value<String> value = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) => DemoMetaTableCompanion(key: key, value: value, rowid: rowid),
          createCompanionCallback:
              ({
                required String key,
                required String value,
                Value<int> rowid = const Value.absent(),
              }) => DemoMetaTableCompanion.insert(
                key: key,
                value: value,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$DemoMetaTableTable, DemoMetaTableData>(table),
                  BaseReferences<
                    _$DemoDatabase,
                    $DemoMetaTableTable,
                    DemoMetaTableData
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$DemoMetaTableTableProcessedTableManager =
    ProcessedTableManager<
      _$DemoDatabase,
      $DemoMetaTableTable,
      DemoMetaTableData,
      $$DemoMetaTableTableFilterComposer,
      $$DemoMetaTableTableOrderingComposer,
      $$DemoMetaTableTableAnnotationComposer,
      $$DemoMetaTableTableCreateCompanionBuilder,
      $$DemoMetaTableTableUpdateCompanionBuilder,
      (
        DemoMetaTableData,
        BaseReferences<_$DemoDatabase, $DemoMetaTableTable, DemoMetaTableData>,
      ),
      DemoMetaTableData,
      PrefetchHooks Function()
    >;

class $DemoDatabaseManager {
  final _$DemoDatabase _db;
  $DemoDatabaseManager(this._db);
  $$JobsTableTableTableManager get jobsTable =>
      $$JobsTableTableTableManager(_db, _db.jobsTable);
  $$ApplicationDraftsTableTableTableManager get applicationDraftsTable =>
      $$ApplicationDraftsTableTableTableManager(
        _db,
        _db.applicationDraftsTable,
      );
  $$ApplicationsTableTableTableManager get applicationsTable =>
      $$ApplicationsTableTableTableManager(_db, _db.applicationsTable);
  $$CvDocumentsTableTableTableManager get cvDocumentsTable =>
      $$CvDocumentsTableTableTableManager(_db, _db.cvDocumentsTable);
  $$CvInsightsTableTableTableManager get cvInsightsTable =>
      $$CvInsightsTableTableTableManager(_db, _db.cvInsightsTable);
  $$DecisionsTableTableTableManager get decisionsTable =>
      $$DecisionsTableTableTableManager(_db, _db.decisionsTable);
  $$QuestionsTableTableTableManager get questionsTable =>
      $$QuestionsTableTableTableManager(_db, _db.questionsTable);
  $$AssessmentsTableTableTableManager get assessmentsTable =>
      $$AssessmentsTableTableTableManager(_db, _db.assessmentsTable);
  $$AssessmentSnapshotsTableTableTableManager get assessmentSnapshotsTable =>
      $$AssessmentSnapshotsTableTableTableManager(
        _db,
        _db.assessmentSnapshotsTable,
      );
  $$MonitoringPoliciesTableTableTableManager get monitoringPoliciesTable =>
      $$MonitoringPoliciesTableTableTableManager(
        _db,
        _db.monitoringPoliciesTable,
      );
  $$InvitationsTableTableTableManager get invitationsTable =>
      $$InvitationsTableTableTableManager(_db, _db.invitationsTable);
  $$AttemptsTableTableTableManager get attemptsTable =>
      $$AttemptsTableTableTableManager(_db, _db.attemptsTable);
  $$AnswerDraftsTableTableTableManager get answerDraftsTable =>
      $$AnswerDraftsTableTableTableManager(_db, _db.answerDraftsTable);
  $$ExamResultsTableTableTableManager get examResultsTable =>
      $$ExamResultsTableTableTableManager(_db, _db.examResultsTable);
  $$IntegrityEventsTableTableTableManager get integrityEventsTable =>
      $$IntegrityEventsTableTableTableManager(_db, _db.integrityEventsTable);
  $$IncidentReviewsTableTableTableManager get incidentReviewsTable =>
      $$IncidentReviewsTableTableTableManager(_db, _db.incidentReviewsTable);
  $$NotificationsTableTableTableManager get notificationsTable =>
      $$NotificationsTableTableTableManager(_db, _db.notificationsTable);
  $$InterviewsTableTableTableManager get interviewsTable =>
      $$InterviewsTableTableTableManager(_db, _db.interviewsTable);
  $$AuditEventsTableTableTableManager get auditEventsTable =>
      $$AuditEventsTableTableTableManager(_db, _db.auditEventsTable);
  $$IdempotencyLedgerTableTableTableManager get idempotencyLedgerTable =>
      $$IdempotencyLedgerTableTableTableManager(
        _db,
        _db.idempotencyLedgerTable,
      );
  $$DemoMetaTableTableTableManager get demoMetaTable =>
      $$DemoMetaTableTableTableManager(_db, _db.demoMetaTable);
}
