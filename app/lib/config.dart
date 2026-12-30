/// Values set at build time with `--dart-define`. All three are public
/// identifiers; the database rules are what protect the data.
abstract final class Config {
  /// The same as `version` in pubspec.yaml; a test compares the two.
  static const version = '10.0.0';

  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabaseKey = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');
  static const googleWebClientId = String.fromEnvironment('GOOGLE_WEB_CLIENT_ID');

  static const isConnected = supabaseUrl != '' && supabaseKey != '';
  static const hasGoogleSignIn = googleWebClientId != '';
}
