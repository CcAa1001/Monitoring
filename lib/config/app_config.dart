class AppConfig {
  static const bool useSupabase = bool.fromEnvironment('USE_SUPABASE', defaultValue: true);

  static const String _defaultUrl = 'https://toldmzruqfktoxkmtrax.supabase.co';
  static const String _defaultKey = 'sb_publishable_IK8ApbE93hvvAJm3TllVNA__w0n8qlw';

  static const libraryTrial = bool.fromEnvironment('LIBRARY_TRIAL');
  static const researchServer = libraryTrial && useSupabase && bool.fromEnvironment('RESEARCH_SERVER');

  static bool isResearchProject(String url, String key) {
    final uri = Uri.tryParse(url);
    return uri != null &&
        RegExp(r'^https://[a-z0-9]{20}\.supabase\.co/?$').hasMatch(url) &&
        uri.host != Uri.parse(_defaultUrl).host &&
        key != _defaultKey &&
        RegExp(r'^sb_publishable_[a-zA-Z0-9_-]{16,128}$').hasMatch(key);
  }

  static const supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: libraryTrial ? '' : _defaultUrl,
  );
  static const supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: libraryTrial ? '' : _defaultKey,
  );
  // A provisioned study build must never silently switch to a cached project.
  static const bool fixedResearchProject =
      researchServer && (supabaseUrl != '' || supabaseAnonKey != '');

  static const borrowers = String.fromEnvironment(
    'BORROWER_OPTIONS',
    defaultValue: libraryTrial ? 'P01|P02|P03' : '',
  );

  static bool get validBackend {
    if (!useSupabase) return true;
    final uri = Uri.tryParse(supabaseUrl);
    return uri != null &&
        uri.scheme == 'https' &&
        uri.host.isNotEmpty &&
        supabaseAnonKey.trim().isNotEmpty &&
        (!libraryTrial ||
            (uri.host == '127.0.0.1' ||
                (supabaseAnonKey.startsWith('sb_publishable_') &&
                    (uri.host == Uri.parse(_defaultUrl).host) == (supabaseAnonKey == _defaultKey))));
  }
}
