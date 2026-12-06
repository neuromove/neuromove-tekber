class MlConfig {
  const MlConfig({
    required this.apiUrl,
    required this.apiKey,
    this.aiApiUrl = '',
    this.aiApiKey = '',
  });

  static const defaultEndpoint = 'https://neuromove-api.onrender.com/predict';

  static const environment = MlConfig(
    apiUrl: String.fromEnvironment('ML_API_URL'),
    apiKey: String.fromEnvironment('ML_API_KEY'),
    aiApiUrl: String.fromEnvironment('AI_API_URL'),
    aiApiKey: String.fromEnvironment('AI_API_KEY'),
  );

  final String apiUrl, apiKey, aiApiUrl, aiApiKey;

  Uri get endpoint =>
      Uri.parse(apiUrl.trim().isEmpty ? defaultEndpoint : apiUrl.trim());
}
