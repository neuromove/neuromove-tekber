import 'package:flutter/foundation.dart';

class SupabaseConfig {
  const SupabaseConfig({required this.url, required this.publishableKey});
  static const environment = SupabaseConfig(
    url: String.fromEnvironment('SUPABASE_URL'),
    publishableKey: String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY'),
  );
  final String url, publishableKey;
  static const mobileAuthRedirectUrl =
      'com.neuromove.neuromove://auth-callback';
  static String? get authRedirectUrl =>
      !kIsWeb &&
          (defaultTargetPlatform == TargetPlatform.android ||
              defaultTargetPlatform == TargetPlatform.iOS)
      ? mobileAuthRedirectUrl
      : null;

  static bool isMobileAuthCallback(Uri uri) {
    if (uri.scheme != 'com.neuromove.neuromove' ||
        uri.host != 'auth-callback' ||
        uri.userInfo.isNotEmpty ||
        uri.hasPort ||
        (uri.path.isNotEmpty && uri.path != '/')) {
      return false;
    }
    try {
      final parameters = {
        ...uri.queryParameters,
        ...Uri.splitQueryString(uri.fragment),
      };
      // Accept PKCE codes and verification errors, never implicit bearer tokens.
      if (parameters.containsKey('access_token') ||
          parameters.containsKey('refresh_token')) {
        return false;
      }
      return parameters.containsKey('code') ||
          parameters.containsKey('error') ||
          parameters.containsKey('error_code') ||
          parameters.containsKey('error_description');
    } on FormatException {
      return false;
    }
  }

  bool get enabled => url.isNotEmpty || publishableKey.isNotEmpty;

  void validate() {
    if (!enabled) return;
    final uri = Uri.tryParse(url);
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment) {
      throw const FormatException(
        'SUPABASE_URL harus berupa URL HTTPS proyek.',
      );
    }
    if (!RegExp(r'^sb_publishable_[A-Za-z0-9_-]+$').hasMatch(publishableKey)) {
      throw const FormatException(
        'Gunakan SUPABASE_PUBLISHABLE_KEY. Secret key dan service_role tidak boleh dipakai di aplikasi.',
      );
    }
  }
}
