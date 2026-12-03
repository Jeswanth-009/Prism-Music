/// Shared PII and secret redaction utility for crash logs and diagnostic exports.
class PiiSanitizer {
  PiiSanitizer._();

  static final List<(RegExp, String Function(Match))> _rules = [
    // Authorization headers (Bearer / Basic)
    (
      RegExp(r'\b(Bearer|Basic)\s+[A-Za-z0-9+/=._-]{6,}', caseSensitive: false),
      (m) => '${m.group(1)} [REDACTED_TOKEN]',
    ),
    // Sentry DSNs with embedded keys (https://key@host/id)
    (
      RegExp(r'https?://[^/\s@]+@[^\s/]+/\d+', caseSensitive: false),
      (_) => '[REDACTED_DSN]',
    ),
    // URL query strings (even short ones like ?pin=1234 or ?sk=abc)
    (
      RegExp(r'\?[A-Za-z0-9_=&%+.:\-/@]+'),
      (_) => '?[REDACTED_PARAMS]',
    ),
    // Sensitive HTTP headers
    (
      RegExp(
        r'\b(X-Party-Pin|X-Sentry-Auth|Cookie|Set-Cookie)\s*:\s*[^\r\n]+',
        caseSensitive: false,
      ),
      (m) => '${m.group(1)}: [REDACTED]',
    ),
    // JSON or key=value credentials/secrets/tokens/PINs
    (
      RegExp(
        r'''(["']?(?:password|passwd|client_secret|api_secret|api_key|api_sig|access_token|refresh_token|session_key|secret|token|sk|pin)["']?\s*[:=]\s*["']?)(?!\[REDACTED)([^\s"',}&)\]]+)''',
        caseSensitive: false,
      ),
      (m) => '${m.group(1)}[REDACTED_SECRET]',
    ),
    // Email addresses
    (
      RegExp(r'[A-Za-z0-9_.+-]+@[A-Za-z0-9-]+\.[A-Za-z0-9-.]+'),
      (_) => '[REDACTED_EMAIL]',
    ),
    // IPv4 addresses
    (
      RegExp(r'\b(?:\d{1,3}\.){3}\d{1,3}\b'),
      (_) => '[REDACTED_IP]',
    ),
    // IPv6 addresses (full or compressed with >= 2 colons)
    (
      RegExp(r'\b(?:[0-9a-fA-F]{1,4}:){2,7}[0-9a-fA-F]{0,4}\b'),
      (_) => '[REDACTED_IP]',
    ),
    // Windows user paths (case-insensitive)
    (
      RegExp(
        r'''[A-Za-z]:\\(?:Users|Documents|Downloads|AppData)\\[^\s"'`,)]+''',
        caseSensitive: false,
      ),
      (_) => '[REDACTED_USER_PATH]',
    ),
    // Unix / macOS / Android user & external storage paths
    (
      RegExp(
        r'''/(?:Users/[^/\s]+|home/[^/\s]+|data/user/\d+/[^/\s]+|storage/emulated/\d+/[^\s"'`,)]+)[^\s"'`,)]*''',
      ),
      (_) => '[REDACTED_USER_PATH]',
    ),
  ];

  static String sanitize(String text) {
    if (text.isEmpty) return text;
    var result = text;
    for (final (pattern, replacer) in _rules) {
      result = result.replaceAllMapped(pattern, replacer);
    }
    return result;
  }
}
