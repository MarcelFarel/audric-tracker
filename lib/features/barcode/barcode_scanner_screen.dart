import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:uuid/uuid.dart';

import '../../core/nutrition/nutrition_models.dart';
import '../../core/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_formatters.dart';
import '../../core/utils/image_helper.dart';
import '../food_scan/meal_review_screen.dart';

class BarcodeScannerScreen extends ConsumerStatefulWidget {
  const BarcodeScannerScreen({super.key, required this.targetDate});

  final DateTime targetDate;

  @override
  ConsumerState<BarcodeScannerScreen> createState() =>
      _BarcodeScannerScreenState();
}

class _BarcodeScannerScreenState extends ConsumerState<BarcodeScannerScreen> {
  final _scannerCtrl = MobileScannerController();
  bool _processing = false;
  String? _notFoundBarcode;

  @override
  void dispose() {
    _scannerCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleBarcode(String rawCode) async {
    final code = rawCode.trim();
    if (_processing || code.isEmpty) return;
    setState(() {
      _processing = true;
      _notFoundBarcode = null;
    });

    try {
      final repo = ref.read(nutritionRepositoryProvider);
      var product = await repo.getPackagedProduct(code);
      if (product == null) {
        product = await ref.read(openFoodFactsProvider).lookupBarcode(code);
        if (product != null) {
          await repo.savePackagedProduct(product);
        }
      }

      if (!mounted) return;
      if (product == null) {
        setState(() {
          _notFoundBarcode = code;
          _processing = false;
        });
        return;
      }

      await _openReviewForProduct(product);
    } catch (e) {
      if (!mounted) return;
      setState(() => _processing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    }
  }

  Future<void> _openReviewForProduct(PackagedProductRecord p) async {
    final title = p.brand != null && p.brand!.isNotEmpty
        ? '${p.brand} ${p.productName}'
        : p.productName;
    final item = MealItemRecord(
      id: const Uuid().v4(),
      mealId: '',
      eatenDate: formatIsoDate(widget.targetDate),
      foodName: title,
      foodCategory: 'Kemasan',
      portionLabel: '1 sajian',
      grams: p.servingSizeG,
      barcode: p.barcode,
      calories: p.caloriesPerServing,
      proteinG: p.proteinG,
      carbsG: p.carbsG,
      fatG: p.fatG,
      fiberG: p.fiberG,
      sugarG: p.sugarG,
      sodiumMg: p.sodiumMg,
      updatedAt: DateTime.now().toUtc(),
    );

    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => MealReviewScreen(
          initialTitle: title,
          initialItems: [item],
          source:
              p.source == 'label_ai' ? LogSource.labelAi : LogSource.barcode,
          targetDate: widget.targetDate,
        ),
      ),
    );
    if (!mounted) return;
    if (saved == true) {
      Navigator.of(context).pop(true);
    } else {
      setState(() => _processing = false);
    }
  }

  /// Fallback when local Indonesian product is not in Open Food Facts.
  Future<void> _scanNutritionLabel(String barcode) async {
    final picker = ImagePicker();
    final photo = await picker.pickImage(source: ImageSource.camera);
    if (photo == null || !mounted) return;

    setState(() => _processing = true);
    try {
      final prepared = await ImageHelper.prepareForAnalysis(
        photo.path,
        highDetailForText: true,
      );
      final config = ref.read(cloudConfigProvider);
      final result = await ref.read(foodAiServiceProvider).analyze(
        supabaseUrl: config.supabaseUrl,
        supabaseAnonKey: config.supabaseAnonKey,
        appSecret: config.aiSecret,
        mode: 'nutrition_label',
        imageBase64: prepared.base64Jpeg,
        date: widget.targetDate,
      );

      final labelItems = result.items
          .map(
            (i) => MealItemRecord(
              id: i.id,
              mealId: i.mealId,
              eatenDate: i.eatenDate,
              foodName: i.foodName,
              foodCategory: i.foodCategory,
              portionLabel: i.portionLabel,
              grams: i.grams,
              portionMultiplier: i.portionMultiplier,
              barcode: barcode,
              calories: i.calories,
              proteinG: i.proteinG,
              carbsG: i.carbsG,
              fatG: i.fatG,
              fiberG: i.fiberG,
              sugarG: i.sugarG,
              sodiumMg: i.sodiumMg,
              micros: i.micros,
              updatedAt: i.updatedAt,
              deletedAt: i.deletedAt,
            ),
          )
          .toList();
      final first = labelItems.first;
      final cached = PackagedProductRecord(
        barcode: barcode,
        productName: result.mealTitle,
        servingSizeG: first.grams > 0 ? first.grams : 100,
        caloriesPerServing: first.calories,
        proteinG: first.proteinG,
        carbsG: first.carbsG,
        fatG: first.fatG,
        fiberG: first.fiberG,
        sugarG: first.sugarG,
        sodiumMg: first.sodiumMg,
        source: 'label_ai',
        updatedAt: DateTime.now().toUtc(),
      );
      await ref.read(nutritionRepositoryProvider).savePackagedProduct(cached);

      if (!mounted) return;
      final saved = await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => MealReviewScreen(
            initialTitle: result.mealTitle,
            initialItems: labelItems,
            source: LogSource.labelAi,
            aiConfidence: result.confidence,
            aiNotes: result.estimationNotes,
            initialModelLabel: result.shortModelLabel,
            initialFallbackReason: result.fallbackReason,
            localImagePath: prepared.localPath,
            targetDate: widget.targetDate,
          ),
        ),
      );
      if (saved == true && mounted) {
        Navigator.of(context).pop(true);
      } else if (mounted) {
        setState(() => _processing = false);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _processing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    }
  }

  Future<void> _manualBarcodeDialog() async {
    final ctrl = TextEditingController();
    final code = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Kode Barcode'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(hintText: '8996001600269'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('Cari'),
          ),
        ],
      ),
    );
    if (code != null && code.isNotEmpty) {
      await _handleBarcode(code);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Scan Barcode',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            onPressed: _scannerCtrl.toggleTorch,
            icon: const Icon(Icons.flash_on_rounded),
          ),
          IconButton(
            onPressed: _manualBarcodeDialog,
            icon: const Icon(Icons.keyboard_rounded),
          ),
        ],
      ),
      body: Stack(
        children: [
          MobileScanner(
            controller: _scannerCtrl,
            onDetect: (capture) {
              for (final barcode in capture.barcodes) {
                final val = barcode.rawValue;
                if (val != null && val.isNotEmpty) {
                  _handleBarcode(val);
                  break;
                }
              }
            },
          ),
          Center(
            child: Container(
              width: 260,
              height: 150,
              decoration: BoxDecoration(
                border: Border.all(color: Colors.white, width: 2),
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
          if (_processing)
            Container(
              color: Colors.black54,
              child: const Center(child: CircularProgressIndicator()),
            ),
          if (_notFoundBarcode != null && !_processing)
            Align(
              alignment: Alignment.bottomCenter,
              child: SafeArea(
                child: Container(
                  width: double.infinity,
                  margin: const EdgeInsets.all(16),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: t.cardSurface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: t.hairline),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Produk belum terdaftar.',
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _notFoundBarcode!,
                        style: AppTheme.mono(fontSize: 12),
                      ),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: () =>
                            _scanNutritionLabel(_notFoundBarcode!),
                        icon: const Icon(Icons.document_scanner_rounded),
                        label: const Text('Foto Label Gizi'),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 48),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
