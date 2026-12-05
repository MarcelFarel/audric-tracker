import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/nutrition/nutrition_models.dart';
import '../../core/providers.dart';
import 'meal_review_screen.dart';

class TextAiScreen extends ConsumerStatefulWidget {
  const TextAiScreen({super.key, required this.targetDate});

  final DateTime targetDate;

  @override
  ConsumerState<TextAiScreen> createState() => _TextAiScreenState();
}

class _TextAiScreenState extends ConsumerState<TextAiScreen> {
  final _ctrl = TextEditingController();
  bool _loading = false;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _analyze() async {
    if (_loading) return;
    final text = _ctrl.text.trim();
    if (text.length < 2) return;
    final config = ref.read(cloudConfigProvider);
    setState(() => _loading = true);
    try {
      final result = await ref.read(foodAiServiceProvider).analyze(
        supabaseUrl: config.supabaseUrl,
        supabaseAnonKey: config.supabaseAnonKey,
        appSecret: config.aiSecret,
        mode: 'text',
        text: text,
        date: widget.targetDate,
      );
      if (!mounted) return;
      final saved = await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => MealReviewScreen(
            initialTitle: result.mealTitle,
            initialItems: result.items,
            source: LogSource.textAi,
            aiConfidence: result.confidence,
            aiNotes: result.estimationNotes,
            initialModelLabel: result.shortModelLabel,
            initialFallbackReason: result.fallbackReason,
            originalTextForReanalysis: text,
            targetDate: widget.targetDate,
          ),
        ),
      );
      if (saved == true && mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Catat Teks AI',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _ctrl,
                autofocus: true,
                maxLines: 4,
                minLines: 3,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _analyze(),
                decoration: const InputDecoration(
                  labelText: 'Makanan & porsi',
                  hintText: 'Nasi uduk, telur balado, es teh',
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _loading ? null : _analyze,
                style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
                child: _loading
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Analisis'),
              ),
              const SizedBox(height: 10),
              TextButton(
                onPressed: _loading
                    ? null
                    : () async {
                        final nav = Navigator.of(context);
                        final saved = await nav.push<bool>(
                          MaterialPageRoute(
                            builder: (_) => MealReviewScreen(
                              initialTitle: _ctrl.text.trim().isEmpty
                                  ? 'Catatan Manual'
                                  : _ctrl.text.trim(),
                              initialItems: const [],
                              source: LogSource.manual,
                              targetDate: widget.targetDate,
                            ),
                          ),
                        );
                        if (saved == true && mounted) {
                          nav.pop(true);
                        }
                      },
                child: const Text('Input Manual'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
