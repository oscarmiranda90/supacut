/// Centralised API configuration.
///
/// Set the API base URL via the `--dart-define=API_BASE_URL=https://…`
/// flag at build time, or leave it at the development default.
///
/// Examples:
///   flutter run  --dart-define=API_BASE_URL=http://localhost:3000
///   flutter build web --dart-define=API_BASE_URL=https://your-api.vercel.app
class ApiConfig {
  ApiConfig._();

  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://localhost:3000',
  );

  static String get transcribeUrl => '$baseUrl/api/transcribe';
  static String get cutUrl => '$baseUrl/api/cut';
  static String get exportUrl => '$baseUrl/api/export';
}
