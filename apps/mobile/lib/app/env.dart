/// Compile-time configuration passed with
/// `--dart-define-from-file=env/dev.json`.
///
/// Only public values are allowed here (Supabase URL and anon key). Secrets
/// such as Gemini or R2 keys live on the server – see AI_GUIDE rule 1.
class AppEnv {
  const new({required this.supabaseUrl, required this.supabaseAnonKey});

  /// Reads values injected by `--dart-define`/`--dart-define-from-file`.
  factory fromDefines() => const AppEnv(
    supabaseUrl: String.fromEnvironment('SUPABASE_URL'),
    supabaseAnonKey: String.fromEnvironment('SUPABASE_ANON_KEY'),
  );

  final String supabaseUrl;
  final String supabaseAnonKey;

  /// True when both values are present and the URL is a valid http(s) URL.
  bool get isConfigured {
    final uri = Uri.tryParse(supabaseUrl);
    final validUrl =
        uri != null &&
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host.isNotEmpty;
    return validUrl && supabaseAnonKey.isNotEmpty;
  }
}
