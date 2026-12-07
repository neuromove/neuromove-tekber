import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../shared/state/app_state.dart';
import '../shared/widgets/widgets.dart';
import '../features/auth/account_screen.dart';

import '../features/ai_chat/ai_chat_screen.dart';
import '../features/assessment/medical_referral_screen.dart';
import '../features/assessment/risk_assessment_screen.dart';
import '../features/caregiver/caregiver_monitor_screen.dart';
import '../features/home/home_screen.dart';
import '../features/onboarding/login_start_screen.dart';
import '../features/profile/draft_saved_screen.dart';
import '../features/profile/elderly_health_profile_screen.dart';
import '../features/profile/patient_profile_screen.dart';
import '../features/profile/activity_insight_screen.dart';
import '../features/report/cognitive_report_screen.dart';
import '../features/schedule/schedule_screen.dart';
import '../features/schedule/checklist_screen.dart';
import '../features/schedule/schedule_draft_screen.dart';

final appRouter = GoRouter(
  redirect: (context, route) {
    final state = ProviderScope.containerOf(
      context,
      listen: false,
    ).read(appStateProvider);
    if (route.uri.path == '/assessment' &&
        state.hasSavedProfile &&
        state.profile.hardGate) {
      return '/referral';
    }
    if ((route.uri.path == '/schedule' ||
            route.uri.path == '/schedule-draft' ||
            route.uri.path == '/checklist' ||
            route.uri.path == '/activity-insight') &&
        state.hasSavedProfile &&
        state.assessment.requiresReferral) {
      return '/referral';
    }
    return null;
  },
  routes: [
    _animatedRoute('/', const LoginStartScreen()),
    _animatedRoute('/profile', const ElderlyHealthProfileScreen()),
    _animatedRoute('/activity-insight', const ActivityInsightScreen()),
    _animatedRoute('/patient-profile', const PatientProfileScreen()),
    _animatedRoute('/draft', const DraftSavedScreen()),
    _animatedRoute('/assessment', const RiskAssessmentScreen()),
    _animatedRoute('/referral', const MedicalReferralScreen()),
    _animatedRoute('/schedule-draft', const ScheduleDraftScreen()),
    _animatedRoute('/checklist', const ChecklistScreen()),
    _animatedRoute('/ai-chat', const AiChatScreen()),
    _animatedRoute('/account', const AccountScreen()),
    StatefulShellRoute.indexedStack(
      builder: (context, state, navigationShell) => AppEntrance(
        replayKey: navigationShell.currentIndex,
        child: navigationShell,
      ),
      branches: [
        StatefulShellBranch(
          routes: [_animatedRoute('/home', const HomeScreen())],
        ),
        StatefulShellBranch(
          routes: [_animatedRoute('/schedule', const ScheduleScreen())],
        ),
        StatefulShellBranch(
          routes: [_animatedRoute('/report', const CognitiveReportScreen())],
        ),
        StatefulShellBranch(
          routes: [
            _animatedRoute('/caregiver', const CaregiverMonitorScreen()),
          ],
        ),
      ],
    ),
  ],
);

GoRoute _animatedRoute(String path, Widget child) => GoRoute(
  path: path,
  pageBuilder: (context, state) => CustomTransitionPage<void>(
    key: state.pageKey,
    child: child,
    transitionDuration: const Duration(milliseconds: 320),
    reverseTransitionDuration: const Duration(milliseconds: 240),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      if (MediaQuery.disableAnimationsOf(context)) return child;
      final incoming = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      final outgoing = CurvedAnimation(
        parent: secondaryAnimation,
        curve: Curves.easeOut,
        reverseCurve: Curves.easeIn,
      );
      return FadeTransition(
        // Keep the previous screen visible underneath the incoming one so
        // navigation reads as a continuous app surface, not a hard swap.
        opacity: Tween(begin: 1.0, end: .96).animate(outgoing),
        child: FadeTransition(
          opacity: incoming,
          child: SlideTransition(
            position: Tween(
              begin: const Offset(.045, 0),
              end: Offset.zero,
            ).animate(incoming),
            child: ScaleTransition(
              scale: Tween(begin: .985, end: 1.0).animate(incoming),
              child: child,
            ),
          ),
        ),
      );
    },
  ),
);
