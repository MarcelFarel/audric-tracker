import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/nutrition/nutrition_models.dart';
import '../../core/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/image_helper.dart';
import 'meal_review_screen.dart';

class PhotoPreviewScreen extends ConsumerStatefulWidget {
  const PhotoPreviewScreen({
    super.key,
    required this.preparedImage,
    required this.targetDate,
    required this.pickerSource,
  });

  final PreparedMealImage preparedImage;
  final DateTime targetDate;
  final ImageSource pickerSource;

  @override
  ConsumerState<PhotoPreviewScreen> createState() => _PhotoPreviewScreenState();
}

class _PhotoPreviewScreenState extends ConsumerState<PhotoPreviewScreen> {
  final _noteCtrl = TextEditingController();
  late PreparedMealImage _prepared;
  bool _loading = false;
  bool _proceededToReview = false;

  @override
  void initState() {
    super.initState();
    _prepared = widget.preparedImage;
  }

  @override
  void dispose() {
    _noteCtrl.dispose();
    if (!_proceededToReview) {
      _deleteFileIfExists(_prepared.localPath);
    }
    super.dispose();
  }

  void _deleteFileIfExists(String path) {
    if (path.isEmpty) return;
    try {
      final f = File(path);
      if (f.existsSync()) f.deleteSync();
    } catch (_) {}
  }

  Future<void> _retake() async {
    final picker = ImagePicker();
    final photo = await picker.pickImage(source: widget.pickerSource);
    if (photo == null || !mounted) return;
    setState(() => _loading = true);
    try {
      final oldPath = _prepared.localPath;
      final next = await ImageHelper.prepareForAnalysis(photo.path);
      if (next.localPath != oldPath) {
        _deleteFileIfExists(oldPath);
      }
      if (mounted) {
        setState(() {
          _prepared = next;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    }
  }

  Future<void> _analyze() async {
    final config = ref.read(cloudConfigProvider);
    setState(() => _loading = true);
    try {
      final result = await ref.read(foodAiServiceProvider).analyze(
        supabaseUrl: config.supabaseUrl,
        supabaseAnonKey: config.supabaseAnonKey,
        appSecret: config.aiSecret,
        mode: 'photo',
        imageBase64: _prepared.base64Jpeg,
        userNote: _noteCtrl.text.trim(),
        date: widget.targetDate,
      );
      if (!mounted) return;
      _proceededToReview = true;
      await Navigator.of(context).pushReplacement<bool, void>(
        MaterialPageRoute(
          builder: (_) => MealReviewScreen(
            initialTitle: result.mealTitle,
            initialItems: result.items,
            source: LogSource.photoAi,
            aiConfidence: result.confidence,
            aiNotes: result.estimationNotes,
            initialModelLabel: result.shortModelLabel,
            initialFallbackReason: result.fallbackReason,
            localImagePath: _prepared.localPath,
            imageBase64ForReanalysis: _prepared.base64Jpeg,
            targetDate: widget.targetDate,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final cs = Theme.of(context).colorScheme;
    final kb = (_prepared.compressedBytesLength / 1024).round().clamp(1, 9999);
    final hasFile = File(_prepared.localPath).existsSync();

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Pratinjau Foto',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: AspectRatio(
                      aspectRatio: 4 / 3,
                      child: hasFile
                          ? Image.file(
                              File(_prepared.localPath),
                              fit: BoxFit.cover,
                            )
                          : Container(
                              color: t.bandSubtle,
                              child: Icon(
                                Icons.photo_outlined,
                                size: 40,
                                color: cs.onSurfaceVariant,
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Icon(
                        Icons.compress_rounded,
                        size: 15,
                        color: cs.primary,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          '$kb KB · Terkompresi',
                          style: AppTheme.mono(
                            fontSize: 11.5,
                            color: cs.onSurfaceVariant,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _noteCtrl,
                    enabled: !_loading,
                    maxLines: 3,
                    minLines: 2,
                    textInputAction: TextInputAction.done,
                    decoration: const InputDecoration(
                      labelText: 'Catatan (opsional)',
                      hintText: 'Contoh: kuah santan, nasi setengah',
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              decoration: BoxDecoration(
                color: t.cardSurface,
                border: Border(top: BorderSide(color: t.hairline)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _loading ? null : _retake,
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 48),
                      ),
                      child: const Text('Ganti Foto'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: FilledButton(
                      onPressed: _loading ? null : _analyze,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 48),
                      ),
                      child: _loading
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Analisis'),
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
}
