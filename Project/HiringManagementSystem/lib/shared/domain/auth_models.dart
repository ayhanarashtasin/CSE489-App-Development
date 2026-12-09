import 'json_utils.dart';

/// Canonical role vocabulary (architecture.md section 4).
enum UserRole {
  candidate,
  hrReviewer,
  hrManager;

  bool get isHr => this == hrReviewer || this == hrManager;
  bool get isCandidate => this == candidate;
}

class UserSession {
  UserSession({
    required this.userId,
    required this.displayName,
    required this.email,
    required this.role,
    this.organizationId,
    this.organizationName,
    List<String> permissions = const <String>[],
    required this.demoMode,
    this.needsCompanySetup = false,
  }) : permissions = List<String>.unmodifiable(permissions);

  final String userId;
  final String displayName;
  final String email;
  final UserRole role;
  final String? organizationId;
  final String? organizationName;
  final List<String> permissions;
  final bool demoMode;

  /// Connected HR account that has not registered its company yet.
  final bool needsCompanySetup;

  bool hasPermission(String permission) => permissions.contains(permission);

  UserSession copyWith({
    String? displayName,
    String? email,
    UserRole? role,
    String? organizationId,
    String? organizationName,
    List<String>? permissions,
    bool? demoMode,
    bool? needsCompanySetup,
  }) {
    return UserSession(
      userId: userId,
      displayName: displayName ?? this.displayName,
      email: email ?? this.email,
      role: role ?? this.role,
      organizationId: organizationId ?? this.organizationId,
      organizationName: organizationName ?? this.organizationName,
      permissions: permissions ?? this.permissions,
      demoMode: demoMode ?? this.demoMode,
      needsCompanySetup: needsCompanySetup ?? this.needsCompanySetup,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'userId': userId,
    'displayName': displayName,
    'email': email,
    'role': role.name,
    'organizationId': organizationId,
    'organizationName': organizationName,
    'permissions': permissions,
    'demoMode': demoMode,
  };

  factory UserSession.fromJson(Map<String, Object?> json) => UserSession(
    userId: json['userId']! as String,
    displayName: json['displayName']! as String,
    email: json['email']! as String,
    role: parseEnum(UserRole.values, json['role']),
    organizationId: json['organizationId'] as String?,
    organizationName: json['organizationName'] as String?,
    permissions: parseStringList(json['permissions']),
    demoMode: json['demoMode']! as bool,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is UserSession &&
          other.userId == userId &&
          other.displayName == displayName &&
          other.email == email &&
          other.role == role &&
          other.organizationId == organizationId &&
          other.organizationName == organizationName &&
          listEquals(other.permissions, permissions) &&
          other.demoMode == demoMode &&
          other.needsCompanySetup == needsCompanySetup);

  @override
  int get hashCode => Object.hash(
    userId,
    displayName,
    email,
    role,
    organizationId,
    organizationName,
    Object.hashAll(permissions),
    demoMode,
    needsCompanySetup,
  );
}

class CandidateProfile {
  CandidateProfile({
    required this.candidateId,
    required this.displayName,
    required this.email,
    this.phone,
    this.education,
    List<String> skills = const <String>[],
    List<String> portfolioUrls = const <String>[],
    required this.updatedAt,
  }) : skills = List<String>.unmodifiable(skills),
       portfolioUrls = List<String>.unmodifiable(portfolioUrls);

  final String candidateId;
  final String displayName;
  final String email;
  final String? phone;
  final String? education;
  final List<String> skills;
  final List<String> portfolioUrls;
  final DateTime updatedAt;

  CandidateProfile copyWith({
    String? displayName,
    String? email,
    String? phone,
    bool clearPhone = false,
    String? education,
    bool clearEducation = false,
    List<String>? skills,
    List<String>? portfolioUrls,
    DateTime? updatedAt,
  }) {
    return CandidateProfile(
      candidateId: candidateId,
      displayName: displayName ?? this.displayName,
      email: email ?? this.email,
      phone: clearPhone ? null : (phone ?? this.phone),
      education: clearEducation ? null : (education ?? this.education),
      skills: skills ?? this.skills,
      portfolioUrls: portfolioUrls ?? this.portfolioUrls,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'candidateId': candidateId,
    'displayName': displayName,
    'email': email,
    'phone': phone,
    'education': education,
    'skills': skills,
    'portfolioUrls': portfolioUrls,
    'updatedAt': updatedAt.toUtc().toIso8601String(),
  };

  factory CandidateProfile.fromJson(Map<String, Object?> json) =>
      CandidateProfile(
        candidateId: json['candidateId']! as String,
        displayName: json['displayName']! as String,
        email: json['email']! as String,
        phone: json['phone'] as String?,
        education: json['education'] as String?,
        skills: parseStringList(json['skills']),
        portfolioUrls: parseStringList(json['portfolioUrls']),
        updatedAt: parseUtc(json['updatedAt']),
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CandidateProfile &&
          other.candidateId == candidateId &&
          other.displayName == displayName &&
          other.email == email &&
          other.phone == phone &&
          other.education == education &&
          listEquals(other.skills, skills) &&
          listEquals(other.portfolioUrls, portfolioUrls) &&
          other.updatedAt.toUtc() == updatedAt.toUtc());

  @override
  int get hashCode => Object.hash(
    candidateId,
    displayName,
    email,
    phone,
    education,
    Object.hashAll(skills),
    Object.hashAll(portfolioUrls),
    updatedAt.toUtc(),
  );
}
