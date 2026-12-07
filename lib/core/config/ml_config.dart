class MlConfig {
  const MlConfig({
    required this.apiUrl,
    required this.apiKey,
    this.aiApiUrl = '',
    this.aiApiKey = '',
  });

  static const environment = MlConfig(
    apiUrl: String.fromEnvironment('ML_API_URL'),
    apiKey: String.fromEnvironment('ML_API_KEY'),
    aiApiUrl: String.fromEnvironment('AI_API_URL'),
    aiApiKey: String.fromEnvironment('AI_API_KEY'),
  );

  final String apiUrl, apiKey, aiApiUrl, aiApiKey;

  bool get hasEndpoint => apiUrl.trim().isNotEmpty;

  Uri? get endpointOrNull {
    final raw = apiUrl.trim();
    if (raw.isEmpty) return null;
    final uri = Uri.tryParse(raw);
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
      return null;
    }
    return uri;
  }

  Uri get endpoint {
    final uri = endpointOrNull;
    if (uri == null) {
      throw const FormatException(
        'ML_API_URL belum diatur di environment (.env).',
      );
    }
    return uri;
  }
}
