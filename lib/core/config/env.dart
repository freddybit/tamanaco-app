/// Environment configuration loaded strictly at build/run time via
/// `--dart-define=API_BASE_URL=...`.
///
/// No production URLs, tokens, or secrets are hardcoded in source code.
final class Env {
  const Env._();

  static const String apiBaseUrl = String.fromEnvironment('API_BASE_URL');

  static bool get isApiConfigured => apiBaseUrl.trim().isNotEmpty;

  static String get normalizedApiBaseUrl {
    final trimmed = apiBaseUrl.trim();
    if (trimmed.endsWith('/')) {
      return trimmed.substring(0, trimmed.length - 1);
    }
    return trimmed;
  }
}
