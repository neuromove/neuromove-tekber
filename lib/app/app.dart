import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'router.dart';
import 'theme/app_theme.dart';
import '../shared/state/app_state.dart';
import '../shared/widgets/widgets.dart';

class NeuroMoveApp extends ConsumerWidget {
  const NeuroMoveApp({super.key});
  static final _messenger = GlobalKey<ScaffoldMessengerState>();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(appStateProvider.select((state) => state.syncError), (_, error) {
      if (error != null) {
        _messenger.currentState?.showSnackBar(SnackBar(content: Text(error)));
      }
    });
    return MaterialApp.router(
      title: 'NeuroMove',
      scaffoldMessengerKey: _messenger,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      routerConfig: appRouter,
      builder: (context, child) => AppEntrance(child: child!),
    );
  }
}
