import 'dart:typed_data';

import 'fml_service.dart';
import 'models.dart';
import 'pet_demo.dart';
import 'pet_catalog.dart';
import 'pet_models.dart';

final class DemoService implements FmlService {
  DemoService() {
    final now = DateTime.now();
    final anniversary = now.add(const Duration(days: 8));
    _dates = [
      ImportantDate(
        id: 1,
        ownerId: 1,
        title: 'День первой встречи',
        date: DateTime(
          anniversary.year - 1,
          anniversary.month,
          anniversary.day,
        ),
        shared: true,
        notifyBefore: 3,
      ),
      ImportantDate(
        id: 2,
        ownerId: 1,
        title: 'Наша первая поездка',
        date: DateTime(now.year - 1, 6, 18),
        shared: true,
      ),
    ];
    _plans = [
      CouplePlan(
        id: 3,
        proposedBy: 2,
        revision: 1,
        status: PlanStatus.pending,
        startsAt: DateTime(now.year, now.month, now.day + 2, 19),
        card: _options.first,
      ),
    ];
  }

  static const _options = [
    PlanCard(
      title: 'Пикник с термосом',
      duration: 90,
      cost: 'До 500 ₽',
      preparation: 'Заварите любимый чай и возьмите плед.',
      steps: [
        'Выберите парк и захватите десерт на двоих.',
        'После чая пройдитесь новым маршрутом.',
      ],
      backup: 'Устройте пикник дома, если за окном дождь.',
    ),
    PlanCard(
      title: 'Кино на кухне',
      duration: 120,
      cost: 'До 800 ₽',
      preparation: 'Выберите фильм и продукты для домашней пиццы.',
      steps: [
        'Сделайте по половине пиццы с любимыми начинками.',
        'Устройтесь поудобнее и включите фильм.',
      ],
      backup:
          'Если фильм выбирать долго, включите первую серию нового сериала.',
    ),
  ];

  String _username = 'Саша';
  String? _partnerName = 'Женя';
  int _pairVersion = 1;
  late final _petRoom = DemoPetRoom(players: _players);
  Avatar _avatar = const Avatar.initials();
  Uint8List? _avatarBytes;
  int _avatarRevision = 0;
  int _lastId = 10;
  late final List<ImportantDate> _dates;
  late final List<CouplePlan> _plans;
  final _draftIds = <String>{};
  final _outgoing = <Compliment>[
    const Compliment(
      id: 7,
      text: 'Люблю, когда ты увлечённо что-то рассказываешь.',
    ),
    const Compliment(
      id: 8,
      text: 'С тобой любая прогулка — приключение.',
      sent: true,
    ),
  ];
  final _received = <Compliment>[
    const Compliment(
      id: 9,
      text: 'Рядом с тобой даже самые обычные дни становятся уютнее.',
      sent: true,
    ),
  ];
  final _toReceive = <String>[
    'Мне нравится, как мы можем смеяться над одной шуткой весь вечер.',
    'Твои сообщения делают мой день теплее.',
  ];

  Profile get _me => Profile(
    id: 1,
    username: _username,
    partnerId: _partnerName == null ? 0 : 2,
    pairVersion: _pairVersion,
    avatar: _avatar,
  );

  Profile? get _partner => switch (_partnerName) {
    final String name => Profile(id: 2, username: name, partnerId: 1),
    _ => null,
  };

  ({Profile me, Profile partner})? _players() => switch (_partner) {
    final Profile partner => (me: _me, partner: partner),
    _ => null,
  };

  @override
  Future<Profile> me() async => _me;

  @override
  Future<Profile?> partner() async => _partner;

  @override
  Future<Profile> chooseAvatar(AvatarPreset? preset) async {
    _avatarBytes = null;
    _avatar = preset == null ? const Avatar.initials() : Avatar.ready(preset);
    return _me;
  }

  @override
  Future<Profile> uploadAvatar(Uint8List bytes, String contentType) async {
    _avatarBytes = bytes;
    _avatar = Avatar.upload('/demo/avatar/${++_avatarRevision}');
    return _me;
  }

  @override
  Future<Uint8List?> avatarImage(String url) async =>
      url == _avatar.url ? _avatarBytes : null;

  @override
  Future<List<PartnerRequest>> partnerRequests() async =>
      _partnerName == null && !_declinedInvite
      ? [const PartnerRequest(id: 1, username: 'Женя')]
      : [];

  @override
  Future<void> invite(String username) async {
    if (_partnerName != null) throw const AppError('У вас уже есть партнёр.');
    if (username.toLowerCase() == _username.toLowerCase()) {
      throw const AppError('Приглашение себе отправить нельзя.');
    }
  }

  bool _declinedInvite = false;

  @override
  Future<void> answerInvite(int id, {required bool accept}) async {
    if (accept) {
      _partnerName = 'Женя';
      _pairVersion++;
    } else {
      _declinedInvite = true;
    }
  }

  @override
  Future<void> unpair() async {
    _partnerName = null;
    _pairVersion++;
    _petRoom.state(null);
    _declinedInvite = false;
    _received.clear();
    _plans.clear();
    final ownedDates = _dates
        .where((item) => item.ownerId == 1)
        .map(
          (item) => ImportantDate(
            id: item.id,
            ownerId: item.ownerId,
            title: item.title,
            date: item.date,
            active: item.active,
            notifyBefore: item.notifyBefore,
          ),
        )
        .toList();
    _dates
      ..clear()
      ..addAll(ownedDates);
  }

  @override
  Future<void> rename(String username) async => _username = username;

  @override
  Future<void> changePassword(String current, String next) async {
    throw const AppError('Смена пароля доступна после входа.');
  }

  @override
  Future<String> telegramLink() async {
    throw const AppError('Привязка Telegram доступна после входа.');
  }

  @override
  Future<List<Compliment>> compliments({required bool received}) async =>
      List.of(received ? _received : _outgoing);

  @override
  Future<void> addCompliment(String text) async {
    _outgoing.add(Compliment(id: ++_lastId, text: text));
  }

  @override
  Future<void> deleteCompliment(int id) async {
    _outgoing.removeWhere((item) => item.id == id);
  }

  @override
  Future<String> receiveCompliment() async {
    if (_partnerName == null) throw const AppError('Сначала подключите пару.');
    if (_toReceive.isEmpty) {
      throw const AppError('Пока нет новых комплиментов.');
    }
    final text = _toReceive.removeAt(0);
    _received.add(Compliment(id: ++_lastId, text: text, sent: true));
    return text;
  }

  @override
  Future<List<ImportantDate>> dates() async => List.of(_dates);

  @override
  Future<void> addDate(DateDraft draft, Profile profile) async {
    _dates.add(
      ImportantDate(
        id: ++_lastId,
        ownerId: 1,
        title: draft.title,
        date: draft.date,
        shared: draft.shared,
        notifyBefore: draft.notifyBefore,
      ),
    );
  }

  @override
  Future<void> editDate(int id, DateDraft draft) async {
    final index = _dates.indexWhere((item) => item.id == id);
    final old = _dates[index];
    _dates[index] = ImportantDate(
      id: id,
      ownerId: old.ownerId,
      title: draft.title,
      date: draft.date,
      shared: old.shared,
      active: draft.active,
      notifyBefore: draft.notifyBefore,
    );
  }

  @override
  Future<void> shareDate(int id, bool shared, Profile profile) async {
    final index = _dates.indexWhere((item) => item.id == id);
    final old = _dates[index];
    _dates[index] = ImportantDate(
      id: id,
      ownerId: old.ownerId,
      title: old.title,
      date: old.date,
      shared: shared,
      active: old.active,
      notifyBefore: old.notifyBefore,
    );
  }

  @override
  Future<void> deleteDate(int id) async {
    _dates.removeWhere((item) => item.id == id);
  }

  @override
  Future<List<CouplePlan>> plans() async => _plans.where((item) {
    return item.status == PlanStatus.pending ||
        item.status == PlanStatus.confirmed;
  }).toList()..sort((left, right) => left.startsAt.compareTo(right.startsAt));

  @override
  Future<CouplePlan> plan(int id) async =>
      _plans.firstWhere((item) => item.id == id);

  @override
  Future<List<PlanCard>> planOptions(Profile profile, String brief) async =>
      _options;

  @override
  Future<void> proposePlan(
    Profile profile,
    PlanCard card,
    DateTime startsAt,
    String draftId,
  ) async {
    if (!_draftIds.add(draftId)) return;
    _plans.add(
      CouplePlan(
        id: ++_lastId,
        proposedBy: 1,
        revision: 1,
        status: PlanStatus.pending,
        startsAt: startsAt,
        card: card,
      ),
    );
  }

  @override
  Future<void> changePlan(
    CouplePlan plan,
    PlanAction action, {
    DateTime? startsAt,
  }) async {
    final index = _plans.indexWhere((item) => item.id == plan.id);
    final status = switch (action) {
      PlanAction.accept => PlanStatus.confirmed,
      PlanAction.decline => PlanStatus.declined,
      PlanAction.reschedule => PlanStatus.pending,
      PlanAction.cancel => PlanStatus.cancelled,
    };
    _plans[index] = CouplePlan(
      id: plan.id,
      proposedBy: action == PlanAction.reschedule ? 1 : plan.proposedBy,
      revision: plan.revision + 1,
      status: status,
      startsAt: startsAt ?? plan.startsAt,
      card: plan.card,
    );
  }

  PetPair? get _petPair => _partnerName == null
      ? null
      : PetPair(partnerId: 2, version: _pairVersion);

  @override
  Future<PetState> petState() async {
    _petRoom.catalog ??= await loadPetDemoCatalog();
    return _petRoom.state(_petPair);
  }

  @override
  Future<PetState> createPet(PetPair pair) async =>
      _petRoom.create(_petPair, pair);

  @override
  Future<PetState> warmPet(PetPair pair, int id) async =>
      _petRoom.warm(_petPair, pair, id);

  @override
  Future<PetState> seePetHatch(PetPair pair, int id) async =>
      _petRoom.seeHatch(_petPair, pair, id);

  @override
  Future<PetState> careForPet(
    PetPair pair,
    int id,
    PetCareAction action,
    String day,
  ) async => _petRoom.care(_petPair, pair, id, action, day);

  @override
  Future<PetState> buyPetItem(PetPair pair, int id, PetItemKind item) async =>
      _petRoom.buy(_petPair, pair, id, item);

  @override
  Future<PetState> renamePet(PetPair pair, int id, String name) async =>
      _petRoom.rename(_petPair, pair, id, name);

  @override
  Future<PetState> strokePet(PetPair pair, int id, String day) async =>
      _petRoom.stroke(_petPair, pair, id, day);

  @override
  Future<PetState> restPet(PetPair pair, int id) async =>
      _petRoom.rest(_petPair, pair, id);

  @override
  Future<PetState> playPetMission(
    PetPair pair,
    int id,
    PetMission mission,
    Json answer,
  ) async => _petRoom.mission(_petPair, pair, id, mission, answer);

  @override
  Future<PetState> startPetRound(PetPair pair, int id, PetOffer offer) async =>
      _petRoom.startRound(_petPair, pair, id, offer);

  @override
  Future<PetRound> petRound(int id, int roundId) async =>
      _petRoom.round(_petPair, id, roundId);

  @override
  Future<PetState> playPetRound(
    PetPair pair,
    int id,
    PetRound round,
    List<PetAnswer> answers,
  ) async => _petRoom.playRound(_petPair, pair, id, round, answers);

  @override
  Future<PetState> retryPetStory(PetPair pair, int id, int roundId) async =>
      _petRoom.retryStory(_petPair, pair, id, roundId);

  @override
  Future<PetAlbum> petAlbum(int id, {int? before}) async =>
      _petRoom.album(_petPair, id, before);

  @override
  Future<PetState> setPetShelf(
    PetPair pair,
    int id,
    int entryId,
    bool onShelf,
  ) async => _petRoom.shelf(_petPair, pair, id, entryId, onShelf);

  Future<PetState> demoNextPetDay(PetState expected) async =>
      _petRoom.nextDay(_petPair, expected.pair!, expected.pet!.id);

  Future<PetState> demoPetMission(
    PetState expected,
    PetMission mission,
  ) async => _petRoom.mission(
    _petPair,
    expected.pair!,
    expected.pet!.id,
    mission,
    null,
    partner: true,
  );

  Future<PetState> demoPetRound(PetState expected, PetRound round) async =>
      _petRoom.playRound(
        _petPair,
        expected.pair!,
        expected.pet!.id,
        round,
        null,
        partner: true,
      );

  Future<PetState> demoPartnerPetMove(PetState expected) async {
    final pair = expected.pair!;
    final pet = expected.pet!;
    if (expected.stage == PetStage.egg) {
      return _petRoom.warm(_petPair, pair, pet.id, asPartner: true);
    }
    if (pet.home case final PetHome home) {
      return _petRoom.stroke(_petPair, pair, pet.id, home.day, partner: true);
    }
    final care = pet.care!;
    final action = PetCareAction.values
        .where((action) => !care.partnerActions.contains(action))
        .firstOrNull;
    return action == null
        ? _petRoom.state(_petPair)
        : _petRoom.care(
            _petPair,
            pair,
            pet.id,
            action,
            care.day,
            asPartner: true,
          );
  }
}
