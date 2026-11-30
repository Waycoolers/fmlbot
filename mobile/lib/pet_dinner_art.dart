import 'dart:convert';

import 'package:flutter/material.dart';

import 'models.dart';

class PetDinnerArt {
  PetDinnerArt.fromJson(Json manifest)
    : fallback = _asset(manifest['fallback_image_path'] as String),
      _servings = {
        for (final serving in (manifest['results'] as List).cast<Json>())
          (
            serving['variant_id'] as String,
            serving['result_id'] as String,
            serving['base_id'] as String?,
          ): _asset(
            serving['image_path'] as String,
          ),
      };

  static const manifestPath = 'assets/pet/dinner_v3/manifest.json';
  static const fallbackPath =
      'assets/pet/dinner_v3/dinner_serving_fallback.webp';
  static final _bundles = Expando<Future<PetDinnerArt>>();

  final String fallback;
  final Map<(String, String, String?), String> _servings;

  static String _asset(String path) =>
      path.replaceFirst(RegExp(r'^mobile/'), '');

  static Future<PetDinnerArt> load(AssetBundle bundle) =>
      _bundles[bundle] ??= bundle
          .loadString(manifestPath)
          .then((raw) => PetDinnerArt.fromJson(jsonDecode(raw) as Json));

  String serving(String variant, String? result, String? base) {
    if (result == null) return fallback;
    return _servings[(variant, result, base)] ??
        _servings[(variant, result, null)] ??
        fallback;
  }
}

class PetDinnerServing extends StatelessWidget {
  const PetDinnerServing({
    super.key,
    required this.variant,
    this.result,
    this.base,
  });

  final String variant;
  final String? result;
  final String? base;

  Widget _picture(String asset, String fallback) => Image.asset(
    asset,
    fit: BoxFit.contain,
    excludeFromSemantics: true,
    errorBuilder: (_, _, _) => asset == fallback
        ? const Icon(Icons.restaurant_outlined)
        : _picture(fallback, fallback),
  );

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: PetDinnerArt.load(DefaultAssetBundle.of(context)),
    builder: (context, snapshot) {
      final art = snapshot.data;
      final fallback = art?.fallback ?? PetDinnerArt.fallbackPath;
      return _picture(
        art?.serving(variant, result, base) ?? fallback,
        fallback,
      );
    },
  );
}
