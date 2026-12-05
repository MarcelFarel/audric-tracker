import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../core/nutrition/nutrition_calculator.dart';
import '../../core/nutrition/nutrition_models.dart';
import '../../core/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_formatters.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key, this.existingProfile});

  final UserProfile? existingProfile;

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  int _step = 0;
  late final TextEditingController _nameCtrl;
  late final TextEditingController _ageCtrl;
  late final TextEditingController _heightCtrl;
  late final TextEditingController _weightCtrl;
  late final TextEditingController _bodyFatCtrl;

  Gender _gender = Gender.male;
  ActivityLevel _activity = ActivityLevel.moderate;
  int _exerciseDays = 3;
  GoalType _goal = GoalType.maintain;
  BmrFormula _formula = BmrFormula.mifflinStJeor;
  int? _initialAge;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final p = widget.existingProfile;
    _nameCtrl = TextEditingController(text: p?.displayName ?? 'Audric');
    _ageCtrl = TextEditingController(text: '${p?.ageAt() ?? 23}');
    _heightCtrl = TextEditingController(
      text: p != null ? p.heightCm.toStringAsFixed(0) : '172',
    );
    _weightCtrl = TextEditingController(
      text: p != null ? p.currentWeightKg.toStringAsFixed(1) : '68.0',
    );
    _bodyFatCtrl = TextEditingController(
      text: p?.bodyFatPct != null ? p!.bodyFatPct!.toStringAsFixed(1) : '',
    );
    if (p != null) {
      _initialAge = p.ageAt();
      _gender = p.gender;
      _activity = p.activityLevel;
      _exerciseDays = p.exerciseDaysPerWeek;
      _goal = p.goalType;
      _formula = p.bmrFormula;
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _ageCtrl.dispose();
    _heightCtrl.dispose();
    _weightCtrl.dispose();
    _bodyFatCtrl.dispose();
    super.dispose();
  }

  int get _age => (int.tryParse(_ageCtrl.text.trim()) ?? 23).clamp(13, 95);
  double get _height =>
      (double.tryParse(_heightCtrl.text.replaceAll(',', '.')) ?? 170)
          .clamp(100, 230);
  double get _weight =>
      (double.tryParse(_weightCtrl.text.replaceAll(',', '.')) ?? 65)
          .clamp(25, 250);
  double? get _bodyFat =>
      double.tryParse(_bodyFatCtrl.text.replaceAll(',', '.'));

  bool get _isBodyFatValid =>
      _bodyFat != null && _bodyFat! >= 3 && _bodyFat! <= 70;

  double? get _safeBodyFat => _isBodyFatValid ? _bodyFat : null;

  NutritionTargets get _computed => NutritionCalculator.calculateTargets(
    gender: _gender,
    ageYears: _age,
    heightCm: _height,
    weightKg: _weight,
    activityLevel: _activity,
    exerciseDaysPerWeek: _exerciseDays,
    formula: _formula,
    goalType: _goal,
    bodyFatPct: _safeBodyFat,
  );

  Future<void> _submit() async {
    if (!_isBodyFatValid && _formula == BmrFormula.katchMcArdle) {
      setState(() => _formula = BmrFormula.mifflinStJeor);
    }
    setState(() => _saving = true);
    try {
      final existing = widget.existingProfile;
      final targets = _computed;
      final now = DateTime.now();
      final birthDate = (existing != null && _age == _initialAge)
          ? existing.birthDate
          : DateTime(now.year - _age, now.month, now.day);
      final repo = ref.read(nutritionRepositoryProvider);
      final profile = UserProfile(
        id: widget.existingProfile?.id ?? const Uuid().v4(),
        displayName:
            _nameCtrl.text.trim().isEmpty ? 'Audric' : _nameCtrl.text.trim(),
        gender: _gender,
        birthDate: birthDate,
        heightCm: _height,
        currentWeightKg: _weight,
        bodyFatPct: _safeBodyFat,
        activityLevel: _activity,
        exerciseDaysPerWeek: _exerciseDays,
        bmrFormula: _formula,
        goalType: _goal,
        dailyCalorieTarget: targets.dailyCalories,
        proteinTargetG: targets.proteinG,
        carbsTargetG: targets.carbsG,
        fatTargetG: targets.fatG,
        fiberTargetG: targets.fiberG,
        sugarLimitG: targets.sugarLimitG,
        sodiumLimitMg: targets.sodiumLimitMg,
        updatedAt: now.toUtc(),
      );

      await repo.saveProfile(profile);
      await repo.logWeight(weightKg: _weight, bodyFatPct: _safeBodyFat);
      ref.read(dataVersionProvider.notifier).bump();

      if (mounted && widget.existingProfile != null) {
        Navigator.of(context).pop(true);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final cs = Theme.of(context).colorScheme;
    final isEdit = widget.existingProfile != null;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          isEdit ? 'Edit Target & Profil' : 'AudricTracker',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: Text(
                '${_step + 1} / 4',
                style: AppTheme.mono(fontSize: 12, color: t.heroMuted),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            LinearProgressIndicator(
              value: (_step + 1) / 4,
              minHeight: 3,
              backgroundColor: t.hairline,
              color: cs.primary,
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
                child: switch (_step) {
                  0 => _buildStepIdentity(cs),
                  1 => _buildStepBody(t, cs),
                  2 => _buildStepActivity(t, cs),
                  _ => _buildStepGoalAndSummary(t, cs),
                },
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
              decoration: BoxDecoration(
                color: t.cardSurface,
                border: Border(top: BorderSide(color: t.hairline)),
              ),
              child: Row(
                children: [
                  if (_step > 0)
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _saving ? null : () => setState(() => _step--),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 48),
                        ),
                        child: const Text('Kembali'),
                      ),
                    ),
                  if (_step > 0) const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: FilledButton(
                      onPressed: _saving
                          ? null
                          : () {
                              if (_step < 3) {
                                setState(() => _step++);
                              } else {
                                _submit();
                              }
                            },
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 48),
                      ),
                      child: _saving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(
                              _step < 3
                                  ? 'Lanjut'
                                  : (isEdit ? 'Simpan' : 'Mulai'),
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStepIdentity(ColorScheme cs) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Profil Dasar',
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 20),
        TextField(
          controller: _nameCtrl,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            labelText: 'Nama',
            hintText: 'Audric',
          ),
        ),
        const SizedBox(height: 16),
        Text('Jenis Kelamin', style: Theme.of(context).textTheme.labelLarge),
        const SizedBox(height: 8),
        SegmentedButton<Gender>(
          segments: const [
            ButtonSegment(
              value: Gender.male,
              label: Text('Pria'),
              icon: Icon(Icons.male_rounded),
            ),
            ButtonSegment(
              value: Gender.female,
              label: Text('Wanita'),
              icon: Icon(Icons.female_rounded),
            ),
          ],
          selected: {_gender},
          onSelectionChanged: (v) => setState(() => _gender = v.first),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _ageCtrl,
          keyboardType: TextInputType.number,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(
            labelText: 'Umur (tahun)',
            hintText: '23',
            suffixText: 'thn',
          ),
        ),
      ],
    );
  }

  Widget _buildStepBody(AppColorTokens t, ColorScheme cs) {
    final (bmi, category) = NutritionCalculator.calculateBmiAsiaPacific(
      heightCm: _height,
      weightKg: _weight,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Ukuran Tubuh',
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _heightCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  labelText: 'Tinggi',
                  hintText: '172',
                  suffixText: 'cm',
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: _weightCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  labelText: 'Berat',
                  hintText: '68.0',
                  suffixText: 'kg',
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _bodyFatCtrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onChanged: (_) => setState(() {
            if (!_isBodyFatValid && _formula == BmrFormula.katchMcArdle) {
              _formula = BmrFormula.mifflinStJeor;
            }
          }),
          decoration: const InputDecoration(
            labelText: 'Body Fat (opsional)',
            hintText: '18.5',
            suffixText: '%',
          ),
        ),
        const SizedBox(height: 20),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: t.bandSubtle,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: t.hairline),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'BMI WHO Asia-Pasifik',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    category,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              Text(
                bmi.toStringAsFixed(1),
                style: AppTheme.mono(
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                  color: cs.primary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStepActivity(AppColorTokens t, ColorScheme cs) {
    final pal = NutritionCalculator.effectivePal(_activity, _exerciseDays);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Aktivitas & Olahraga',
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 16),
        for (final level in ActivityLevel.values) ...[
          InkWell(
            onTap: () => setState(() => _activity = level),
            borderRadius: BorderRadius.circular(12),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              margin: const EdgeInsets.only(bottom: 8),
              decoration: BoxDecoration(
                color: _activity == level
                    ? cs.primaryContainer
                    : t.cardSurface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: _activity == level ? cs.primary : t.hairline,
                  width: _activity == level ? 1.5 : 1,
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          level.label,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          level.shortDesc,
                          style: TextStyle(
                            fontSize: 12,
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    'PAL ${level.pal.toStringAsFixed(2)}',
                    style: AppTheme.mono(
                      fontSize: 11,
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Olahraga / minggu',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            Text(
              '$_exerciseDays hari · PAL ${pal.toStringAsFixed(2)}',
              style: AppTheme.mono(fontSize: 12, color: cs.primary),
            ),
          ],
        ),
        Slider(
          value: _exerciseDays.toDouble(),
          min: 0,
          max: 7,
          divisions: 7,
          label: '$_exerciseDays hari',
          onChanged: (v) => setState(() => _exerciseDays = v.round()),
        ),
      ],
    );
  }

  Widget _buildStepGoalAndSummary(AppColorTokens t, ColorScheme cs) {
    final targets = _computed;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Target & Rumus',
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final g in GoalType.values)
              ChoiceChip(
                label: Text(g.label),
                selected: _goal == g,
                onSelected: (_) => setState(() => _goal = g),
              ),
          ],
        ),
        const SizedBox(height: 16),
        Text('Rumus BMR', style: Theme.of(context).textTheme.labelLarge),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final f in BmrFormula.values)
              ChoiceChip(
                label: Text(f.label),
                selected: _formula == f,
                onSelected: (f == BmrFormula.katchMcArdle && !_isBodyFatValid)
                    ? null
                    : (_) => setState(() => _formula = f),
              ),
          ],
        ),
        const SizedBox(height: 20),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: t.heroShell,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    '${formatKcal(targets.dailyCalories)} kkal',
                    style: AppTheme.mono(
                      fontSize: 30,
                      fontWeight: FontWeight.w700,
                      color: t.heroOnShell,
                    ),
                  ),
                  Text(
                    'TDEE ${formatKcal(targets.tdee)}',
                    style: AppTheme.mono(fontSize: 12, color: t.heroMuted),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'BMR ${formatKcal(targets.bmr)} · ${_formula.label}',
                style: TextStyle(fontSize: 12, color: t.heroMuted),
              ),
              if (targets.safetyFloorApplied) ...[
                const SizedBox(height: 8),
                Text(
                  'Dibatasi ke batas aman minimal (${_gender == Gender.male ? 1500 : 1200} kkal).',
                  style: TextStyle(fontSize: 12, color: t.heroChartLine),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: t.cardSurface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: t.hairline),
          ),
          child: Column(
            children: [
              _summaryRow('Protein', '${targets.proteinG.round()} g', t.protein),
              _summaryRow('Karbohidrat', '${targets.carbsG.round()} g', t.carbs),
              _summaryRow('Lemak', '${targets.fatG.round()} g', t.fat),
              _summaryRow('Serat (AKG)', '${targets.fiberG.round()} g', t.fiber),
              _summaryRow(
                'Batas Gula WHO',
                '< ${targets.sugarLimitG.round()} g',
                t.whoWarnFg,
              ),
              _summaryRow(
                'Batas Natrium WHO',
                '< ${formatKcal(targets.sodiumLimitMg)} mg',
                t.whoWarnFg,
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Estimasi gizi berbasis WHO/AKG, bukan diagnosis medis.',
          style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
        ),
      ],
    );
  }

  Widget _summaryRow(String label, String value, Color dotColor) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
          ),
          const SizedBox(width: 8),
          Expanded(child: Text(label, style: const TextStyle(fontSize: 13))),
          Text(value, style: AppTheme.mono(fontSize: 13)),
        ],
      ),
    );
  }
}
