/// Redacts sensitive tokens, query strings, emails, and key material from logs.
abstract final class Redactor {
  static final RegExp _bearerPattern = RegExp(
    r'(Bearer\s+)[A-Za-z0-9\-._~+/]+=*',
    caseSensitive: false,
  );
  static final RegExp _jwtPattern = RegExp(
    r'\beyJ[A-Za-z0-9_-]{8,}\.[A-Za-z0-9_-]{8,}\.[A-Za-z0-9_-]{8,}\b',
  );
  static final RegExp _emailPattern = RegExp(
    r'\b[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}\b',
  );
  static final RegExp _queryPattern = RegExp(r'(https?://[^\s?#]+)\?[^\s#]+');
  static final RegExp _keyPattern = RegExp(
    r'\b(sb_secret_[A-Za-z0-9_-]+|gsk_[A-Za-z0-9_-]+|apikey[=:]\s*[^\s,;]+)',
    caseSensitive: false,
  );

  /// Scrubs tokens, emails, URL query strings, and API keys from [input].
  static String scrub(String input) {
    var out = input;
    out = out.replaceAllMapped(_bearerPattern, (m) => '${m[1]}[REDACTED]');
    out = out.replaceAll(_jwtPattern, '[REDACTED_JWT]');
    out = out.replaceAll(_keyPattern, '[REDACTED_SECRET]');
    out = out.replaceAllMapped(_queryPattern, (m) => '${m[1]}?[REDACTED]');
    out = out.replaceAll(_emailPattern, '[REDACTED_EMAIL]');
    return out;
  }

  /// Strips directory separators and unsafe characters from uploaded filenames.
  static String sanitizeFilename(String rawFilename) {
    final base = rawFilename.split(RegExp(r'[/\\]')).last.trim();
    final cleaned = base.replaceAll(RegExp(r'[^A-Za-z0-9._ -]'), '_');
    if (cleaned.isEmpty || cleaned == '.' || cleaned == '..') {
      return 'document.pdf';
    }
    return cleaned.length > 120 ? cleaned.substring(0, 120) : cleaned;
  }
}
