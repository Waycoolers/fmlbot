import 'fml_service.dart';
import 'models.dart';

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

  @override
  Future<Profile> me() async => Profile(
    id: 1,
    username: _username,
    partnerId: _partnerName == null ? 0 : 2,
    pairVersion: _pairVersion,
  );

  @override
  Future<Profile?> partner() async {
    final name = _partnerName;
    return name == null ? null : Profile(id: 2, username: name, partnerId: 1);
  }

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
}
