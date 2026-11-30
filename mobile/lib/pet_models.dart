import 'models.dart';
import 'pet_activity_models.dart';

export 'pet_activity_models.dart';

enum PetStage { unpaired, empty, egg, hatched }

enum PetSpecies {
  fox('fox', 'Лисёнок'),
  puppy('puppy', 'Щенок'),
  wingedDragon('winged_dragon', 'Крылатый дракончик');

  const PetSpecies(this.code, this.title);

  final String code;
  final String title;

  static PetSpecies fromCode(String code) =>
      values.firstWhere((species) => species.code == code);
}

enum PetCareAction {
  feed('Покормить', 'С аппетитом!'),
  play('Поиграть', 'Вот это веселье!'),
  stroke('Погладить', 'Как уютно!');

  const PetCareAction(this.title, this.reaction);

  final String title;
  final String reaction;
}

enum PetItemKind {
  ball(
    'ball',
    'Мячик',
    'Толкни мячик, когда лисёнок бодрствует. Он догонит его и принесёт обратно.',
    'Толкнуть мячик',
  ),
  bed(
    'bed',
    'Лежанка',
    'Нажми на лежанку, чтобы уложить лисёнка отдыхать. Погладь его, чтобы разбудить.',
    'Уложить на лежанку',
  ),
  starLamp(
    'star_lamp',
    'Звёздный светильник',
    'Светильник меняет освещение в домике. При вечернем свете можно открыть последнюю готовую сказку.',
    'Вечерний свет',
  );

  const PetItemKind(this.code, this.title, this.description, this.roomAction);

  final String code;
  final String title;
  final String description;
  final String roomAction;

  static PetItemKind fromCode(String code) =>
      values.firstWhere((item) => item.code == code);
}

final class PetPair {
  const PetPair({required this.partnerId, required this.version});

  factory PetPair.fromJson(Json json) => PetPair(
    partnerId: json['partner_id'] as int,
    version: json['version'] as int,
  );

  final int partnerId;
  final int version;

  Json toJson() => {'partner_id': partnerId, 'version': version};

  bool matches(PetPair? other) =>
      other != null && partnerId == other.partnerId && version == other.version;
}

final class PetState {
  const PetState({
    required this.stage,
    this.pair,
    this.pet,
    this.players,
    this.careResult,
    this.round,
    this.starsAwarded = 0,
  });

  factory PetState.fromJson(Json json) => PetState(
    stage: PetStage.values.byName(json['status'] as String),
    pair: switch (json['pair']) {
      final Json pair => PetPair.fromJson(pair),
      _ => null,
    },
    pet: switch (json['pet']) {
      final Json pet => CouplePet.fromJson(pet),
      _ => null,
    },
    players: switch (json['players']) {
      final Json players => (
        me: Profile.fromJson(players['me'] as Json),
        partner: Profile.fromJson(players['partner'] as Json),
      ),
      _ => null,
    },
    careResult: switch (json['care_result']) {
      final Json result => PetCareResult.fromJson(result),
      _ => null,
    },
    round: switch (json['round']) {
      final Json round => PetRound.fromJson(round),
      _ => null,
    },
    starsAwarded: switch (json['round_result'] ?? json['mission_result']) {
      final Json receipt => receipt['stars_awarded'] as int? ?? 0,
      _ => 0,
    },
  );

  final PetStage stage;
  final PetPair? pair;
  final CouplePet? pet;
  final ({Profile me, Profile partner})? players;
  final PetCareResult? careResult;
  final PetRound? round;
  final int starsAwarded;
}

final class CouplePet {
  const CouplePet({
    required this.id,
    required this.egg,
    required this.balance,
    this.hatch,
    this.care,
    this.home,
    this.mission,
    this.shop = const [],
  });

  factory CouplePet.fromJson(Json json) => CouplePet(
    id: json['id'] as int,
    egg: PetEgg.fromJson(json['egg'] as Json),
    balance: json['balance'] as int,
    hatch: switch (json['hatch']) {
      final Json hatch => PetHatch.fromJson(hatch),
      _ => null,
    },
    care: switch (json['care']) {
      final Json care => PetCare.fromJson(care),
      _ => null,
    },
    home: switch (json['home']) {
      final Json home => PetHome.fromJson(home),
      _ => null,
    },
    mission: switch (json['mission']) {
      final Json mission => PetMission.fromJson(mission),
      _ => null,
    },
    shop: [
      for (final item in (json['shop'] as List<dynamic>? ?? []))
        PetShopItem.fromJson(item as Json),
    ],
  );

  final int id;
  final PetEgg egg;
  final int balance;
  final PetHatch? hatch;
  final PetCare? care;
  final PetHome? home;
  final PetMission? mission;
  final List<PetShopItem> shop;

  PetCare? get legacyCare {
    final care = this.care;
    final home = this.home;
    if (care == null || home == null) return care;
    return (home.legacyCareActive ?? (care.starsEarned > 0)) ? care : null;
  }
}

final class PetEgg {
  const PetEgg({
    required this.progress,
    required this.requiredContributions,
    required this.warmedByMe,
    required this.warmedByPartner,
  });

  factory PetEgg.fromJson(Json json) => PetEgg(
    progress: json['progress'] as int,
    requiredContributions: json['required'] as int,
    warmedByMe: json['warmed_by_me'] as bool,
    warmedByPartner: json['warmed_by_partner'] as bool,
  );

  final int progress;
  final int requiredContributions;
  final bool warmedByMe;
  final bool warmedByPartner;
}

final class PetHatch {
  const PetHatch({
    required this.species,
    this.appearance,
    this.name,
    required this.seen,
  });

  factory PetHatch.fromJson(Json json) => PetHatch(
    species: PetSpecies.fromCode(json['species'] as String),
    appearance: json['appearance'] as String?,
    name: json['name'] as String?,
    seen: json['seen'] as bool,
  );

  final PetSpecies species;
  final String? appearance;
  final String? name;
  final bool seen;
}

final class PetCare {
  const PetCare({
    required this.day,
    required this.resetsAt,
    required this.myActions,
    required this.partnerActions,
    required this.actionReward,
    required this.bonusReward,
    required this.bonusAwarded,
    required this.starsEarned,
    required this.dailyMax,
  });

  factory PetCare.fromJson(Json json) => PetCare(
    day: json['day'] as String,
    resetsAt: DateTime.parse(json['resets_at'] as String),
    myActions: _actions(json['my_actions'] as List<dynamic>),
    partnerActions: _actions(json['partner_actions'] as List<dynamic>),
    actionReward: json['action_reward'] as int,
    bonusReward: json['bonus_reward'] as int,
    bonusAwarded: json['bonus_awarded'] as bool,
    starsEarned: json['stars_earned'] as int,
    dailyMax: json['daily_max'] as int,
  );

  final String day;
  final DateTime resetsAt;
  final Set<PetCareAction> myActions;
  final Set<PetCareAction> partnerActions;
  final int actionReward;
  final int bonusReward;
  final bool bonusAwarded;
  final int starsEarned;
  final int dailyMax;

  static Set<PetCareAction> _actions(List<dynamic> values) => {
    for (final value in values) PetCareAction.values.byName(value as String),
  };
}

final class PetCareResult {
  const PetCareResult({
    required this.action,
    required this.starsAwarded,
    required this.bonusStarsAwarded,
  });

  factory PetCareResult.fromJson(Json json) => PetCareResult(
    action: PetCareAction.values.byName(json['action'] as String),
    starsAwarded: json['stars_awarded'] as int,
    bonusStarsAwarded: json['bonus_stars_awarded'] as int,
  );

  final PetCareAction action;
  final int starsAwarded;
  final int bonusStarsAwarded;
}

final class PetShopItem {
  const PetShopItem({
    required this.kind,
    required this.price,
    required this.purchased,
    required this.canBuy,
  });

  factory PetShopItem.fromJson(Json json) => PetShopItem(
    kind: PetItemKind.fromCode(json['id'] as String),
    price: json['price'] as int,
    purchased: json['purchased'] as bool,
    canBuy: json['can_buy'] as bool,
  );

  final PetItemKind kind;
  final int price;
  final bool purchased;
  final bool canBuy;
}

String? validatePetName(String? value) {
  final name = value?.trim() ?? '';
  if (name.isEmpty ||
      name.runes.length > 40 ||
      _petNameControls.hasMatch(name)) {
    return 'Введите имя от 1 до 40 символов.';
  }
  return null;
}

final _petNameControls = RegExp(r'[\x00-\x1f\x7f-\x9f]');
