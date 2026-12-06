import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app/app.dart';
import 'shared/state/app_state.dart';
import 'core/config/supabase_config.dart';
import 'features/auth/supabase_session_gate.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      statusBarBrightness: Brightness.light,
    ),
  );
  final preferences = await SharedPreferences.getInstance();
  SupabaseClient? client;
  try {
    const config = SupabaseConfig.environment;
    config.validate();
    if (config.enabled) {
      await Supabase.initialize(
        url: config.url,
        publishableKey: config.publishableKey,
        authOptions: FlutterAuthClientOptions(
          authFlowType: AuthFlowType.pkce,
          detectSessionInUriPredicate: kIsWeb
              ? null
              : SupabaseConfig.isMobileAuthCallback,
        ),
        debug: false,
      );
      client = Supabase.instance.client;
    }
  } catch (_) {
    runApp(
      const MaterialApp(
        home: Scaffold(
          body: SafeArea(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Supabase belum dapat disiapkan. Periksa konfigurasi URL dan publishable key, lalu jalankan ulang aplikasi.',
              ),
            ),
          ),
        ),
      ),
    );
    return;
  }
  runApp(
    ProviderScope(
      overrides: [preferencesProvider.overrideWithValue(preferences)],
      child: client == null
          ? const NeuroMoveApp()
          : SupabaseSessionGate(client: client),
    ),
  );
}
