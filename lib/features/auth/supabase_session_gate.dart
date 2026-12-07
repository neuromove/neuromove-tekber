import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../app/app.dart';
import '../../app/router.dart';
import '../../app/theme/app_theme.dart';
import '../../shared/state/cloud_account.dart';
import '../../shared/widgets/widgets.dart';
import 'auth_screen.dart';
import 'password_recovery_screen.dart';

class SupabaseSessionGate extends StatefulWidget {
  const SupabaseSessionGate({super.key, required this.client});
  final SupabaseClient client;
  @override
  State<SupabaseSessionGate> createState() => _SupabaseSessionGateState();
}

class _SupabaseSessionGateState extends State<SupabaseSessionGate> {
  late final StreamSubscription<AuthState> subscription;
  String? recoveryUserId, authError;
  bool authReady = false;

  @override
  void initState() {
    super.initState();
    subscription = widget.client.auth.onAuthStateChange.listen(
      (state) {
        if (!mounted) return;
        setState(() {
          authReady = true;
          authError = null;
          if (state.event == AuthChangeEvent.passwordRecovery) {
            recoveryUserId = state.session?.user.id;
          } else if (state.event == AuthChangeEvent.signedOut ||
              state.event == AuthChangeEvent.signedIn) {
            recoveryUserId = null;
          }
        });
      },
      onError: (Object error, StackTrace stack) {
        if (mounted) {
          setState(() {
            authReady = true;
            authError =
                'Tautan atau sesi akun tidak dapat diverifikasi. Tautan mungkin kedaluwarsa, sudah digunakan, atau dibuka di perangkat berbeda. Coba masuk atau minta tautan baru.';
          });
        }
      },
    );
  }

  @override
  void dispose() {
    unawaited(subscription.cancel());
    super.dispose();
  }

  Widget authApp(Widget home) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.light,
    home: home,
    builder: (context, child) =>
        AppEntrance(replayKey: home.runtimeType, child: child!),
  );

  @override
  Widget build(BuildContext context) {
    if (authError != null) {
      return authApp(
        Scaffold(
          appBar: AppBar(title: const Text('Verifikasi akun')),
          body: SafeArea(
            top: false,
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                Semantics(liveRegion: true, child: Text(authError!)),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: () => setState(() => authError = null),
                  child: const Text('Kembali'),
                ),
              ],
            ),
          ),
        ),
      );
    }
    final user = widget.client.auth.currentUser;
    if (user == null) return authApp(AuthScreen(client: widget.client));
    // Wait for the SDK's replayed event before opening a cold-start session.
    if (!authReady) {
      return authApp(
        const Scaffold(body: Center(child: CircularProgressIndicator())),
      );
    }
    if (recoveryUserId == user.id) {
      return authApp(
        PasswordRecoveryScreen(key: ValueKey(user.id), client: widget.client),
      );
    }
    return _AccountLoader(
      key: ValueKey(user.id),
      client: widget.client,
      userId: user.id,
    );
  }
}

class _AccountLoader extends StatefulWidget {
  const _AccountLoader({super.key, required this.client, required this.userId});
  final SupabaseClient client;
  final String userId;
  @override
  State<_AccountLoader> createState() => _AccountLoaderState();
}

class _AccountLoaderState extends State<_AccountLoader> {
  late Future<String> account;
  bool signingOut = false;
  String? signOutError;
  @override
  void initState() {
    super.initState();
    account = load();
    appRouter.go('/home');
  }

  Future<String> load() async {
    final row = await widget.client
        .from('neuromove_accounts')
        .select('display_name')
        .eq('user_id', widget.userId)
        .single()
        .timeout(const Duration(seconds: 12));
    return row['display_name'] as String;
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<String>(
    future: account,
    builder: (context, snapshot) {
      if (snapshot.hasData) {
        return ProviderScope(
          key: ValueKey(widget.userId),
          overrides: [
            supabaseClientProvider.overrideWithValue(widget.client),
            accountIdProvider.overrideWithValue(widget.userId),
            accountNameProvider.overrideWithValue(snapshot.data!),
          ],
          child: const NeuroMoveApp(),
        );
      }
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        home: Scaffold(
          appBar: AppBar(title: const Text('Akun NeuroMove')),
          body: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!snapshot.hasError) ...[
                    const Center(child: CircularProgressIndicator()),
                    const SizedBox(height: 16),
                    const Text('Memuat akun…', textAlign: TextAlign.center),
                  ] else ...[
                    Text(
                      snapshot.error is PostgrestException &&
                              (snapshot.error as PostgrestException).code ==
                                  'PGRST205'
                          ? 'Tabel akun belum tersedia. Jalankan migrasi Supabase yang disertakan di proyek, lalu coba lagi.'
                          : 'Data akun belum dapat dimuat. Periksa koneksi dan pastikan migrasi database sudah dijalankan.',
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: () => setState(() {
                        account = load();
                      }),
                      child: const Text('Coba lagi'),
                    ),
                    TextButton(
                      onPressed: signingOut
                          ? null
                          : () async {
                              setState(() {
                                signingOut = true;
                                signOutError = null;
                              });
                              try {
                                await widget.client.auth.signOut(
                                  scope: SignOutScope.local,
                                );
                              } catch (_) {
                                if (mounted) {
                                  setState(
                                    () => signOutError =
                                        'Belum dapat keluar. Periksa koneksi dan coba lagi.',
                                  );
                                }
                              } finally {
                                if (mounted) setState(() => signingOut = false);
                              }
                            },
                      child: const Text('Keluar dari akun'),
                    ),
                    if (signOutError != null) Text(signOutError!),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}
