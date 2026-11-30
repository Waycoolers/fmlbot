import 'dart:convert';

import 'package:flutter/services.dart';

import 'models.dart';
import 'pet_activity_models.dart';

Json? _demoCatalog;

Future<Json> loadPetDemoCatalog() async => _demoCatalog ??=
    jsonDecode(await rootBundle.loadString('assets/pet/demo_catalog.json'))
        as Json;

String? petJourneyOption(
  Json catalog,
  PetRound round,
  PetRoundMove move,
  PetAnswer answer,
) {
  final version = round.contentVersion;
  final compatible = catalog['compatible_journey_versions'] as List?;
  final data =
      version == catalog['version'] || (compatible?.contains(version) ?? false)
      ? catalog
      : version == 1
      ? catalog['legacy_journeys'] as Json
      : null;
  final journey = data?[round.game.name] as Json?;
  if (journey == null || journey['id'] != round.contentId) return null;
  final chapters = journey['chapters'] as List;
  final chapterIndex = (move.turn - 1) ~/ 2;
  if (chapterIndex < 0 || chapterIndex >= chapters.length) return null;
  final chapter = chapters[chapterIndex] as Json;
  final previous = round.moves
      .where((item) => item.turn == move.turn - 1)
      .firstOrNull;
  final branch = previous?.answers.firstOrNull?.optionId;
  final card = move.turn.isOdd
      ? chapter['first'] as Json
      : (chapter['second'] as Json)[branch] as Json?;
  return card == null || card['id'] != answer.cardId
      ? null
      : PetCard.fromJson(card).labelFor(answer.optionId);
}
