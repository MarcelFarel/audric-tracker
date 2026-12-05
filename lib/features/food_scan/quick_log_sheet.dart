import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/nutrition/nutrition_models.dart';
import '../../core/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_formatters.dart';
import '../../core/utils/image_helper.dart';
import '../barcode/barcode_scanner_screen.dart';
import 'photo_preview_screen.dart';
import 'text_ai_screen.dart';

class QuickLogSheet extends ConsumerStatefulWidget {
  const QuickLogSheet({super.key, required this.targetDate});

  final DateTime targetDate;

  @override
  ConsumerState<QuickLogSheet> createState() => _QuickLogSheetState();
}

class _QuickLogSheetState extends ConsumerState<QuickLogSheet> {
  bool _preparing = false;

  Future<void> _pickPhoto(ImageSource source) async {
    final picker = ImagePicker();
    final photo = await picker.pickImage(source: source);
    if (photo == null || !mounted) return;

    setState(() => _preparing = true);
    try {
      final prepared = await ImageHelper.prepareForAnalysis(photo.path);
      if (!mounted) return;
      final nav = Navigator.of(context);
      nav.pop();
      await nav.push<bool>(
        MaterialPageRoute(
          builder: (_) => PhotoPreviewScreen(
            preparedImage: prepared,
            targetDate: widget.targetDate,
            pickerSource: source,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _preparing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final cs = Theme.of(context).colorScheme;
    final favs = ref.watch(favoritesProvider).value ?? const [];

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: _preparing
            ? const SizedBox(
                height: 160,
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircularProgressIndicator(),
                      SizedBox(height: 12),
                      Text(
                        'Menyiapkan foto...',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: t.hairline,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Catat Makanan',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: _ActionTile(
                          icon: Icons.camera_alt_rounded,
                          label: 'Kamera',
                          primary: true,
                          onTap: () => _pickPhoto(ImageSource.camera),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _ActionTile(
                          icon: Icons.photo_library_outlined,
                          label: 'Galeri',
                          onTap: () => _pickPhoto(ImageSource.gallery),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _ActionTile(
                          icon: Icons.edit_note_rounded,
                          label: 'Teks AI',
                          onTap: () {
                            final nav = Navigator.of(context);
                            nav.pop();
                            nav.push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    TextAiScreen(targetDate: widget.targetDate),
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _ActionTile(
                          icon: Icons.qr_code_scanner_rounded,
                          label: 'Barcode',
                          onTap: () {
                            final nav = Navigator.of(context);
                            nav.pop();
                            nav.push(
                              MaterialPageRoute(
                                builder: (_) => BarcodeScannerScreen(
                                  targetDate: widget.targetDate,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                  if (favs.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Text(
                      'Favorit',
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 140,
                      child: ListView.separated(
                        itemCount: favs.length,
                        separatorBuilder: (_, _) => const Divider(),
                        itemBuilder: (ctx, i) {
                          final fav = favs[i];
                          return ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            title: Text(
                              fav.title,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: Text(
                              '${formatKcal(fav.totalCalories)} kkal · P ${formatGram(fav.totalProteinG)}g',
                              style: AppTheme.mono(
                                fontSize: 11,
                                color: cs.onSurfaceVariant,
                              ),
                            ),
                            trailing: FilledButton.tonal(
                              onPressed: () async {
                                final now = DateTime.now();
                                final isToday = isSameDay(
                                  widget.targetDate,
                                  now,
                                );
                                final slot = isToday
                                    ? MealSlot.fromTime(now)
                                    : fav.defaultMealSlot;
                                final defaultHour = switch (slot) {
                                  MealSlot.sarapan => 8,
                                  MealSlot.makanSiang => 12,
                                  MealSlot.cemilan => 16,
                                  MealSlot.makanMalam => 19,
                                };
                                final eatenAt = DateTime(
                                  widget.targetDate.year,
                                  widget.targetDate.month,
                                  widget.targetDate.day,
                                  isToday ? now.hour : defaultHour,
                                  isToday ? now.minute : 0,
                                );
                                await ref
                                    .read(nutritionRepositoryProvider)
                                    .logFromFavorite(
                                      fav,
                                      eatenAt: eatenAt,
                                      slot: slot,
                                    );
                                ref.read(dataVersionProvider.notifier).bump();
                                if (context.mounted) Navigator.pop(context);
                              },
                              child: const Text('Catat'),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ],
              ),
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.icon,
    required this.label,
    required this.onTap,
    this.primary = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final cs = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        height: 60,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: primary ? t.heroShell : t.bandSubtle,
          borderRadius: BorderRadius.circular(12),
          border: primary ? null : Border.all(color: t.hairline),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 22,
              color: primary ? t.heroOnShell : cs.primary,
            ),
            const SizedBox(width: 10),
            Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: primary ? t.heroOnShell : cs.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
