import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/state/app_state.dart';
import '../../app/theme/app_colors.dart';
import '../../core/constants/app_assets.dart';
import '../../core/constants/app_strings.dart';
import '../../shared/widgets/widgets.dart';

class DraftSavedScreen extends ConsumerWidget {
  const DraftSavedScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(appStateProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Draf Profil')),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 24),
              if (state.hasSavedProfile)
                const Center(
                  child: AssetView(
                    AppAssets.draftCheck,
                    width: 120,
                    height: 120,
                  ),
                ),
              const SizedBox(height: 24),
              Text(
                state.hasSavedProfile
                    ? 'Data Klinis Tersimpan!'
                    : 'Belum ada draf tersimpan',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 28,
                  color: AppColors.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                state.hasSavedProfile
                    ? 'Draf tersimpan secara lokal di perangkat ini. Anda dapat melanjutkan atau mengubah data yang belum lengkap.'
                    : 'Isi profil kesehatan terlebih dahulu untuk menyimpan draf.',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 16, height: 1.5),
              ),
              const SizedBox(height: 32),
              FilledButton(
                onPressed: () {
                  final profile = state.profile;
                  if (state.hasSavedProfile && profile.hardGate) {
                    context.go('/referral');
                  } else if (!state.hasSavedProfile || !profile.canAssess) {
                    context.go('/profile');
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Lengkapi data klinis sebelum klasifikasi.',
                        ),
                      ),
                    );
                  } else {
                    context.go('/assessment');
                  }
                },
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.all(16),
                  backgroundColor: AppColors.primary,
                ),
                child: const Text(
                  AppStrings.classify,
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: () => context.go('/profile'),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.all(16),
                ),
                child: const Text('Edit draf data'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
