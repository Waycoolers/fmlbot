import 'fml_service.dart';
import 'models.dart';
import 'pet_demo_games.dart';
import 'pet_models.dart';

final class DemoPetRoom {
  DemoPetRoom({DateTime Function()? now, this.catalog, this.players})
    : _now = now ?? DateTime.now;

  static const _actionReward = 5;
  static const _bonusReward = 10;
  static const _moscowOffset = Duration(hours: 3);
  static const _prices = {
    PetItemKind.ball: 120,
    PetItemKind.bed: 200,
    PetItemKind.starLamp: 320,
  };

  final DateTime Function() _now;
  final ({Profile me, Profile partner})? Function()? players;
  Json? catalog;
  int _extraDays = 0;
  PetPair? _pair;
  _DemoPet? _pet;
  int _lastId = 0;

  DateTime _demoNow() => _now().add(Duration(days: _extraDays));

  ({String day, DateTime resetsAt}) _time() {
    final moscow = _demoNow().toUtc().add(_moscowOffset);
    final date = DateTime.utc(moscow.year, moscow.month, moscow.day);
    return (
      day: date.toIso8601String().substring(0, 10),
      resetsAt: date.add(const Duration(days: 1) - _moscowOffset),
    );
  }

  void _syncPair(PetPair? activePair) {
    if (activePair == null || !activePair.matches(_pair)) {
      _pair = activePair;
      _pet = null;
      _extraDays = 0;
    }
  }

  PetState state(
    PetPair? activePair, {
    PetCareResult? careResult,
    PetRound? round,
    int starsAwarded = 0,
  }) {
    _syncPair(activePair);
    final pet = _pet;
    if (activePair == null) return const PetState(stage: PetStage.unpaired);
    final participants = players?.call();
    if (pet == null) {
      return PetState(
        stage: PetStage.empty,
        pair: activePair,
        players: participants,
      );
    }
    final egg = PetEgg(
      progress: (pet.warmedByMe ? 1 : 0) + (pet.warmedByPartner ? 1 : 0),
      requiredContributions: 2,
      warmedByMe: pet.warmedByMe,
      warmedByPartner: pet.warmedByPartner,
    );
    final species = pet.species;
    if (species == null) {
      return PetState(
        stage: PetStage.egg,
        pair: activePair,
        players: participants,
        pet: CouplePet(id: pet.id, egg: egg, balance: pet.balance),
      );
    }
    final time = _time();
    final myActions = pet.day == time.day ? pet.myActions : <PetCareAction>{};
    final partnerActions = pet.day == time.day
        ? pet.partnerActions
        : <PetCareAction>{};
    final bonus = myActions.isNotEmpty && partnerActions.isNotEmpty;
    final games = pet.games;
    final mission = games?.mission();
    return PetState(
      stage: PetStage.hatched,
      pair: activePair,
      players: participants,
      careResult: careResult,
      round: round,
      starsAwarded: starsAwarded,
      pet: CouplePet(
        id: pet.id,
        egg: egg,
        balance: pet.balance,
        hatch: PetHatch(
          species: species,
          appearance: 'purple_fox',
          name: pet.name,
          seen: pet.hatchSeen,
        ),
        home: games == null ? null : PetHome.fromJson(games.home()),
        mission: mission == null ? null : PetMission.fromJson(mission),
        care: PetCare(
          day: time.day,
          resetsAt: time.resetsAt,
          myActions: Set.unmodifiable(myActions),
          partnerActions: Set.unmodifiable(partnerActions),
          actionReward: _actionReward,
          bonusReward: _bonusReward,
          bonusAwarded: bonus,
          starsEarned:
              (myActions.length + partnerActions.length) * _actionReward +
              (bonus ? _bonusReward : 0),
          dailyMax:
              PetCareAction.values.length * 2 * _actionReward + _bonusReward,
        ),
        shop: [
          for (final entry in _prices.entries)
            PetShopItem(
              kind: entry.key,
              price: entry.value,
              purchased: pet.purchases.contains(entry.key),
              canBuy:
                  !pet.purchases.contains(entry.key) &&
                  pet.balance >= entry.value,
            ),
        ],
      ),
    );
  }

  void _checkPair(PetPair? activePair, PetPair expected) {
    _syncPair(activePair);
    if (!expected.matches(activePair)) {
      throw const AppError('Связь с партнёром изменилась.', status: 409);
    }
  }

  _DemoPet _checkPet(
    PetPair? activePair,
    PetPair expected,
    int id, {
    bool requireHatched = true,
  }) {
    _checkPair(activePair, expected);
    final pet = _pet;
    if (pet == null || pet.id != id) {
      throw const AppError('У пары изменился питомец.', status: 409);
    }
    if (requireHatched && pet.species == null) {
      throw const AppError('Сначала дождитесь вылупления.', status: 409);
    }
    return pet;
  }

  PetState create(PetPair? activePair, PetPair expected) {
    _checkPair(activePair, expected);
    _pet ??= _DemoPet(++_lastId);
    return state(activePair);
  }

  PetState warm(
    PetPair? activePair,
    PetPair expected,
    int id, {
    bool asPartner = false,
  }) {
    final pet = _checkPet(activePair, expected, id, requireHatched: false);
    if (asPartner) {
      pet.warmedByPartner = true;
    } else {
      pet.warmedByMe = true;
    }
    if (pet.warmedByMe && pet.warmedByPartner && pet.species == null) {
      pet.species = PetSpecies.fox;
      if (catalog case final Json data) {
        pet.games = DemoPetGames(data, _demoNow);
      }
    }
    return state(activePair);
  }

  PetState seeHatch(PetPair? activePair, PetPair expected, int id) {
    _checkPet(activePair, expected, id).hatchSeen = true;
    return state(activePair);
  }

  PetState care(
    PetPair? activePair,
    PetPair expected,
    int id,
    PetCareAction action,
    String day, {
    bool asPartner = false,
  }) {
    final pet = _checkPet(activePair, expected, id);
    if (day != _time().day) {
      throw const AppError('В Москве уже новый день.', status: 409);
    }
    if (pet.day != day) {
      pet.day = day;
      pet.myActions.clear();
      pet.partnerActions.clear();
    }
    final actions = asPartner ? pet.partnerActions : pet.myActions;
    final otherActions = asPartner ? pet.myActions : pet.partnerActions;
    final qualifiesForBonus = actions.isEmpty && otherActions.isNotEmpty;
    final added = actions.add(action);
    final stars = added ? _actionReward : 0;
    final bonus = added && qualifiesForBonus ? _bonusReward : 0;
    pet.balance += stars + bonus;
    return state(
      activePair,
      careResult: PetCareResult(
        action: action,
        starsAwarded: stars,
        bonusStarsAwarded: bonus,
      ),
    );
  }

  PetState buy(
    PetPair? activePair,
    PetPair expected,
    int id,
    PetItemKind item,
  ) {
    final pet = _checkPet(activePair, expected, id);
    if (pet.purchases.contains(item)) return state(activePair);
    final price = _prices[item]!;
    if (price > pet.balance) {
      throw const AppError(
        'В общей копилке пока не хватает звёздочек.',
        status: 409,
      );
    }
    pet.purchases.add(item);
    pet.balance -= price;
    return state(activePair);
  }

  PetState rename(PetPair? activePair, PetPair expected, int id, String name) {
    final pet = _checkPet(activePair, expected, id);
    final error = validatePetName(name);
    if (error != null) throw AppError(error, status: 400);
    pet.name = name.trim();
    return state(activePair);
  }

  DemoPetGames _games(PetPair? activePair, int id) {
    _syncPair(activePair);
    final pet = _pet;
    if (pet?.id == id && pet?.games != null) return pet!.games!;
    throw const AppError(
      'У пары изменился питомец.',
      status: 409,
      code: 'pet_changed',
    );
  }

  PetState stroke(
    PetPair? activePair,
    PetPair expected,
    int id,
    String day, {
    bool partner = false,
  }) {
    _checkPair(activePair, expected);
    _games(activePair, id).stroke(day, partner: partner);
    return state(activePair);
  }

  PetState rest(PetPair? activePair, PetPair expected, int id) {
    final pet = _checkPet(activePair, expected, id);
    if (!pet.purchases.contains(PetItemKind.bed)) {
      throw const AppError(
        'Сначала купите лежанку.',
        status: 409,
        code: 'pet_bed_required',
      );
    }
    _games(activePair, id).resting = true;
    return state(activePair);
  }

  PetState mission(
    PetPair? activePair,
    PetPair expected,
    int id,
    PetMission mission,
    Json? answer, {
    bool partner = false,
  }) {
    final pet = _checkPet(activePair, expected, id);
    final stars = _games(
      activePair,
      id,
    ).dinner(mission, answer, partner: partner);
    pet.balance += stars;
    return state(activePair, starsAwarded: stars);
  }

  PetState startRound(
    PetPair? activePair,
    PetPair expected,
    int id,
    PetOffer offer,
  ) {
    _checkPair(activePair, expected);
    final round = _games(activePair, id).start(offer);
    return state(activePair, round: round);
  }

  PetRound round(PetPair? activePair, int id, int roundId) =>
      _games(activePair, id).view(roundId);

  PetState playRound(
    PetPair? activePair,
    PetPair expected,
    int id,
    PetRound round,
    List<PetAnswer>? answers, {
    bool partner = false,
  }) {
    final pet = _checkPet(activePair, expected, id);
    final games = _games(activePair, id);
    final stars = games.play(round, answers, partner: partner);
    pet.balance += stars;
    return state(activePair, round: games.view(round.id), starsAwarded: stars);
  }

  PetState retryStory(
    PetPair? activePair,
    PetPair expected,
    int id,
    int roundId,
  ) {
    _checkPair(activePair, expected);
    final games = _games(activePair, id);
    return state(activePair, round: games.view(roundId));
  }

  PetAlbum album(PetPair? activePair, int id, int? before) =>
      _games(activePair, id).album(before);

  PetState shelf(
    PetPair? activePair,
    PetPair expected,
    int id,
    int entryId,
    bool onShelf,
  ) {
    _checkPair(activePair, expected);
    _games(activePair, id).setShelf(entryId, onShelf);
    return state(activePair);
  }

  PetState nextDay(PetPair? activePair, PetPair expected, int id) {
    _checkPair(activePair, expected);
    _games(activePair, id);
    _extraDays++;
    return state(activePair);
  }
}

final class _DemoPet {
  _DemoPet(this.id);

  final int id;
  bool warmedByMe = false;
  bool warmedByPartner = false;
  PetSpecies? species;
  DemoPetGames? games;
  bool hatchSeen = false;
  String? name;
  int balance = 1000;
  String? day;
  final myActions = <PetCareAction>{};
  final partnerActions = <PetCareAction>{};
  final purchases = <PetItemKind>{};
}
