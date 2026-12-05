import 'dart:convert';

import 'package:audric_tracker/core/network/food_ai_service.dart';
import 'package:audric_tracker/core/nutrition/nutrition_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('FoodAnalysisResult parses full Indonesian meal breakdown cleanly', () {
    final res = FoodAnalysisResult.fromJsonMap({
      'meal_title': 'Nasi Warteg Ayam Bakar',
      'confidence': 'high',
      'estimation_notes': 'Asumsi: nasi 180g, kecap 1 sdm',
      'items': [
        {
          'name': 'Nasi Putih',
          'category': 'Karbo',
          'portion_label': '1 piring',
          'estimated_grams': 180,
          'calories': 234,
          'protein_g': 4.3,
          'carbs_g': 51.0,
          'fat_g': 0.4,
          'fiber_g': 0.7,
          'sugar_g': 0.2,
          'sodium_mg': 5,
          'micros': {
            'vitamin_a_mcg': 0,
            'vitamin_c_mg': 0,
            'vitamin_d_mcg': 0,
            'vitamin_b12_mcg': 0,
            'calcium_mg': 18,
            'iron_mg': 0.6,
            'potassium_mg': 63,
          },
        },
        {
          'name': 'Ayam Bakar Dada',
          'category': 'Protein',
          'portion_label': '1 potong',
          'estimated_grams': 120,
          'calories': 220,
          'protein_g': 34.0,
          'carbs_g': 6.0,
          'fat_g': 6.5,
          'fiber_g': 0.0,
          'sugar_g': 4.5,
          'sodium_mg': 420,
          'micros': {
            'vitamin_a_mcg': 18,
            'vitamin_c_mg': 1.2,
            'vitamin_d_mcg': 0.3,
            'vitamin_b12_mcg': 0.4,
            'calcium_mg': 16,
            'iron_mg': 1.1,
            'potassium_mg': 310,
          },
        },
      ],
    });

    expect(res.mealTitle, 'Nasi Warteg Ayam Bakar');
    expect(res.confidence, AiConfidence.high);
    expect(res.items.length, 2);
    expect(res.items[1].proteinG, 34.0);
    expect(res.items[1].micros.potassiumMg, 310);
  });

  test('FoodAnalysisResult handles missing micros and clamps negatives safely', () {
    final res = FoodAnalysisResult.fromJsonMap({
      'meal_title': 'Es Teh',
      'confidence': 'unknown_value',
      'items': [
        {
          'name': 'Es Teh Manis',
          'estimated_grams': 250,
          'calories': -10,
          'sugar_g': 22,
        },
      ],
    });

    expect(res.confidence, AiConfidence.medium);
    expect(res.items.single.calories, 0);
    expect(res.items.single.sugarG, 22);
    expect(res.items.single.micros.vitaminCMg, 0);
  });

  test('FoodAnalysisResult maps X-Model-Used and fallbackReason cleanly', () {
    FoodAnalysisResult makeWith(String? model, {String? fallbackReason}) =>
        FoodAnalysisResult.fromJsonMap(
          {
            'meal_title': 'Telur Rebus',
            'confidence': 'high',
            'items': [
              {'name': 'Telur Rebus', 'estimated_grams': 100, 'calories': 155},
            ],
          },
          modelUsed: model,
          fallbackReason: fallbackReason,
        );

    expect(makeWith('gemini-4-hydrogen').shortModelLabel, 'Hydrogen');
    expect(makeWith('gemini-4-neon').shortModelLabel, 'Neon');
    expect(makeWith('gemini-3.8-flash').shortModelLabel, 'Flash 3.8');
    expect(makeWith('gemini-3.5-flash-lite').shortModelLabel, 'Flash Lite');
    expect(makeWith(null).shortModelLabel, isNull);
    expect(
      makeWith('gemini-3.8-flash', fallbackReason: ' gemini-4-hydrogen:503 ')
          .fallbackReason,
      'gemini-4-hydrogen:503',
    );
    expect(makeWith('gemini-4-hydrogen', fallbackReason: '  ').fallbackReason, isNull);
  });

  group('FoodAiService.analyze headers & diagnostics', () {
    final sampleBody = jsonEncode({
      'meal_title': 'Telur Rebus',
      'confidence': 'high',
      'estimation_notes': 'Asumsi: 2 butir',
      'items': [
        {
          'name': 'Telur Rebus',
          'category': 'Protein',
          'portion_label': '2 butir',
          'estimated_grams': 100,
          'calories': 155,
          'protein_g': 13,
          'carbs_g': 1.1,
          'fat_g': 11,
          'fiber_g': 0,
          'sugar_g': 1.1,
          'sodium_mg': 124,
        },
      ],
    });

    test('sends x-app-secret when provided and reads X-Model-Used & X-Fallback-Reason', () async {
      Map<String, String>? capturedHeaders;
      final mockClient = MockClient((req) async {
        capturedHeaders = req.headers;
        return http.Response(
          sampleBody,
          200,
          headers: {
            'content-type': 'application/json',
            'x-model-used': 'gemini-3.8-flash',
            'x-fallback-reason': 'gemini-4-hydrogen:503',
          },
        );
      });

      final service = FoodAiService(client: mockClient);
      final res = await service.analyze(
        supabaseUrl: 'https://demo.supabase.co',
        supabaseAnonKey: 'anon-key',
        appSecret: ' secret-123 ',
        mode: 'text',
        text: 'telur rebus 2 butir',
      );

      expect(capturedHeaders?['x-app-secret'], 'secret-123');
      expect(res.modelUsed, 'gemini-3.8-flash');
      expect(res.shortModelLabel, 'Flash 3.8');
      expect(res.fallbackReason, 'gemini-4-hydrogen:503');
    });

    test('omits x-app-secret when empty or whitespace', () async {
      Map<String, String>? capturedHeaders;
      final mockClient = MockClient((req) async {
        capturedHeaders = req.headers;
        return http.Response(
          sampleBody,
          200,
          headers: {
            'content-type': 'application/json',
            'x-model-used': 'gemini-4-hydrogen',
          },
        );
      });

      final service = FoodAiService(client: mockClient);
      final res = await service.analyze(
        supabaseUrl: 'https://demo.supabase.co',
        supabaseAnonKey: 'anon-key',
        appSecret: '   ',
        mode: 'text',
        text: 'telur rebus 2 butir',
      );

      expect(capturedHeaders?.containsKey('x-app-secret'), isFalse);
      expect(res.shortModelLabel, 'Hydrogen');
      expect(res.fallbackReason, isNull);
    });
  });
}
