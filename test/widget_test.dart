import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:neuromove/app/app.dart';
import 'package:neuromove/features/onboarding/login_start_screen.dart';

void main() {
  testWidgets('NeuroMoveApp renders LoginStartScreen smoke test', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const ProviderScope(child: NeuroMoveApp()));
    await tester.pumpAndSettle();

    expect(find.byType(LoginStartScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
