typedef Json = Map<String, dynamic>;

final class Profile {
  const Profile({
    required this.id,
    required this.username,
    this.partnerId = 0,
    this.pairVersion = 0,
    this.avatar = const Avatar.initials(),
  });

  factory Profile.fromJson(Json json) => Profile(
    id: json['user_id'] as int,
    username: json['username'] as String,
    partnerId: json['partner_id'] as int? ?? 0,
    pairVersion: json['pair_version'] as int? ?? 0,
    avatar: Avatar.fromJson(json['avatar'] as Json?),
  );

  final int id;
  final String username;
  final int partnerId;
  final int pairVersion;
  final Avatar avatar;

  bool get isPaired => partnerId > 0;
  Json get pair => {'partner_id': partnerId, 'version': pairVersion};

  Profile withAvatar(Avatar avatar) => Profile(
    id: id,
    username: username,
    partnerId: partnerId,
    pairVersion: pairVersion,
    avatar: avatar,
  );
}

enum AvatarPreset {
  fox('Лиса'),
  owl('Сова'),
  cat('Кот'),
  bear('Медведь'),
  rabbit('Заяц'),
  raccoon('Енот');

  const AvatarPreset(this.title);
  final String title;
  String get asset => 'assets/avatars/fml_v1/$name.webp';
}

final class Avatar {
  const Avatar.initials() : preset = null, url = null;
  const Avatar.ready(this.preset) : url = null;
  const Avatar.upload(this.url) : preset = null;

  factory Avatar.fromJson(Json? json) => switch (json?['kind']) {
    'preset' => Avatar.ready(
      AvatarPreset.values
          .where((preset) => preset.name == json?['preset_id'])
          .firstOrNull,
    ),
    'upload' => Avatar.upload(json?['url'] as String?),
    _ => const Avatar.initials(),
  };

  final AvatarPreset? preset;
  final String? url;

  bool get hasImage => preset != null || url != null;
}

final class PartnerRequest {
  const PartnerRequest({required this.id, required this.username});

  factory PartnerRequest.fromJson(Json json) => PartnerRequest(
    id: json['id'] as int,
    username: json['from_username'] as String,
  );

  final int id;
  final String username;
}

final class Compliment {
  const Compliment({required this.id, required this.text, this.sent = false});

  factory Compliment.fromJson(Json json) => Compliment(
    id: json['id'] as int,
    text: json['text'] as String,
    sent: json['is_sent'] as bool,
  );

  final int id;
  final String text;
  final bool sent;
}

final class ImportantDate {
  const ImportantDate({
    required this.id,
    required this.ownerId,
    required this.title,
    required this.date,
    this.shared = false,
    this.active = true,
    this.notifyBefore = 0,
  });

  factory ImportantDate.fromJson(Json json) => ImportantDate(
    id: json['id'] as int,
    ownerId: _nullableId(json['user_id']) ?? 0,
    title: json['title'] as String,
    date: DateTime.parse((json['date'] as String).substring(0, 10)),
    shared: _nullableId(json['partner_id']) != null,
    active: json['is_active'] as bool,
    notifyBefore: json['notify_before_days'] as int,
  );

  final int id;
  final int ownerId;
  final String title;
  final DateTime date;
  final bool shared;
  final bool active;
  final int notifyBefore;

  static int? _nullableId(Object? value) {
    if (value is Map && value['Valid'] == true) {
      return value['Int64'] as int;
    }
    return value is int && value > 0 ? value : null;
  }
}

final class DateDraft {
  const DateDraft({
    required this.title,
    required this.date,
    required this.notifyBefore,
    this.shared = false,
    this.active = true,
  });

  final String title;
  final DateTime date;
  final int notifyBefore;
  final bool shared;
  final bool active;

  Json toJson() => {
    'title': title,
    'date': DateTime.utc(date.year, date.month, date.day).toIso8601String(),
    'notify_before_days': notifyBefore,
    'is_active': active,
    'is_shared': shared,
  };
}

final class PlanCard {
  const PlanCard({
    required this.title,
    required this.duration,
    required this.cost,
    required this.preparation,
    required this.steps,
    required this.backup,
  });

  factory PlanCard.fromJson(Json json) => PlanCard(
    title: json['title'] as String,
    duration: json['duration_minutes'] as int,
    cost: json['estimated_cost'] as String,
    preparation: json['preparation'] as String,
    steps: (json['steps'] as List).cast<String>(),
    backup: json['backup'] as String,
  );

  final String title;
  final int duration;
  final String cost;
  final String preparation;
  final List<String> steps;
  final String backup;

  Json toJson() => {
    'title': title,
    'duration_minutes': duration,
    'estimated_cost': cost,
    'preparation': preparation,
    'steps': steps,
    'backup': backup,
  };
}

enum PlanStatus {
  pending('Ждёт ответа'),
  confirmed('Подтверждён'),
  declined('Отклонён'),
  cancelled('Отменён');

  const PlanStatus(this.label);
  final String label;
}

enum PlanAction { accept, decline, reschedule, cancel }

final class CouplePlan {
  const CouplePlan({
    required this.id,
    required this.proposedBy,
    required this.revision,
    required this.status,
    required this.startsAt,
    required this.card,
  });

  factory CouplePlan.fromJson(Json json) => CouplePlan(
    id: json['id'] as int,
    proposedBy: json['proposed_by'] as int,
    revision: json['revision'] as int,
    status: PlanStatus.values.byName(json['status'] as String),
    startsAt: DateTime.parse(json['starts_at'] as String).toLocal(),
    card: PlanCard.fromJson(json['card'] as Json),
  );

  final int id;
  final int proposedBy;
  final int revision;
  final PlanStatus status;
  final DateTime startsAt;
  final PlanCard card;

  bool awaits(int viewerId) =>
      status == PlanStatus.pending && proposedBy != viewerId;

  bool canCancel(int viewerId) =>
      status == PlanStatus.confirmed ||
      (status == PlanStatus.pending && proposedBy == viewerId);
}
