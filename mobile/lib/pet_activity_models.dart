import 'models.dart';

List<T> _items<T>(Object? json, T Function(Json) decode) => [
  for (final item in json as List? ?? const []) decode(item as Json),
];

T? _optional<T>(Object? json, T Function(Json) decode) =>
    json is Json ? decode(json) : null;

enum PetAge {
  baby('Малыш'),
  grown('Подросший'),
  adult('Взрослый');

  const PetAge(this.title);
  final String title;
}

enum PetGame {
  dinner('Ужин вдвоём'),
  lullaby('Колыбельная'),
  story('Сказка на ночь'),
  quiz('Квиз дня'),
  walk('Прогулка'),
  lighthouse('Маяк');

  const PetGame(this.title);
  final String title;

  bool get isMission => this == dinner || this == lullaby;
  bool get isJourney => this == walk || this == lighthouse;
}

enum PetQuizMode {
  sameWave('same_wave', 'На одной волне'),
  guessChoice('guess_choice', 'Угадай мой выбор'),
  buildEvening('build_evening', 'Соберите вечер');

  const PetQuizMode(this.code, this.title);
  final String code;
  final String title;

  static PetQuizMode? fromCode(Object? code) =>
      values.where((mode) => mode.code == code).firstOrNull;
}

enum PetRoundStatus {
  open('open'),
  generating('generating'),
  generationFailed('generation_failed'),
  ready('ready');

  const PetRoundStatus(this.code);
  final String code;

  static PetRoundStatus fromCode(String code) =>
      values.firstWhere((status) => status.code == code);
}

final class PetHome {
  PetHome.fromJson(Json json)
    : day = json['day'] as String,
      resetsAt = DateTime.parse(json['resets_at'] as String),
      care = PetStrokeStatus.fromJson(json['care'] as Json),
      legacyCareActive = json['legacy_care_active'] as bool?,
      age = PetAge.values.byName(
        (json['age'] ?? (json['growth'] as Json?)?['age']) as String,
      ),
      growthEvent = _optional(json['growth_event'], PetGrowthEvent.fromJson),
      resting = json['resting'] == true,
      lastStory = _optional(json['last_story'], PetStoryLink.fromJson),
      offers = _items(json['offers'], PetOffer.fromJson),
      rounds = _items(json['rounds'], PetRound.fromJson),
      decks = _items(json['decks'], PetDeck.fromJson),
      shelf = _items(json['shelf'], PetAlbumEntry.fromJson),
      map = json['map'] as String? ?? 'missing';

  final String day;
  final DateTime resetsAt;
  final PetStrokeStatus care;
  final bool? legacyCareActive;
  final PetAge age;
  final PetGrowthEvent? growthEvent;
  final bool resting;
  final PetStoryLink? lastStory;
  final List<PetOffer> offers;
  final List<PetRound> rounds;
  final List<PetDeck> decks;
  final List<PetAlbumEntry> shelf;
  final String map;
}

final class PetStrokeStatus {
  PetStrokeStatus.fromJson(Json json)
    : mine = json['stroked_by_me'] == true,
      partner = json['stroked_by_partner'] == true,
      completed = json['completed'] == true;

  final bool mine;
  final bool partner;
  final bool completed;
}

final class PetGrowthEvent {
  PetGrowthEvent.fromJson(Json json)
    : age = PetAge.values.byName(json['age'] as String),
      occurredAt = DateTime.parse(json['occurred_at'] as String);

  final PetAge age;
  final DateTime occurredAt;
}

final class PetStoryLink {
  PetStoryLink.fromJson(Json json)
    : id = json['round_id'] as int,
      title = json['title'] as String;

  final int id;
  final String title;
}

final class PetOffer {
  PetOffer.fromJson(Json json)
    : game = PetGame.values.byName(json['kind'] as String),
      mode = PetQuizMode.fromCode(json['mode']),
      contentId = json['content_id'] as String,
      contentVersion = json['content_version'] as int,
      title = json['title'] as String,
      day = json['day'] as String?,
      available = json['available'] == true,
      reason = json['reason'] as String?,
      roundId = json['round_id'] as int?;

  final PetGame game;
  final PetQuizMode? mode;
  final String contentId;
  final int contentVersion;
  final String title;
  final String? day;
  final bool available;
  final String? reason;
  final int? roundId;

  Json toJson() => {
    'kind': game.name,
    'content_id': contentId,
    'content_version': contentVersion,
    if (day != null) 'day': day,
  };
}

final class PetDeck {
  PetDeck.fromJson(Json json)
    : title = json['title'] as String,
      minAge = PetAge.values.byName(json['min_age'] as String),
      adultOnly = json['adult_only'] == true,
      available = json['available'] == true;

  final String title;
  final PetAge minAge;
  final bool adultOnly;
  final bool available;
}

final class PetRound {
  PetRound.fromJson(Json json)
    : id = json['id'] as int,
      game = PetGame.values.byName(json['kind'] as String),
      mode = PetQuizMode.fromCode(json['mode']),
      contentId = json['content_id'] as String,
      contentVersion = json['content_version'] as int,
      title = json['title'] as String,
      day = json['day'] as String?,
      status = PetRoundStatus.fromCode(json['status'] as String),
      turn = json['current_turn'] as int?,
      canPlay = json['can_play'] == true,
      premise = json['premise'] as String?,
      chapterId = json['chapter_id'] as String?,
      chapterTitle = json['chapter_title'] as String?,
      scene = json['scene'] as String?,
      cards = _items(json['cards'], PetCard.fromJson),
      moves = _items(json['moves'], PetRoundMove.fromJson),
      result = _optional(json['result'], PetRoundResult.fromJson),
      canRetryGeneration = json['can_retry_generation'] == true;

  final int id;
  final PetGame game;
  final PetQuizMode? mode;
  final String contentId;
  final int contentVersion;
  final String title;
  final String? day;
  final PetRoundStatus status;
  final int? turn;
  final bool canPlay;
  final String? premise;
  final String? chapterId;
  final String? chapterTitle;
  final String? scene;
  final List<PetCard> cards;
  final List<PetRoundMove> moves;
  final PetRoundResult? result;
  final bool canRetryGeneration;
}

final class PetCard {
  PetCard.fromJson(Json json)
    : id = json['id'] as String,
      text = json['text'] as String,
      options = _items(json['options'], PetOption.fromJson);

  final String id;
  final String text;
  final List<PetOption> options;

  String? labelFor(String? id) =>
      options.where((option) => option.id == id).firstOrNull?.label;
}

final class PetOption {
  PetOption.fromJson(Json json)
    : id = json['id'] as String,
      label = (json['label'] ?? json['title']) as String;

  final String id;
  final String label;
}

final class PetAnswer {
  const PetAnswer(
    this.cardId, {
    this.optionId,
    this.guessId,
    this.text,
    this.skipped = false,
  });

  factory PetAnswer.fromJson(Json json) => PetAnswer(
    json['card_id'] as String,
    optionId: json['option_id'] as String?,
    guessId: json['guess_id'] as String?,
    text: json['text'] as String?,
    skipped: json['skipped'] == true,
  );

  final String cardId;
  final String? optionId;
  final String? guessId;
  final String? text;
  final bool skipped;

  Json toJson() => {
    'card_id': cardId,
    if (optionId != null) 'option_id': optionId,
    if (guessId != null) 'guess_id': guessId,
    if (text != null) 'text': text,
    if (skipped) 'skipped': true,
  };
}

final class PetRoundMove {
  PetRoundMove.fromJson(Json json)
    : turn = json['turn'] as int,
      byMe = json['by_me'] == true,
      answers = _items(json['answers'], PetAnswer.fromJson);

  final int turn;
  final bool byMe;
  final List<PetAnswer> answers;
}

final class PetRoundResult {
  PetRoundResult.fromJson(Json json)
    : story = _optional(json['story'], PetStory.fromJson),
      quiz = _optional(json['quiz'], PetQuizResult.fromJson),
      planCard = _optional(json['plan_card'], PlanCard.fromJson),
      outcome = _optional(json['outcome'], PetOutcome.fromJson);

  final PetStory? story;
  final PetQuizResult? quiz;
  final PlanCard? planCard;
  final PetOutcome? outcome;
}

final class PetStory {
  PetStory.fromJson(Json json)
    : title = json['title'] as String,
      text = json['text'] as String;

  final String title;
  final String text;
}

final class PetQuizResult {
  PetQuizResult.fromJson(Json json)
    : compared = json['compared'] as int,
      matches = json['matches'] as int,
      mineCorrect = json['my_correct'] as int? ?? 0,
      partnerCorrect = json['partner_correct'] as int? ?? 0,
      cards = _items(json['cards'], PetComparedCard.fromJson);

  final int compared;
  final int matches;
  final int mineCorrect;
  final int partnerCorrect;
  final List<PetComparedCard> cards;
}

final class PetComparedCard {
  PetComparedCard.fromJson(Json json)
    : id = json['card_id'] as String,
      mine = json['my_option_id'] as String,
      partner = json['partner_option_id'] as String,
      myGuess = json['my_guess_id'] as String?,
      partnerGuess = json['partner_guess_id'] as String?,
      myCorrect = json['my_correct'] as bool?,
      partnerCorrect = json['partner_correct'] as bool?;

  final String id;
  final String mine;
  final String partner;
  final String? myGuess;
  final String? partnerGuess;
  final bool? myCorrect;
  final bool? partnerCorrect;
}

final class PetOutcome {
  PetOutcome.fromJson(Json json)
    : title = json['title'] as String,
      text = json['text'] as String,
      souvenirId = json['souvenir_id'] as String,
      souvenirTitle = json['souvenir_title'] as String;

  final String title;
  final String text;
  final String souvenirId;
  final String souvenirTitle;
}

final class PetAlbumEntry {
  PetAlbumEntry.fromJson(Json json)
    : id = json['id'] as int,
      kind = json['kind'] as String,
      contentId = json['content_id'] as String,
      title = json['title'] as String,
      text = json['text'] as String,
      occurredAt = DateTime.parse(json['occurred_at'] as String),
      roundId = json['round_id'] as int?,
      onShelf = json['on_shelf'] == true;

  final int id;
  final String kind;
  final String contentId;
  final String title;
  final String text;
  final DateTime occurredAt;
  final int? roundId;
  final bool onShelf;

  bool get isSouvenir => kind == 'souvenir';
}

final class PetAlbum {
  PetAlbum.fromJson(Json json)
    : entries = _items(json['entries'], PetAlbumEntry.fromJson),
      nextBefore = json['next_before'] as int?;

  final List<PetAlbumEntry> entries;
  final int? nextBefore;
}

final class PetMission {
  PetMission.fromJson(Json json)
    : game = PetGame.values.byName(json['type'] as String),
      variantId = json['variant_id'] as String,
      day = json['day'] as String,
      turn = json['current_turn'] as int?,
      canPlay = json['can_play'] == true,
      moves = _items(json['turns'], PetMissionMove.fromJson),
      completed = json['completed'] == true,
      starsEarned = json['stars_earned'] as int? ?? 0,
      dinner = _optional(json['dinner'], PetDinner.fromJson),
      lullaby = _optional(json['lullaby'], PetLullaby.fromJson);

  final PetGame game;
  final String variantId;
  final String day;
  final int? turn;
  final bool canPlay;
  final List<PetMissionMove> moves;
  final bool completed;
  final int starsEarned;
  final PetDinner? dinner;
  final PetLullaby? lullaby;
}

final class PetMissionMove {
  PetMissionMove.fromJson(Json json)
    : byMe = json['by_me'] == true,
      answer = json['answer'] as Json;

  final bool byMe;
  final Json answer;
}

final class PetDinner {
  PetDinner.fromJson(Json json)
    : base = _items(json['base_cards'], PetOption.fromJson),
      toppings = _items(json['topping_cards'], PetOption.fromJson),
      recipes = _items(json['recipes'], PetRecipe.fromJson),
      toppingHint = json['topping_hint'] as String?,
      compose = _optional(json['compose'], PetDinnerCompose.fromJson);

  final List<PetOption> base;
  final List<PetOption> toppings;
  final List<PetRecipe> recipes;
  final String? toppingHint;
  final PetDinnerCompose? compose;
}

final class PetDinnerCompose {
  PetDinnerCompose.fromJson(Json json)
    : bases = _items(json['bases'], PetOption.fromJson),
      ingredients = _items(json['ingredients'], PetOption.fromJson),
      plateOptions = _items(
        json['plate_options'],
        (plate) => (
          baseId: plate['base_id'] as String,
          ingredientIds: (plate['ingredient_ids'] as List).cast<String>(),
        ),
      ),
      plate = _optional(json['plate'], PetDinnerAssembly.fromJson),
      methods = _items(json['methods'], PetOption.fromJson),
      additions = _items(json['additions'], PetOption.fromJson),
      finishes = _items(
        json['finish_options'],
        (finish) => (
          methodId: finish['method_id'] as String,
          additionId: finish['addition_id'] as String,
        ),
      ),
      wish = (json['wish'] as Json?)?['text'] as String?,
      result = _optional(json['result'], PetDinnerDish.fromJson);

  final List<PetOption> bases;
  final List<PetOption> ingredients;
  final List<({String baseId, List<String> ingredientIds})> plateOptions;
  final PetDinnerAssembly? plate;
  final List<PetOption> methods;
  final List<PetOption> additions;
  final List<({String methodId, String additionId})> finishes;
  final String? wish;
  final PetDinnerDish? result;
}

final class PetDinnerAssembly {
  PetDinnerAssembly.fromJson(Json json)
    : base = PetOption.fromJson(json['base'] as Json),
      ingredients = _items(json['ingredients'], PetOption.fromJson);

  final PetOption base;
  final List<PetOption> ingredients;
}

final class PetDinnerDish {
  PetDinnerDish.fromJson(Json json)
    : id = json['id'] as String?,
      title = json['title'] as String,
      presentation = json['presentation'] as String,
      reaction = json['reaction'] as String,
      wishMet = json['wish_met'] as bool?;

  final String? id;
  final String title;
  final String presentation;
  final String reaction;
  final bool? wishMet;
}

final class PetRecipe {
  PetRecipe.fromJson(Json json)
    : id = json['id'] as String,
      title = json['title'] as String,
      hint = json['base_hint'] as String;

  final String id;
  final String title;
  final String hint;
}

final class PetLullaby {
  PetLullaby.fromJson(Json json)
    : bells = _items(json['bells'], PetOption.fromJson),
      length = json['sequence_length'] as int,
      distinct = json['min_distinct_bells'] as int;

  final List<PetOption> bells;
  final int length;
  final int distinct;
}
