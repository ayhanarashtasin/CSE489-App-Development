/// Validates incoming demo invitation links and internal redirect paths.
///
/// Rejects open redirects, non-allowlisted external hosts, path traversal,
/// and query-based role or privilege escalation attempts.
abstract final class DeepLinkValidator {
  static final RegExp _safeOpaqueId = RegExp(r'^[A-Za-z0-9_-]{3,64}$');

  /// Extracts a validated job ID from either an app route (`/apply/<id>`) or
  /// an allowlisted demo link (`https://example.invalid/apply/<id>`).
  ///
  /// Returns `null` if malformed, non-allowlisted, or containing unsafe segments.
  static String? parseJobIdFromLink(String rawInput) {
    final trimmed = rawInput.trim();
    if (trimmed.isEmpty) return null;

    if (trimmed.startsWith('/apply/')) {
      final uri = Uri.tryParse(trimmed);
      if (uri == null || uri.hasQuery || uri.hasFragment) return null;
      if (uri.pathSegments.length != 2 || uri.pathSegments[0] != 'apply') {
        return null;
      }
      final jobId = uri.pathSegments[1];
      return isValidOpaqueId(jobId) ? jobId : null;
    }

    final uri = Uri.tryParse(trimmed);
    if (uri == null || !uri.hasScheme || !uri.hasAuthority) return null;
    if (uri.scheme != 'https') return null;
    if (uri.host.toLowerCase() != 'example.invalid') return null;
    if (uri.hasQuery || uri.hasFragment) return null;
    if (uri.pathSegments.length != 2 || uri.pathSegments[0] != 'apply') {
      return null;
    }
    final jobId = uri.pathSegments[1];
    return isValidOpaqueId(jobId) ? jobId : null;
  }

  /// Validates an internal route path before storing as a post-login redirect.
  static String? sanitizeInternalRedirect(String? rawLocation) {
    if (rawLocation == null) return null;
    final trimmed = rawLocation.trim();
    if (trimmed.isEmpty ||
        !trimmed.startsWith('/') ||
        trimmed.startsWith('//') ||
        trimmed.contains('://') ||
        trimmed.contains('..')) {
      return null;
    }
    final uri = Uri.tryParse(trimmed);
    if (uri == null || uri.hasAuthority || uri.hasQuery || uri.hasFragment) {
      return null;
    }
    final path = uri.path;
    const allowedPrefixes = <String>[
      '/apply/',
      '/candidate/',
      '/hr/',
      '/exam/',
      '/attempt/',
      '/notifications',
      '/settings',
      '/privacy',
      '/help',
    ];
    for (final prefix in allowedPrefixes) {
      if (path == prefix || path.startsWith(prefix)) {
        return path;
      }
    }
    return null;
  }

  static bool isValidOpaqueId(String id) => _safeOpaqueId.hasMatch(id);

  /// Formats the clearly labeled demo invitation link for [jobId].
  static String formatDemoJobLink(String jobId) =>
      'https://example.invalid/apply/$jobId';
}
