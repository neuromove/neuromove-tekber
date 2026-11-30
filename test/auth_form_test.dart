import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:neuromove/app/theme/app_theme.dart';
import 'package:neuromove/features/auth/auth_screen.dart';
import 'package:neuromove/features/auth/password_recovery_screen.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:yet_another_json_isolate/yet_another_json_isolate.dart';

SupabaseClient _mockClient() => SupabaseClient(
  'https://example.supabase.co',
  'sb_publishable_test',
  authOptions: const AuthClientOptions(
    autoRefreshToken: false,
    authFlowType: AuthFlowType.implicit,
  ),
  isolate: YAJsonIsolate(),
  httpClient: MockClient((_) async => http.Response('{}', 500)),
);

void main() {
  testWidgets('validates login and register form fields and password toggle', (
    tester,
  ) async {
    final client = _mockClient();
    addTearDown(client.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: AuthScreen(client: client),
      ),
    );
    await tester.pumpAndSettle();

    // Submit empty form -> shows validation errors
    await tester.ensureVisible(find.text('Masuk'));
    await tester.tap(find.text('Masuk'));
    await tester.pumpAndSettle();
    expect(find.text('Masukkan email yang valid'), findsOneWidget);
    expect(find.text('Isi kata sandi'), findsOneWidget);

    // Invalid email format
    await tester.enterText(
      find.byKey(const ValueKey('auth-email')),
      'bukan-email',
    );
    await tester.ensureVisible(find.text('Masuk'));
    await tester.tap(find.text('Masuk'));
    await tester.pumpAndSettle();
    expect(find.text('Masukkan email yang valid'), findsOneWidget);

    // Toggle password visibility
    expect(find.byTooltip('Tampilkan kata sandi'), findsOneWidget);
    await tester.tap(find.byTooltip('Tampilkan kata sandi'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Sembunyikan kata sandi'), findsOneWidget);

    // Switch to register mode and test min 8 char password validation
    await tester.ensureVisible(find.text('Belum punya akun? Daftar'));
    await tester.tap(find.text('Belum punya akun? Daftar'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('auth-name')),
      'Budi Santoso',
    );
    await tester.enterText(
      find.byKey(const ValueKey('auth-email')),
      'budi@example.com',
    );
    await tester.enterText(find.byKey(const ValueKey('auth-password')), '1234');
    await tester.ensureVisible(find.text('Daftar'));
    await tester.tap(find.text('Daftar'));
    await tester.pumpAndSettle();
    expect(find.text('Gunakan minimal 8 karakter'), findsOneWidget);
  });

  testWidgets('validates password recovery fields and confirmation match', (
    tester,
  ) async {
    final client = _mockClient();
    addTearDown(client.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: PasswordRecoveryScreen(client: client),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('recovery-password')),
      '123',
    );
    await tester.enterText(
      find.byKey(const ValueKey('recovery-confirmation')),
      '456',
    );
    await tester.ensureVisible(find.text('Simpan kata sandi'));
    await tester.tap(find.text('Simpan kata sandi'));
    await tester.pumpAndSettle();

    expect(find.text('Gunakan minimal 8 karakter'), findsOneWidget);
    expect(find.text('Kedua kata sandi harus sama'), findsOneWidget);
  });
}
