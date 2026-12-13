import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:neuromove/features/ai_chat/ai_chat_screen.dart';

void main() {
  testWidgets('percakapan bisa dihapus setelah konfirmasi', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(child: MaterialApp(home: AiChatScreen())),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Halo');
    await tester.tap(find.byTooltip('Kirim pertanyaan'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Hapus percakapan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hapus'));
    await tester.pumpAndSettle();
    expect(find.text('Mulai bertanya'), findsOneWidget);
  });
}
