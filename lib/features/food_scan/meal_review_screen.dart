import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../core/nutrition/nutrition_calculator.dart';
import '../../core/nutrition/nutrition_models.dart';
import '../../core/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_formatters.dart';

class MealReviewScreen extends ConsumerStatefulWidget {
  const MealReviewScreen({
    super.key,
    this.existingMeal,
    required this.initialTitle,
    required this.initialItems,
    required this.source,
    this.aiConfidence,
    this.aiNotes,
    this.initialModelLabel,
    this.initialFallbackReason,
    this.localImagePath,
    this.imageBase64ForReanalysis,
    this.originalTextForReanalysis,
    required this.targetDate,
  });

  final MealRecord? existingMeal;
  final String initialTitle;
  final List<MealItemRecord> initialItems;
  final LogSource source;
  final AiConfidence? aiConfidence;
  final String? aiNotes;
  final String? initialModelLabel;
  final String? initialFallbackReason;
  final String? localImagePath;
  final String? imageBase64ForReanalysis;
  final String? originalTextForReanalysis;
  final DateTime targetDate;

  @override
  ConsumerState<MealReviewScreen> createState() => _MealReviewScreenState();
}

class _MealReviewScreenState extends ConsumerState<MealReviewScreen> {
  late final TextEditingController _titleCtrl;
  late final TextEditingController _reanalyzeCtrl;
  late MealSlot _slot;
  late List<MealItemRecord> _items;
  AiConfidence? _confidence;
  String? _aiNotes;
  String? _modelLabel;
  String? _fallbackReason;
  bool _saveAsFavorite = false;
  bool _saving = false;
  bool _saved = false;
  bool _reanalyzing = false;

  static const _multipliers = [0.5, 0.75, 1.0, 1.25, 1.5, 2.0];

  @override
  void initState() {
    super.initState();
    _titleCtrl = TextEditingController(text: widget.initialTitle);
    _reanalyzeCtrl = TextEditingController();
    _slot = widget.existingMeal?.mealSlot ?? MealSlot.fromTime(DateTime.now());
    _items = [...widget.initialItems];
    _confidence = widget.aiConfidence;
    _aiNotes = widget.aiNotes;
    _modelLabel = widget.initialModelLabel;
    _fallbackReason = widget.initialFallbackReason;
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _reanalyzeCtrl.dispose();
    if (widget.existingMeal == null &&
        !_saved &&
        widget.localImagePath != null &&
        widget.localImagePath!.isNotEmpty) {
      try {
        final f = File(widget.localImagePath!);
        if (f.existsSync()) f.deleteSync();
      } catch (_) {}
    }
    super.dispose();
  }

  bool get _canReanalyze =>
      _items.isNotEmpty ||
      widget.imageBase64ForReanalysis != null ||
      (widget.originalTextForReanalysis != null &&
          widget.originalTextForReanalysis!.isNotEmpty);

  double _atwaterCalories({
    required double proteinG,
    required double carbsG,
    required double fiberG,
    required double fatG,
  }) =>
      4.0 * proteinG + 4.0 * math.max(0.0, carbsG - (fiberG / 2.0)) + 9.0 * fatG;

  String _fmtInputNum(double v) =>
      v == v.roundToDouble() ? v.round().toString() : v.toStringAsFixed(1);

  Future<void> _reanalyze() async {
    final note = _reanalyzeCtrl.text.trim();
    if (note.isEmpty) return;
    final config = ref.read(cloudConfigProvider);
    setState(() => _reanalyzing = true);
    try {
      final promptText = _items.isNotEmpty
          ? 'Data komponen saat ini:\n'
                '${_items.map((i) => '- ${i.foodName} (${i.grams.round()}g): ${i.calories.round()} kkal, P ${_fmtInputNum(i.proteinG)}g, K ${_fmtInputNum(i.carbsG)}g, L ${_fmtInputNum(i.fatG)}g, Serat ${_fmtInputNum(i.fiberG)}g, Gula ${_fmtInputNum(i.sugarG)}g, Na ${i.sodiumMg.round()}mg').join('\n')}\n'
                'Sesuaikan komponen sesuai koreksi pengguna dan pertahankan komponen lain yang tidak dikoreksi.'
          : (widget.originalTextForReanalysis?.trim().isNotEmpty == true
                ? widget.originalTextForReanalysis!.trim()
                : (_titleCtrl.text.trim().length >= 2
                      ? _titleCtrl.text.trim()
                      : 'Catatan makanan'));

      final result = await ref.read(foodAiServiceProvider).analyze(
        supabaseUrl: config.supabaseUrl,
        supabaseAnonKey: config.supabaseAnonKey,
        appSecret: config.aiSecret,
        mode: 'text',
        text: promptText.length > 1500
            ? promptText.substring(0, 1500)
            : promptText,
        userNote: note,
        date: widget.targetDate,
      );
      if (!mounted) return;
      setState(() {
        _titleCtrl.text = result.mealTitle;
        _items = result.items;
        _confidence = result.confidence;
        _aiNotes = result.estimationNotes;
        _modelLabel = result.shortModelLabel ?? _modelLabel;
        _fallbackReason = result.fallbackReason;
        _reanalyzeCtrl.clear();
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    } finally {
      if (mounted) setState(() => _reanalyzing = false);
    }
  }

  Future<void> _editGramsDialog(int index) async {
    final item = _items[index];
    final ctrl = TextEditingController(text: item.grams.round().toString());
    final next = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(item.foodName),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            labelText: 'Berat',
            suffixText: 'g',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () {
              final v = double.tryParse(ctrl.text.replaceAll(',', '.'));
              Navigator.pop(ctx, v);
            },
            child: const Text('Terapkan'),
          ),
        ],
      ),
    );
    if (next != null && next > 0) {
      setState(() => _items[index] = item.withGrams(next));
    }
  }

  Future<void> _addManualItemDialog() async {
    final added = await _openNutritionItemDialog();
    if (added != null && mounted) {
      setState(() => _items.add(added));
    }
  }

  Future<void> _editItemDialog(int index) async {
    final updated = await _openNutritionItemDialog(existing: _items[index]);
    if (updated != null && mounted) {
      setState(() => _items[index] = updated);
    }
  }

  Future<MealItemRecord?> _openNutritionItemDialog({MealItemRecord? existing}) async {
    final nameCtrl = TextEditingController(text: existing?.foodName ?? '');
    final calCtrl = TextEditingController(
      text: existing != null ? existing.calories.round().toString() : '',
    );
    final proCtrl = TextEditingController(
      text: existing != null ? _fmtInputNum(existing.proteinG) : '0',
    );
    final carbCtrl = TextEditingController(
      text: existing != null ? _fmtInputNum(existing.carbsG) : '0',
    );
    final fatCtrl = TextEditingController(
      text: existing != null ? _fmtInputNum(existing.fatG) : '0',
    );
    final fibCtrl = TextEditingController(
      text: existing != null ? _fmtInputNum(existing.fiberG) : '0',
    );
    final sugCtrl = TextEditingController(
      text: existing != null ? _fmtInputNum(existing.sugarG) : '0',
    );
    final naCtrl = TextEditingController(
      text: existing != null ? existing.sodiumMg.round().toString() : '0',
    );
    final gramCtrl = TextEditingController(
      text: existing != null ? existing.grams.round().toString() : '100',
    );

    try {
      return await showDialog<MealItemRecord>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(existing != null ? 'Edit Item' : 'Tambah Item'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Nama makanan',
                    hintText: 'Telur rebus',
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: gramCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Gram',
                          suffixText: 'g',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: calCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Kalori',
                          suffixText: 'kkal',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: proCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Protein (g)',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: carbCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Karbo (g)',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: fatCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Lemak (g)',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: fibCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Serat (g)',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: sugCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Gula (g)',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: naCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Natrium (mg)',
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () {
                final name = nameCtrl.text.trim();
                if (name.isEmpty) return;
                double p(TextEditingController c) =>
                    double.tryParse(c.text.replaceAll(',', '.')) ?? 0;
                final parsedGram = p(gramCtrl);
                final grams = parsedGram > 0
                    ? parsedGram
                    : (existing?.grams ?? 100.0);
                final protein = p(proCtrl);
                final carbs = p(carbCtrl);
                final fat = p(fatCtrl);
                final fiber = p(fibCtrl);
                final calories = calCtrl.text.trim().isEmpty
                    ? _atwaterCalories(
                        proteinG: protein,
                        carbsG: carbs,
                        fiberG: fiber,
                        fatG: fat,
                      )
                    : p(calCtrl);

                if (existing != null) {
                  final gramChanged = (grams - existing.grams).abs() > 0.05;
                  final ratio = (existing.grams > 0 && gramChanged)
                      ? grams / existing.grams
                      : 1.0;
                  final nextLabel =
                      gramChanged &&
                          RegExp(r'^\d+g$').hasMatch(existing.portionLabel.trim())
                      ? '${grams.round()}g'
                      : existing.portionLabel;
                  Navigator.pop(
                    ctx,
                    MealItemRecord(
                      id: existing.id,
                      mealId: existing.mealId,
                      eatenDate: existing.eatenDate,
                      foodName: name,
                      foodCategory: existing.foodCategory,
                      portionLabel: nextLabel,
                      grams: grams,
                      portionMultiplier: gramChanged
                          ? (existing.portionMultiplier * ratio).clamp(
                              0.05,
                              50.0,
                            )
                          : existing.portionMultiplier,
                      barcode: existing.barcode,
                      calories: calories,
                      proteinG: protein,
                      carbsG: carbs,
                      fatG: fat,
                      fiberG: fiber,
                      sugarG: p(sugCtrl),
                      sodiumMg: p(naCtrl),
                      micros: gramChanged
                          ? existing.micros.scale(ratio)
                          : existing.micros,
                      updatedAt: DateTime.now().toUtc(),
                      deletedAt: existing.deletedAt,
                    ),
                  );
                } else {
                  Navigator.pop(
                    ctx,
                    MealItemRecord(
                      id: const Uuid().v4(),
                      mealId: widget.existingMeal?.id ?? '',
                      eatenDate: formatIsoDate(widget.targetDate),
                      foodName: name,
                      portionLabel: '${grams.round()}g',
                      grams: grams,
                      calories: calories,
                      proteinG: protein,
                      carbsG: carbs,
                      fatG: fat,
                      fiberG: fiber,
                      sugarG: p(sugCtrl),
                      sodiumMg: p(naCtrl),
                      updatedAt: DateTime.now().toUtc(),
                    ),
                  );
                }
              },
              child: Text(existing != null ? 'Simpan' : 'Tambah'),
            ),
          ],
        ),
      );
    } finally {
      nameCtrl.dispose();
      calCtrl.dispose();
      proCtrl.dispose();
      carbCtrl.dispose();
      fatCtrl.dispose();
      fibCtrl.dispose();
      sugCtrl.dispose();
      naCtrl.dispose();
      gramCtrl.dispose();
    }
  }

  Future<void> _confirmDeleteMeal() async {
    final meal = widget.existingMeal;
    if (meal == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        final cs = Theme.of(ctx).colorScheme;
        return AlertDialog(
          title: const Text('Hapus Catatan?'),
          content: Text(meal.title),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: FilledButton.styleFrom(
                backgroundColor: cs.error,
                foregroundColor: cs.onError,
              ),
              child: const Text('Hapus'),
            ),
          ],
        );
      },
    );
    if (confirmed != true || !mounted) return;

    final repo = ref.read(nutritionRepositoryProvider);
    final dataVersion = ref.read(dataVersionProvider.notifier);
    final messenger = ScaffoldMessenger.of(context);

    await repo.softDeleteMeal(meal.id);
    dataVersion.bump();
    if (!mounted) return;
    Navigator.of(context).pop(true);

    messenger
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text('${meal.title} dihapus.'),
          action: SnackBarAction(
            label: 'Urungkan',
            onPressed: () async {
              await repo.restoreMeal(meal.id);
              dataVersion.bump();
            },
          ),
        ),
      );
  }

  Future<void> _save() async {
    if (_items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tambahkan minimal 1 item makanan.')),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final repo = ref.read(nutritionRepositoryProvider);
      final now = DateTime.now();
      final isToday = widget.targetDate.year == now.year &&
          widget.targetDate.month == now.month &&
          widget.targetDate.day == now.day;
      final defaultHour = switch (_slot) {
        MealSlot.sarapan => 8,
        MealSlot.makanSiang => 12,
        MealSlot.makanMalam => 19,
        MealSlot.cemilan => 16,
      };
      final eatenAt = widget.existingMeal?.eatenAt ??
          DateTime(
            widget.targetDate.year,
            widget.targetDate.month,
            widget.targetDate.day,
            isToday ? now.hour : defaultHour,
            isToday ? now.minute : 0,
          );

      await repo.saveMealWithItems(
        existingMealId: widget.existingMeal?.id,
        eatenAt: eatenAt,
        mealSlot: _slot,
        title: _titleCtrl.text.trim(),
        source: widget.source,
        aiConfidence: _confidence,
        aiNotes: _aiNotes,
        localImagePath: widget.localImagePath,
        items: _items,
      );

      if (_saveAsFavorite) {
        await repo.saveFavorite(
          title: _titleCtrl.text.trim().isEmpty
              ? _items.first.foodName
              : _titleCtrl.text.trim(),
          defaultSlot: _slot,
          items: _items,
        );
      }

      ref.read(dataVersionProvider.notifier).bump();
      _saved = true;
      if (mounted) Navigator.of(context).pop(true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final cs = Theme.of(context).colorScheme;
    final sums = NutritionCalculator.sumItems(_items);
    final hasPhoto = widget.localImagePath != null &&
        File(widget.localImagePath!).existsSync();

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.existingMeal != null ? 'Edit' : 'Review',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          if (_modelLabel != null || _confidence != null)
            Padding(
              padding: EdgeInsets.only(
                right: widget.existingMeal != null ? 4 : 12,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 184),
                  child: _buildStatusBadge(context),
                ),
              ),
            ),
          if (widget.existingMeal != null)
            IconButton(
              icon: const Icon(Icons.delete_outline_rounded),
              tooltip: 'Hapus',
              onPressed: (_saving || _reanalyzing) ? null : _confirmDeleteMeal,
            ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
                children: [
                  // Natural untinted photo anchor
                  if (hasPhoto) ...[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: AspectRatio(
                        aspectRatio: 16 / 9,
                        child: Image.file(
                          File(widget.localImagePath!),
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],

                  // Total summary strip
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: t.heroShell,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              '${formatKcal(sums.calories)} kkal',
                              style: AppTheme.mono(
                                fontSize: 26,
                                fontWeight: FontWeight.w800,
                                color: t.heroOnShell,
                              ),
                            ),
                            Text(
                              'Gula ${formatGram(sums.sugarG)}g · Na ${formatKcal(sums.sodiumMg)}mg',
                              style: AppTheme.mono(
                                fontSize: 11,
                                color: t.heroMuted,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            _miniTotal('Protein', '${formatGram(sums.proteinG)}g', t),
                            _miniTotal('Karbo', '${formatGram(sums.carbsG)}g', t),
                            _miniTotal('Lemak', '${formatGram(sums.fatG)}g', t),
                            _miniTotal('Serat', '${formatGram(sums.fiberG)}g', t),
                          ],
                        ),
                      ],
                    ),
                  ),

                  if (_aiNotes != null && _aiNotes!.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: t.bandSubtle,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: t.hairline),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.info_outline_rounded,
                            size: 16,
                            color: cs.primary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _aiNotes!,
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: 14),
                  TextField(
                    controller: _titleCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Judul',
                      hintText: 'Nasi Padang Rendang',
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final s in MealSlot.values)
                        ChoiceChip(
                          label: Text(s.label),
                          selected: _slot == s,
                          onSelected: (_) => setState(() => _slot = s),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Itemized breakdown
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Komponen (${_items.length})',
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      TextButton.icon(
                        onPressed: _addManualItemDialog,
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: const Text('Tambah Item'),
                      ),
                    ],
                  ),
                  const Divider(),
                  for (int i = 0; i < _items.length; i++) ...[
                    _buildItemCard(i, t, cs),
                    const Divider(),
                  ],

                  // Optional AI Re-analysis bar
                  if (_canReanalyze) ...[
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _reanalyzeCtrl,
                            decoration: const InputDecoration(
                              hintText: 'Contoh: nasi setengah, tanpa santan',
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton.tonal(
                          onPressed: _reanalyzing ? null : _reanalyze,
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(0, 48),
                          ),
                          child: _reanalyzing
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Text('Hitung Ulang'),
                        ),
                      ],
                    ),
                  ],

                  const SizedBox(height: 12),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'Simpan ke Favorit',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                    ),
                    value: _saveAsFavorite,
                    onChanged: (v) => setState(() => _saveAsFavorite = v),
                  ),
                ],
              ),
            ),

            // Bottom Save Action
            Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              decoration: BoxDecoration(
                color: t.cardSurface,
                border: Border(top: BorderSide(color: t.hairline)),
              ),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _saving ? null : _save,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 48),
                  ),
                  child: _saving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Simpan'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusBadge(BuildContext context) {
    final hasFallback =
        _fallbackReason != null && _fallbackReason!.isNotEmpty;
    final badgeText = [?_modelLabel, ?_confidence?.label].join(' · ');
    return Material(
      color: Colors.white.withValues(alpha: 0.16),
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: hasFallback
            ? () {
                ScaffoldMessenger.of(context)
                  ..clearSnackBars()
                  ..showSnackBar(
                    SnackBar(content: Text('Fallback: $_fallbackReason')),
                  );
              }
            : null,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 36),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    badgeText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.mono(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (hasFallback) ...[
                  const SizedBox(width: 4),
                  const Icon(Icons.info_outline_rounded, size: 12),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _miniTotal(String label, String val, AppColorTokens t) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(fontSize: 10, color: t.heroMuted)),
        Text(
          val,
          style: AppTheme.mono(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: t.heroOnShell,
          ),
        ),
      ],
    );
  }

  Widget _buildItemCard(int index, AppColorTokens t, ColorScheme cs) {
    final item = _items[index];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  item.foodName,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                '${formatKcal(item.calories)} kkal',
                style: AppTheme.mono(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: cs.primary,
                ),
              ),
              IconButton(
                onPressed: () => _editItemDialog(index),
                tooltip: 'Edit nutrisi',
                icon: Icon(
                  Icons.edit_outlined,
                  size: 18,
                  color: cs.onSurfaceVariant,
                ),
                visualDensity: VisualDensity.compact,
              ),
              IconButton(
                onPressed: () => setState(() => _items.removeAt(index)),
                icon: Icon(
                  Icons.close_rounded,
                  size: 18,
                  color: cs.onSurfaceVariant,
                ),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          Row(
            children: [
              InkWell(
                onTap: () => _editGramsDialog(index),
                borderRadius: BorderRadius.circular(6),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Text(
                    '${item.portionLabel} · ${item.grams.round()}g ✎',
                    style: AppTheme.mono(
                      fontSize: 11,
                      color: cs.primary,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'P ${formatGram(item.proteinG)}g · K ${formatGram(item.carbsG)}g · L ${formatGram(item.fatG)}g · S ${formatGram(item.fiberG)}g',
                  style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final mult in _multipliers) ...[
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text(
                        '${mult == mult.roundToDouble() ? mult.toInt() : mult}x',
                        style: AppTheme.mono(fontSize: 11),
                      ),
                      visualDensity: VisualDensity.compact,
                      selected: (item.portionMultiplier - mult).abs() < 0.05,
                      onSelected: (_) => setState(
                        () => _items[index] = item.withMultiplier(mult),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
