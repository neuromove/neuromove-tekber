import 'package:flutter/material.dart';

import 'router.dart';
import 'theme/app_theme.dart';
import '../shared/widgets/widgets.dart';

class NeuroMoveApp extends StatelessWidget {
  const NeuroMoveApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp.router(
    title: 'NeuroMove',
    debugShowCheckedModeBanner: false,
    theme: AppTheme.light,
    routerConfig: appRouter,
    builder: (context, child) => AppEntrance(child: child!),
  );
}
