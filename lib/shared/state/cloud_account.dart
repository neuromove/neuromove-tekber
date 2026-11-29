import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final supabaseClientProvider = Provider<SupabaseClient?>(
  (ref) => null,
  dependencies: const [],
);
final accountIdProvider = Provider<String?>(
  (ref) => null,
  dependencies: const [],
);
final accountNameProvider = Provider<String?>(
  (ref) => null,
  dependencies: const [],
);

// shortcut: Health data stays local per account until consented cloud sync is added.
String accountStorageKey(String key, String? accountId) =>
    accountId == null ? key : 'account_${accountId}_$key';
