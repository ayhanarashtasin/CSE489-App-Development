/// Compile-time application mode selection.
///
/// Demo mode makes no network calls to Supabase or Groq. Connected mode fails
/// closed if required public Supabase configuration is absent or non-HTTPS.
enum AppMode {
  demo,
  connected;

  static AppMode parse(String raw) {
    return switch (raw.trim().toLowerCase()) {
      'connected' => AppMode.connected,
      _ => AppMode.demo,
    };
  }
}

/// Non-secret compile-time environment configuration.
///
/// Secret keys (Supabase secret key, Groq API key, DB credentials) must NEVER
/// be passed into or stored in the Android client.
class AppConfig {
  const AppConfig({
    required this.mode,
    this.supabaseUrl = '',
    this.supabasePublishableKey = '',
  });

  factory AppConfig.fromEnvironment() {
    const rawMode = String.fromEnvironment('APP_MODE', defaultValue: 'demo');
    const url = String.fromEnvironment('SUPABASE_URL', defaultValue: '');
    const publishableKey = String.fromEnvironment(
      'SUPABASE_PUBLISHABLE_KEY',
      defaultValue: '',
    );
    return AppConfig(
      mode: AppMode.parse(rawMode),
      supabaseUrl: url.trim(),
      supabasePublishableKey: publishableKey.trim(),
    );
  }

  final AppMode mode;
  final String supabaseUrl;
  final String supabasePublishableKey;

  bool get isDemo => mode == AppMode.demo;
  bool get isConnected => mode == AppMode.connected;

  /// Connected mode requires an HTTPS Supabase project URL and publishable key.
  /// Localhost HTTP is permitted only when explicitly targeting local Supabase
  /// during development (`127.0.0.1` or `10.0.2.2` Android emulator loopback).
  bool get hasValidConnectedConfig {
    if (!isConnected) return false;
    if (supabaseUrl.isEmpty || supabasePublishableKey.isEmpty) return false;
    final uri = Uri.tryParse(supabaseUrl);
    if (uri == null || !uri.hasAuthority || uri.host.isEmpty) return false;
    if (uri.scheme == 'https') return true;
    if (uri.scheme == 'http' &&
        (uri.host == '127.0.0.1' ||
            uri.host == 'localhost' ||
            uri.host == '10.0.2.2')) {
      return true;
    }
    return false;
  }

  /// Fail-closed check: connected mode with invalid config must NOT fall back
  /// to demo mode.
  String? get configurationError {
    if (isDemo) return null;
    if (!hasValidConnectedConfig) {
      return 'Connected mode requires a valid HTTPS SUPABASE_URL and '
          'SUPABASE_PUBLISHABLE_KEY. Demo fallback is disabled in connected builds.';
    }
    return null;
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is AppConfig &&
            other.mode == mode &&
            other.supabaseUrl == supabaseUrl &&
            other.supabasePublishableKey == supabasePublishableKey);
  }

  @override
  int get hashCode => Object.hash(mode, supabaseUrl, supabasePublishableKey);
}
