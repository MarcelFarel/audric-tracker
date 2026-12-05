import 'dart:convert';

import 'package:http/http.dart' as http;

import '../nutrition/nutrition_models.dart';

class OpenFoodFactsService {
  OpenFoodFactsService({http.Client? client})
    : _client = client ?? http.Client();

  final http.Client _client;

  Future<PackagedProductRecord?> lookupBarcode(String barcode) async {
    final clean = barcode.trim();
    if (clean.isEmpty) return null;

    final uri = Uri.parse(
      'https://world.openfoodfacts.org/api/v2/product/$clean.json'
      '?fields=product_name,product_name_id,brands,serving_quantity,nutriments',
    );

    final res = await _client
        .get(
          uri,
          headers: {'User-Agent': 'AudricTracker-Android/1.0 (personal-use)'},
        )
        .timeout(const Duration(seconds: 12));

    if (res.statusCode != 200) return null;

    final body = jsonDecode(res.body);
    if (body is! Map || body['status'] != 1 || body['product'] is! Map) {
      return null;
    }

    final product = Map<String, dynamic>.from(body['product'] as Map);
    final nutriments = product['nutriments'] is Map
        ? Map<String, dynamic>.from(product['nutriments'] as Map)
        : <String, dynamic>{};

    final name =
        ('${product['product_name_id'] ?? ''}'.trim().isNotEmpty
                ? '${product['product_name_id']}'
                : '${product['product_name'] ?? ''}')
            .trim();
    if (name.isEmpty) return null;

    double? pickNum(String key) {
      final v = nutriments[key];
      if (v is num) return v.toDouble();
      return double.tryParse('$v');
    }

    final servingG =
        double.tryParse('${product['serving_quantity'] ?? ''}') ?? 100.0;
    final factor = servingG / 100.0;

    double perServing(String baseKey) {
      final direct = pickNum('${baseKey}_serving');
      if (direct != null) return direct.clamp(0, 100000);
      final per100 = pickNum('${baseKey}_100g') ?? 0;
      return (per100 * factor).clamp(0, 100000);
    }

    // Sodium in mg (Open Food Facts stores sodium in grams or salt in grams)
    double sodiumMg = 0;
    final sodServingG = pickNum('sodium_serving');
    final sod100G = pickNum('sodium_100g');
    final saltServingG = pickNum('salt_serving');
    final salt100G = pickNum('salt_100g');
    if (sodServingG != null) {
      sodiumMg = sodServingG * 1000.0;
    } else if (sod100G != null) {
      sodiumMg = sod100G * factor * 1000.0;
    } else if (saltServingG != null) {
      sodiumMg = saltServingG * 400.0;
    } else if (salt100G != null) {
      sodiumMg = salt100G * factor * 400.0;
    }

    final kcalDirect = perServing('energy-kcal');
    final kjDirect = perServing('energy-kj');
    final energyFallback = perServing('energy');
    final energyDivisor =
        '${nutriments['energy_unit'] ?? ''}'.toLowerCase() == 'kcal'
        ? 1.0
        : 4.184;
    final resolvedKcal = kcalDirect > 0
        ? kcalDirect
        : (kjDirect > 0 ? kjDirect / 4.184 : energyFallback / energyDivisor);

    return PackagedProductRecord(
      barcode: clean,
      productName: name,
      brand: '${product['brands'] ?? ''}'.trim().isEmpty
          ? null
          : '${product['brands']}'.trim(),
      servingSizeG: servingG > 0 ? servingG : 100,
      caloriesPerServing: double.parse(resolvedKcal.toStringAsFixed(1)),
      proteinG: double.parse(perServing('proteins').toStringAsFixed(1)),
      carbsG: double.parse(perServing('carbohydrates').toStringAsFixed(1)),
      fatG: double.parse(perServing('fat').toStringAsFixed(1)),
      fiberG: double.parse(perServing('fiber').toStringAsFixed(1)),
      sugarG: double.parse(perServing('sugars').toStringAsFixed(1)),
      sodiumMg: double.parse(sodiumMg.toStringAsFixed(0)),
      source: 'open_food_facts',
      updatedAt: DateTime.now().toUtc(),
    );
  }
}
