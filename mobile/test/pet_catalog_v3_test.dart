import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fml_mobile/demo_decks_page.dart';
import 'package:fml_mobile/demo_service.dart';
import 'package:fml_mobile/models.dart';
import 'package:fml_mobile/pet_catalog.dart';
import 'package:fml_mobile/pet_dinner_art.dart';
import 'package:fml_mobile/pet_models.dart';
import 'package:fml_mobile/pet_turn_forms.dart';
import 'package:fml_mobile/pet_visual.dart';

import 'app_test.dart' show openDemo;

Json _load(String path) => jsonDecode(File(path).readAsStringSync()) as Json;

class _MissingServing extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) {
    if (key.endsWith('dinner_apple_berry_pie.webp')) {
      throw FlutterError('Missing serving fixture');
    }
    return rootBundle.load(key);
  }
}

String? _asset(Widget image) => image is Image && image.image is AssetImage
    ? (image.image as AssetImage).assetName
    : null;

void main() {
  test('all 26 manifest bindings resolve to shipped illustrations', () {
    final manifest = _load(PetDinnerArt.manifestPath);
    final catalog = _load('assets/pet/demo_catalog.json');
    final art = PetDinnerArt.fromJson(manifest);
    expect(art.fallback, PetDinnerArt.fallbackPath);
    expect(File(art.fallback).existsSync(), isTrue);
    final rows = (manifest['results'] as List).cast<Json>();
    expect(rows.where((r) => r['catalog_version'] == 3), hasLength(16));
    expect(rows.where((r) => r['catalog_version'] == 2), hasLength(4));
    expect(rows.where((r) => r['catalog_version'] == 1), hasLength(6));
    expect({
      for (final row in rows)
        (row['variant_id'], row['result_id'], row['base_id']),
    }, hasLength(rows.length));
    for (final row in rows) {
      final path = art.serving(
        row['variant_id'] as String,
        row['result_id'] as String,
        row['base_id'] as String?,
      );
      expect('mobile/$path', row['image_path']);
      expect(File(path).existsSync(), isTrue);
    }
    for (final dinner in (catalog['demo_dinners'] as List).cast<Json>()) {
      for (final plate in (dinner['plates'] as List).cast<Json>()) {
        for (final result in (plate['finish_ids'] as List).cast<String>()) {
          expect(
            art.serving(
              dinner['id'] as String,
              result,
              plate['base_id'] as String,
            ),
            isNot(art.fallback),
          );
        }
      }
    }
    expect(art.serving('unknown', 'skillet_walnut', 'rye_toast'), art.fallback);
    expect(
      art.serving('orchard_toast_v2', 'oven_crumbs', 'oat_toast'),
      endsWith('dinner_oat_oven_crumbs.webp'),
    );
    expect(
      art.serving('orchard_toast_v2', 'oven_crumbs', 'rye_toast'),
      endsWith('dinner_oven.webp'),
    );
    expect(
      art.serving('breakfast_v1', 'banana_toast', null),
      endsWith('dinner_legacy_banana_toast.webp'),
    );
  });

  testWidgets('a saved first dinner turn shows the selected ingredients', (
    tester,
  ) async {
    final mission = PetMission.fromJson({
      'type': 'dinner',
      'variant_id': 'orchard_toast_v2',
      'day': '2026-11-29',
      'dinner': {
        'compose': {
          'plate': {
            'base': {'id': 'oat_toast', 'title': 'Овсяный тост'},
            'ingredients': [
              {'id': 'apple', 'title': 'Яблоко'},
              {'id': 'plum', 'title': 'Слива'},
            ],
          },
        },
      },
    });
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: PetDinnerPlate(mission, service: DemoService())),
      ),
    );
    expect(find.text('Тарелка партнёра'), findsOneWidget);
    expect(find.text('Овсяный тост'), findsOneWidget);
    expect(find.text('Яблоко'), findsOneWidget);
    expect(find.text('Слива'), findsOneWidget);
    expect(find.byType(PetPicture), findsNothing);
    expect(find.byType(PetDinnerServing), findsNothing);
  });

  testWidgets(
    'completed dinner retains server copy if its serving asset fails',
    (tester) async {
      final bundle = _MissingServing();
      await tester.runAsync(() => PetDinnerArt.load(bundle));
      final mission = PetMission.fromJson({
        'type': 'dinner',
        'variant_id': 'apple_pastry_v3',
        'day': '2026-11-28',
        'completed': true,
        'dinner': {
          'compose': {
            'plate': {
              'base': {'id': 'pastry_dough', 'title': 'Слоёное тесто'},
              'ingredients': [
                {'id': 'lingonberry', 'title': 'Брусника'},
              ],
            },
            'result': {
              'id': 'apple_berry_pie',
              'title': 'Брусничный пирожок',
              'presentation': 'Тёплый пирожок с ягодами.',
              'reaction': 'Лисёнок принюхался.',
            },
          },
        },
      });
      await tester.pumpWidget(
        MaterialApp(
          home: DefaultAssetBundle(
            bundle: bundle,
            child: Scaffold(
              body: PetDinnerPlate(mission, service: DemoService()),
            ),
          ),
        ),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
      expect(find.text('Брусничный пирожок'), findsOneWidget);
      expect(find.text('Брусника'), findsOneWidget);
      expect(find.text('Тёплый пирожок с ягодами.'), findsOneWidget);
      expect(
        find.byWidgetPredicate((w) => _asset(w) == PetDinnerArt.fallbackPath),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'demo menu reads an age-locked deck without exposing game actions',
    (tester) async {
      final catalog = (await tester.runAsync(loadPetDemoCatalog))!;
      final decks = (catalog['decks'] as List).cast<Json>();
      expect(decks, hasLength(12));
      expect(
        decks.fold<int>(0, (sum, deck) => sum + (deck['cards'] as List).length),
        250,
      );
      expect(decks.where((d) => d['adult_only'] == true), hasLength(4));
      await openDemo(tester);
      await tester.tap(find.byTooltip('Настройки деморежима'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Все колоды'));
      await tester.pumpAndSettle();
      expect(find.byType(DemoDecksPage), findsOneWidget);
      final adult = decks.firstWhere((d) => d['adult_only'] == true);
      final row = find.byKey(ValueKey(adult['id']));
      await tester.scrollUntilVisible(
        row,
        255,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(row);
      await tester.pumpAndSettle();
      final card = PetCard.fromJson((adult['cards'] as List).first as Json);
      expect(find.text(card.text), findsOneWidget);
      expect(find.text(card.options.first.label), findsOneWidget);
      expect(find.byType(ChoiceChip), findsNothing);
      expect(find.byType(FilledButton), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
