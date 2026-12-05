import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/nutrition/nutrition_models.dart';
import 'core/providers.dart';
import 'core/theme/app_theme.dart';
import 'features/dashboard/dashboard_screen.dart';
import 'features/food_scan/meal_review_screen.dart';
import 'features/food_scan/quick_log_sheet.dart';
import 'features/history/history_screen.dart';
import 'features/onboarding/onboarding_screen.dart';
import 'features/profile/profile_screen.dart';

class AudricTrackerApp extends ConsumerWidget {
  const AudricTrackerApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    return MaterialApp(
      title: 'AudricTracker',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: themeMode,
      home: const _AppGate(),
    );
  }
}

class _AppGate extends ConsumerWidget {
  const _AppGate();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(userProfileProvider);
    return profileAsync.when(
      loading: () => const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      ),
      error: (err, _) => Scaffold(
        body: Center(child: Text('Gagal memuat data: $err')),
      ),
      data: (profile) {
        if (profile == null) {
          return const OnboardingScreen();
        }
        return _MainShell(profile: profile);
      },
    );
  }
}

class _MainShell extends ConsumerStatefulWidget {
  const _MainShell({required this.profile});

  final UserProfile profile;

  @override
  ConsumerState<_MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<_MainShell> {
  int _tabIndex = 0;

  void _openQuickLog() {
    final date = ref.read(selectedDateProvider);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => QuickLogSheet(targetDate: date),
    );
  }

  void _openEditMeal(MealRecord meal) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => MealReviewScreen(
          existingMeal: meal,
          initialTitle: meal.title,
          initialItems: meal.items,
          source: meal.source,
          aiConfidence: meal.aiConfidence,
          aiNotes: meal.aiNotes,
          localImagePath: meal.localImagePath,
          targetDate: meal.eatenAt,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _tabIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _tabIndex != 0) {
          setState(() => _tabIndex = 0);
        }
      },
      child: Scaffold(
        body: IndexedStack(
          index: _tabIndex,
          children: [
            DashboardScreen(
              profile: widget.profile,
              onOpenQuickLog: _openQuickLog,
              onEditMeal: _openEditMeal,
            ),
            HistoryScreen(
              profile: widget.profile,
              onJumpToDate: (d) {
                ref.read(selectedDateProvider.notifier).setDate(d);
                setState(() => _tabIndex = 0);
              },
            ),
            ProfileScreen(profile: widget.profile),
          ],
        ),
        floatingActionButton: _tabIndex == 0
            ? FloatingActionButton.extended(
                onPressed: _openQuickLog,
                icon: const Icon(Icons.photo_camera_rounded),
                label: const Text(
                  'Foto / Catat',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              )
            : null,
        bottomNavigationBar: NavigationBar(
          selectedIndex: _tabIndex,
          onDestinationSelected: (i) => setState(() => _tabIndex = i),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.today_outlined),
              selectedIcon: Icon(Icons.today_rounded),
              label: 'Hari Ini',
            ),
            NavigationDestination(
              icon: Icon(Icons.bar_chart_outlined),
              selectedIcon: Icon(Icons.bar_chart_rounded),
              label: 'Riwayat',
            ),
            NavigationDestination(
              icon: Icon(Icons.person_outline_rounded),
              selectedIcon: Icon(Icons.person_rounded),
              label: 'Profil',
            ),
          ],
        ),
      ),
    );
  }
}
