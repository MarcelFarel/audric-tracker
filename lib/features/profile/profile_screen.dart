import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../core/nutrition/nutrition_calculator.dart';
import '../../core/nutrition/nutrition_models.dart';
import '../../core/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_formatters.dart';
import '../onboarding/onboarding_screen.dart';
import '../sync/supabase_sync_service.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key, required this.profile});

  final UserProfile profile;

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  SyncAuthSession? _session;
  bool _syncing = false;

  Future<void> _logWeightDialog() async {
    final weightCtrl = TextEditingController(
      text: widget.profile.currentWeightKg.toStringAsFixed(1),
    );
    final noteCtrl = TextEditingController();

    final newWeight = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Catat Berat'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: weightCtrl,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                labelText: 'Berat badan',
                suffixText: 'kg',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: noteCtrl,
              decoration: const InputDecoration(
                labelText: 'Catatan (opsional)',
                hintText: 'Pagi sebelum makan',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () {
              final v = double.tryParse(weightCtrl.text.replaceAll(',', '.'));
              Navigator.pop(ctx, v);
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );

    if (newWeight == null || newWeight < 20 || newWeight > 300) return;

    final repo = ref.read(nutritionRepositoryProvider);
    await repo.logWeight(weightKg: newWeight, note: noteCtrl.text);

    // Recalculate daily targets based on updated weight
    final targets = NutritionCalculator.calculateTargets(
      gender: widget.profile.gender,
      ageYears: widget.profile.ageAt(),
      heightCm: widget.profile.heightCm,
      weightKg: newWeight,
      activityLevel: widget.profile.activityLevel,
      exerciseDaysPerWeek: widget.profile.exerciseDaysPerWeek,
      formula: widget.profile.bmrFormula,
      goalType: widget.profile.goalType,
      bodyFatPct: widget.profile.bodyFatPct,
    );

    await repo.saveProfile(
      widget.profile.copyWith(
        currentWeightKg: newWeight,
        dailyCalorieTarget: targets.dailyCalories,
        proteinTargetG: targets.proteinG,
        carbsTargetG: targets.carbsG,
        fatTargetG: targets.fatG,
        fiberTargetG: targets.fiberG,
        sugarLimitG: targets.sugarLimitG,
        updatedAt: DateTime.now().toUtc(),
      ),
    );

    ref.read(dataVersionProvider.notifier).bump();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Berat ${newWeight.toStringAsFixed(1)} kg disimpan · Target ${formatKcal(targets.dailyCalories)} kkal',
        ),
      ),
    );
  }

  Future<void> _configureCloudDialog() async {
    final current = ref.read(cloudConfigProvider);
    final urlCtrl = TextEditingController(text: current.supabaseUrl);
    final keyCtrl = TextEditingController(text: current.supabaseAnonKey);
    final secretCtrl = TextEditingController(text: current.aiSecret);

    try {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Konfigurasi Supabase'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: urlCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Project URL',
                    hintText: 'https://xxxx.supabase.co',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: keyCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Anon / Publishable Key',
                    hintText: 'eyJ...',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: secretCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'AI Secret (opsional)',
                    hintText: 'x-app-secret',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Simpan'),
            ),
          ],
        ),
      );

      if (ok == true) {
        await ref.read(cloudConfigProvider.notifier).save(
              url: urlCtrl.text,
              anonKey: keyCtrl.text,
              aiSecret: secretCtrl.text,
            );
      }
    } finally {
      urlCtrl.dispose();
      keyCtrl.dispose();
      secretCtrl.dispose();
    }
  }

  Future<void> _signInAndSync() async {
    final cfg = ref.read(cloudConfigProvider);
    if (!cfg.isConfigured) {
      await _configureCloudDialog();
      return;
    }

    final syncSvc = SupabaseSyncService(ref.read(appDatabaseProvider));

    if (_session == null && cfg.hasSyncSession) {
      setState(() => _syncing = true);
      try {
        _session = await syncSvc.refreshSession(
          supabaseUrl: cfg.supabaseUrl,
          anonKey: cfg.supabaseAnonKey,
          refreshToken: cfg.syncRefreshToken,
        );
      } on SyncAuthExpiredException {
        await ref.read(cloudConfigProvider.notifier).clearSyncSession();
      } catch (e) {
        if (mounted) {
          setState(() => _syncing = false);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(e.toString())),
          );
        }
        return;
      } finally {
        if (_session == null && mounted) {
          setState(() => _syncing = false);
        }
      }
    }

    if (_session == null) {
      final emailCtrl = TextEditingController(text: cfg.syncEmail);
      final passCtrl = TextEditingController();
      bool? go;
      String emailInput = '';
      String passInput = '';
      try {
        if (!mounted) return;
        go = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Login Supabase'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Email',
                    hintText: 'audric@email.com',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: passCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'Password'),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Batal'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Masuk'),
              ),
            ],
          ),
        );
        emailInput = emailCtrl.text;
        passInput = passCtrl.text;
      } finally {
        emailCtrl.dispose();
        passCtrl.dispose();
      }
      if (go != true) return;

      setState(() => _syncing = true);
      try {
        _session = await syncSvc.signIn(
          supabaseUrl: cfg.supabaseUrl,
          anonKey: cfg.supabaseAnonKey,
          email: emailInput,
          password: passInput,
        );
      } catch (e) {
        if (mounted) {
          setState(() => _syncing = false);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(e.toString())),
          );
        }
        return;
      }
    }

    if (_session?.refreshToken != null) {
      await ref.read(cloudConfigProvider.notifier).saveSyncSession(
            refreshToken: _session!.refreshToken!,
            email: _session!.email ?? cfg.syncEmail,
          );
    }

    setState(() => _syncing = true);
    try {
      final report = await syncSvc.syncAll(
        supabaseUrl: cfg.supabaseUrl,
        anonKey: cfg.supabaseAnonKey,
        session: _session!,
        lastSyncedAtIso: cfg.lastSyncedAt,
      );
      await ref.read(cloudConfigProvider.notifier).markSynced(report.syncedAt);
      ref.read(dataVersionProvider.notifier).bump();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Sync selesai · ↑${report.pushedRows} ↓${report.pulledRows}',
          ),
        ),
      );
    } catch (e) {
      if (e.toString().contains('(401)')) {
        _session = null;
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  Future<void> _exportJson() async {
    final jsonStr =
        await ref.read(nutritionRepositoryProvider).exportAllAsJson();
    final dir = await getApplicationDocumentsDirectory();
    final file = File(
      p.join(dir.path, 'audric_tracker_${formatIsoDate(DateTime.now())}.json'),
    );
    await file.writeAsString(jsonStr, flush: true);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Backup disimpan: ${p.basename(file.path)}')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final cs = Theme.of(context).colorScheme;
    final p = widget.profile;
    final themeMode = ref.watch(themeModeProvider);
    final cloud = ref.watch(cloudConfigProvider);
    final targets = NutritionCalculator.calculateTargets(
      gender: p.gender,
      ageYears: p.ageAt(),
      heightCm: p.heightCm,
      weightKg: p.currentWeightKg,
      activityLevel: p.activityLevel,
      exerciseDaysPerWeek: p.exerciseDaysPerWeek,
      formula: p.bmrFormula,
      goalType: p.goalType,
      bodyFatPct: p.bodyFatPct,
    );

    return CustomScrollView(
      slivers: [
        SliverAppBar(
          pinned: true,
          title: const Text(
            'Profil & Target',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => OnboardingScreen(existingProfile: p),
                ),
              ),
              style: TextButton.styleFrom(foregroundColor: t.heroOnShell),
              child: const Text('Edit'),
            ),
          ],
        ),

        SliverToBoxAdapter(
          child: Column(
            children: [
              // Biometric Summary Band
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: t.cardSurface,
                  border: Border(bottom: BorderSide(color: t.hairline)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              p.displayName,
                              style: Theme.of(context).textTheme.titleLarge
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                            Text(
                              '${p.gender.label} · ${p.ageAt()} thn · ${p.heightCm.round()} cm · ${p.currentWeightKg.toStringAsFixed(1)} kg',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: cs.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                        FilledButton.tonalIcon(
                          onPressed: _logWeightDialog,
                          icon: const Icon(Icons.monitor_weight_outlined, size: 18),
                          label: const Text('Catat Berat'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        _metricCell('BMI Asia-Pasifik', '${targets.bmi}', targets.bmiCategory),
                        _metricCell('BMR', formatKcal(targets.bmr), p.bmrFormula.label),
                        _metricCell('Target', formatKcal(p.dailyCalorieTarget), p.goalType.label),
                      ],
                    ),
                  ],
                ),
              ),

              // Theme Mode Band
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: t.canvas,
                  border: Border(bottom: BorderSide(color: t.hairline)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Tampilan',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 10),
                    SegmentedButton<ThemeMode>(
                      segments: const [
                        ButtonSegment(
                          value: ThemeMode.system,
                          label: Text('Sistem'),
                        ),
                        ButtonSegment(
                          value: ThemeMode.light,
                          label: Text('Terang'),
                        ),
                        ButtonSegment(
                          value: ThemeMode.dark,
                          label: Text('Gelap'),
                        ),
                      ],
                      selected: {themeMode},
                      onSelectionChanged: (v) =>
                          ref.read(themeModeProvider.notifier).setMode(v.first),
                    ),
                  ],
                ),
              ),

              // Cloud Sync & AI Config Band
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: t.cardSurface,
                  border: Border(bottom: BorderSide(color: t.hairline)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Supabase & AI',
                          style: Theme.of(context).textTheme.titleSmall
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          !cloud.isConfigured
                              ? 'Belum diatur'
                              : (cloud.hasSyncSession
                                    ? 'Terhubung'
                                    : 'Terkonfigurasi'),
                          style: AppTheme.mono(
                            fontSize: 11,
                            color: cloud.isConfigured
                                ? t.fiber
                                : cs.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                    if (cloud.syncEmail.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              cloud.syncEmail,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTheme.mono(
                                fontSize: 11,
                                color: cs.onSurfaceVariant,
                              ),
                            ),
                          ),
                          if (cloud.hasSyncSession)
                            TextButton(
                              onPressed: _syncing
                                  ? null
                                  : () async {
                                      setState(() => _session = null);
                                      await ref
                                          .read(cloudConfigProvider.notifier)
                                          .clearSyncSession();
                                    },
                              style: TextButton.styleFrom(
                                minimumSize: const Size(48, 32),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                ),
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              child: const Text('Keluar'),
                            ),
                        ],
                      ),
                    ],
                    if (cloud.lastSyncedAt != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Sync terakhir: ${cloud.lastSyncedAt!.substring(0, 16).replaceFirst('T', ' ')} UTC',
                        style: AppTheme.mono(
                          fontSize: 11,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: _configureCloudDialog,
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 48),
                            ),
                            child: const Text('Atur Server'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FilledButton(
                            onPressed: _syncing ? null : _signInAndSync,
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(0, 48),
                            ),
                            child: _syncing
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Text('Sync'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // Weight Logs + Export
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FutureBuilder<List<WeightLogRecord>>(
                      future: ref
                          .watch(nutritionRepositoryProvider)
                          .getWeightLogs(limit: 7),
                      builder: (context, snap) {
                        final logs = snap.data ?? const [];
                        if (logs.isEmpty) return const SizedBox.shrink();
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Riwayat Berat',
                              style: Theme.of(context).textTheme.titleSmall
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 6),
                            for (final w in logs) ...[
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 7,
                                ),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      formatIdDateShort(
                                        DateTime.parse(w.loggedDate),
                                      ),
                                      style: const TextStyle(fontSize: 13),
                                    ),
                                    Text(
                                      '${w.weightKg.toStringAsFixed(1)} kg',
                                      style: AppTheme.mono(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: cs.primary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const Divider(),
                            ],
                            const SizedBox(height: 14),
                          ],
                        );
                      },
                    ),
                    OutlinedButton.icon(
                      onPressed: _exportJson,
                      icon: const Icon(Icons.download_rounded, size: 18),
                      label: const Text('Export Backup JSON'),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 48),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _metricCell(String label, String value, String sub) {
    final cs = Theme.of(context).colorScheme;
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(fontSize: 10.5, color: cs.onSurfaceVariant)),
          const SizedBox(height: 2),
          Text(
            value,
            style: AppTheme.mono(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: cs.primary,
            ),
          ),
          Text(
            sub,
            style: TextStyle(fontSize: 10.5, color: cs.onSurfaceVariant),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
