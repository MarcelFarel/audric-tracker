import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';

import '../nutrition/nutrition_models.dart';
import '../utils/date_formatters.dart';

class FoodAnalysisResult {
  const FoodAnalysisResult({
    required this.mealTitle,
    required this.confidence,
    required this.estimationNotes,
    required this.items,
    this.modelUsed,
    this.fallbackReason,
  });

  final String mealTitle;
  final AiConfidence confidence;
  final String estimationNotes;
  final List<MealItemRecord> items;
  final String? modelUsed;
  final String? fallbackReason;

  String? get shortModelLabel {
    final m = modelUsed?.trim();
    if (m == null || m.isEmpty) return null;
    return switch (m) {
      'gemini-4-hydrogen' => 'Hydrogen',
      'gemini-3.8-flash' => 'Flash 3.8',
      'gemini-3.5-flash-lite' => 'Flash Lite',
      'gemini-4-neon' => 'Neon',
      _ => m,
    };
  }

  static FoodAnalysisResult fromJsonMap(
    Map<String, dynamic> json, {
    DateTime? date,
    String? modelUsed,
    String? fallbackReason,
  }) {
    const uuid = Uuid();
    final now = DateTime.now().toUtc();
    final eatenDate = formatIsoDate(date ?? DateTime.now());

    double numVal(Map<String, dynamic> m, String key, {double fallback = 0}) {
      final v = m[key];
      if (v is num) return v.toDouble().clamp(0, 100000);
      return double.tryParse('$v')?.clamp(0, 100000) ?? fallback;
    }

    final rawItems = json['items'];
    final parsedItems = <MealItemRecord>[];
    if (rawItems is List) {
      for (final entry in rawItems) {
        if (entry is! Map) continue;
        final m = Map<String, dynamic>.from(entry);
        final name = '${m['name'] ?? ''}'.trim();
        if (name.isEmpty) continue;
        final microsMap = m['micros'] is Map
            ? Map<String, dynamic>.from(m['micros'] as Map)
            : null;
        parsedItems.add(
          MealItemRecord(
            id: uuid.v4(),
            mealId: '',
            eatenDate: eatenDate,
            foodName: name,
            foodCategory: m['category']?.toString(),
            portionLabel: '${m['portion_label'] ?? '1 porsi'}'.trim(),
            grams: numVal(m, 'estimated_grams', fallback: 100),
            calories: numVal(m, 'calories'),
            proteinG: numVal(m, 'protein_g'),
            carbsG: numVal(m, 'carbs_g'),
            fatG: numVal(m, 'fat_g'),
            fiberG: numVal(m, 'fiber_g'),
            sugarG: numVal(m, 'sugar_g'),
            sodiumMg: numVal(m, 'sodium_mg'),
            micros: Micronutrients.fromMap(microsMap),
            updatedAt: now,
          ),
        );
      }
    }

    return FoodAnalysisResult(
      mealTitle: '${json['meal_title'] ?? 'Catatan Makan'}'.trim(),
      confidence:
          AiConfidence.fromValue(json['confidence']?.toString()) ??
          AiConfidence.medium,
      estimationNotes: '${json['estimation_notes'] ?? ''}'.trim(),
      items: parsedItems,
      modelUsed: modelUsed,
      fallbackReason: fallbackReason?.trim().isEmpty == true
          ? null
          : fallbackReason?.trim(),
    );
  }
}

class FoodAiException implements Exception {
  const FoodAiException(this.message);
  final String message;

  @override
  String toString() => message;
}

class FoodAiService {
  FoodAiService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  Future<FoodAnalysisResult> analyze({
    required String supabaseUrl,
    required String supabaseAnonKey,
    String? appSecret,
    String? accessToken,
    required String mode, // photo | text | nutrition_label
    String? imageBase64,
    String? text,
    String? userNote,
    DateTime? date,
  }) async {
    final cleanUrl = supabaseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    if (cleanUrl.isEmpty || supabaseAnonKey.trim().isEmpty) {
      throw const FoodAiException(
        'Konfigurasi Supabase belum diisi di tab Profil.',
      );
    }

    final uri = Uri.parse('$cleanUrl/functions/v1/analyze-food');
    final cleanSecret = appSecret?.trim() ?? '';
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'apikey': supabaseAnonKey.trim(),
      'Authorization': 'Bearer ${(accessToken ?? supabaseAnonKey).trim()}',
      if (cleanSecret.isNotEmpty) 'x-app-secret': cleanSecret,
    };

    final payload = <String, dynamic>{
      'mode': mode,
      'image_base64': ?imageBase64,
      if (imageBase64 != null) 'mime_type': 'image/jpeg',
      if (text != null && text.trim().isNotEmpty) 'text': text.trim(),
      if (userNote != null && userNote.trim().isNotEmpty)
        'user_note': userNote.trim(),
    };

    final response = await _client
        .post(uri, headers: headers, body: jsonEncode(payload))
        .timeout(const Duration(seconds: 70));

    if (response.statusCode < 200 || response.statusCode >= 300) {
      String msg = 'Gagal menghubungi layanan AI (${response.statusCode}).';
      try {
        final decoded = jsonDecode(response.body);
        if (decoded is Map && decoded['error'] != null) {
          msg = decoded['error'].toString();
        }
      } catch (_) {}
      throw FoodAiException(msg);
    }

    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) {
      throw const FoodAiException('Format respons AI tidak valid.');
    }

    final modelUsed = response.headers['x-model-used'];
    final fallbackReason = response.headers['x-fallback-reason'];
    final result = FoodAnalysisResult.fromJsonMap(
      decoded,
      date: date,
      modelUsed: modelUsed,
      fallbackReason: fallbackReason,
    );
    if (result.items.isEmpty) {
      throw const FoodAiException('Makanan tidak terdeteksi. Coba foto ulang.');
    }
    return result;
  }
}
