import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:yet_another_json_isolate/yet_another_json_isolate.dart';
import 'package:neuromove/app/theme/app_theme.dart';
import 'package:neuromove/core/constants/app_assets.dart';
import 'package:neuromove/features/auth/auth_screen.dart';
import 'package:neuromove/features/auth/password_recovery_screen.dart';

void main() {
  setUpAll(() async {
    final poppins = FontLoader('Poppins');
    for (final face in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
      poppins.addFont(rootBundle.load('assets/fonts/Poppins-$face.ttf'));
    }
    await poppins.load();
    await (FontLoader(
      'MaterialIcons',
    )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
  });

  testWidgets('branded account screens and honest storage details', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var requests = 0;
    final client = SupabaseClient(
      'https://example.supabase.co',
      'sb_publishable_test',
      authOptions: const AuthClientOptions(
        autoRefreshToken: false,
        authFlowType: AuthFlowType.implicit,
      ),
      isolate: YAJsonIsolate(),
      httpClient: MockClient((request) async {
        requests++;
        return http.Response('{}', 500);
      }),
    );
    addTearDown(client.dispose);
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        home: AuthScreen(client: client),
      ),
    );
    await tester.runAsync(
      () => precacheImage(
        const AssetImage(AppAssets.loginPeople),
        tester.element(find.byType(AuthScreen)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('NeuroMove'), findsOneWidget);
    expect(
      find.text('Data kesehatan tersimpan di perangkat ini.'),
      findsOneWidget,
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/auth/login.png'),
    );

    await tester.tap(find.byTooltip('Informasi penyimpanan data'));
    await tester.pumpAndSettle();
    expect(find.textContaining('belum dienkripsi'), findsOneWidget);
    expect(find.textContaining('belum disinkronkan ke cloud'), findsOneWidget);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/auth/storage_details.png'),
    );
    await tester.ensureVisible(find.text('Mengerti'));
    await tester.tap(find.text('Mengerti'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Belum punya akun? Daftar'));
    await tester.tap(find.text('Belum punya akun? Daftar'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('auth-name')), findsOneWidget);
    expect(tester.getTopLeft(find.bySemanticsLabel('NeuroMove')).dy, 24);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/auth/register.png'),
    );
    await tester.ensureVisible(find.text('Sudah punya akun? Masuk'));
    await tester.tap(find.text('Sudah punya akun? Masuk'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Lupa kata sandi?'));
    await tester.tap(find.text('Lupa kata sandi?'));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.bySemanticsLabel('NeuroMove')).dy, 24);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/auth/recovery_request.png'),
    );

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        home: PasswordRecoveryScreen(client: client),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.bySemanticsLabel('NeuroMove')).dy, 24);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/auth/new_password.png'),
    );
    expect(requests, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('storage details remain usable at large text on a narrow phone', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 650));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final client = SupabaseClient(
      'https://example.supabase.co',
      'sb_publishable_test',
      authOptions: const AuthClientOptions(
        autoRefreshToken: false,
        authFlowType: AuthFlowType.implicit,
      ),
      isolate: YAJsonIsolate(),
      httpClient: MockClient((request) async => http.Response('{}', 500)),
    );
    addTearDown(client.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(2)),
          child: child!,
        ),
        home: AuthScreen(client: client),
      ),
    );
    await tester.ensureVisible(find.byTooltip('Informasi penyimpanan data'));
    await tester.tap(find.byTooltip('Informasi penyimpanan data'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Mengerti'));
    await tester.tap(find.text('Mengerti'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('auth-email')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
