import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'fml_service.dart';
import 'models.dart';
import 'ui.dart';

typedef _Overview = ({Profile me, Profile? partner, List<ImportantDate> dates});

class HomePage extends StatelessWidget {
  const HomePage({
    super.key,
    required this.service,
    required this.openDates,
    required this.openCompliments,
    required this.openPlans,
    required this.openProfile,
  });

  final FmlService service;
  final VoidCallback openDates;
  final VoidCallback openCompliments;
  final VoidCallback openPlans;
  final VoidCallback openProfile;

  Future<_Overview> _load() async {
    final (me, dates) = await (service.me(), service.dates()).wait;
    return (
      me: me,
      partner: me.isPaired ? await service.partner() : null,
      dates: dates,
    );
  }

  @override
  Widget build(BuildContext context) => DataPage<_Overview>(
    load: _load,
    buildContent: (context, data, _) {
      final now = DateTime.now();
      final upcoming = upcomingDates(data.dates, now).firstOrNull;
      final partner = data.partner;
      return [
        const SizedBox(height: 14),
        Text(
          'Привет, ${data.me.username}!',
          style: titleStyle(36),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 7),
        Text(
          dayLabel(now),
          style: const TextStyle(color: Palette.muted, fontSize: 15),
        ),
        const SizedBox(height: 23),
        _DateHero(item: upcoming, now: now, onTap: openDates),
        const SizedBox(height: 22),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _Shortcut(
                  icon: Icons.favorite_border_rounded,
                  title: 'Тёплые слова',
                  description: 'Комплименты',
                  onTap: openCompliments,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _Shortcut(
                  icon: Icons.auto_awesome_outlined,
                  title: 'Время вместе',
                  description: 'Планы на двоих',
                  tint: Palette.sand,
                  background: Palette.paleSand,
                  onTap: openPlans,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 17),
        Surface(
          onTap: openProfile,
          child: Row(
            children: [
              if (partner == null)
                const TileIcon(
                  Icons.people_outline_rounded,
                  color: Palette.sand,
                )
              else
                PairAvatars(data.me.username, partner.username),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      partner == null ? 'Подключить пару' : 'Ваша пара',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      partner == null
                          ? 'Пригласите партнёра по имени в FMLBot'
                          : '${data.me.username} и ${partner.username}',
                      style: mutedText,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: Palette.muted),
            ],
          ),
        ),
      ];
    },
  );
}

class _Shortcut extends StatelessWidget {
  const _Shortcut({
    required this.icon,
    required this.title,
    required this.description,
    required this.onTap,
    this.tint = Palette.rose,
    this.background = Palette.paleRose,
  });

  final IconData icon;
  final String title;
  final String description;
  final VoidCallback onTap;
  final Color tint;
  final Color background;

  @override
  Widget build(BuildContext context) => Surface(
    onTap: onTap,
    color: background,
    padding: const EdgeInsets.all(14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            TileIcon(icon, color: tint),
            const Spacer(),
            const Icon(
              Icons.arrow_outward_rounded,
              size: 18,
              color: Palette.muted,
            ),
          ],
        ),
        const SizedBox(height: 13),
        Text(
          title,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 3),
        Text(description, style: mutedText.copyWith(fontSize: 13)),
      ],
    ),
  );
}

class _DateHero extends StatelessWidget {
  const _DateHero({required this.item, required this.now, required this.onTap});

  final ({ImportantDate item, DateTime next})? item;
  final DateTime now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final next = item;
    final days = next == null ? 0 : calendarDaysBetween(now, next.next);
    return Material(
      color: Palette.berry,
      borderRadius: BorderRadius.circular(26),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF472236), Color(0xFF7A3E57), Color(0xFFA45E70)],
          ),
        ),
        child: InkWell(
          onTap: onTap,
          child: Stack(
            children: [
              const Positioned.fill(child: CustomPaint(painter: _HeartArt())),
              Padding(
                padding: const EdgeInsets.all(21),
                child: LayoutBuilder(
                  builder: (context, constraints) => SizedBox(
                    width: constraints.maxWidth * 0.73,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          next == null ? 'ВАШ КАЛЕНДАРЬ' : 'БЛИЖАЙШАЯ ДАТА',
                          style: const TextStyle(
                            color: Color(0xFFFFD7CA),
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.6,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          next?.item.title ?? 'Важные даты',
                          style: titleStyle(29, color: Palette.white),
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 11),
                        if (next == null)
                          const Text(
                            'Сохраните день, который хотите отмечать.',
                            style: TextStyle(
                              color: Color(0xFFFFE7DB),
                              height: 1.35,
                            ),
                          )
                        else
                          Wrap(
                            spacing: 9,
                            runSpacing: 5,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                dayLabel(next.next),
                                style: const TextStyle(
                                  color: Color(0xFFFFE7DB),
                                  height: 1.35,
                                ),
                              ),
                              DecoratedBox(
                                decoration: BoxDecoration(
                                  color: const Color(0x29FFE3D1),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 4,
                                  ),
                                  child: Text(
                                    days == 0
                                        ? 'Сегодня'
                                        : 'Через ${daysLabel(days)}',
                                    style: const TextStyle(
                                      color: Palette.white,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        const SizedBox(height: 22),
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                'К календарю',
                                style: const TextStyle(
                                  color: Palette.white,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const SizedBox(width: 7),
                            const Icon(
                              Icons.arrow_forward_rounded,
                              size: 17,
                              color: Palette.white,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeartArt extends CustomPainter {
  const _HeartArt();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        (Offset.zero & size).deflate(6),
        const Radius.circular(20),
      ),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8
        ..color = const Color(0x26FFE7DB),
    );
    canvas.save();
    canvas.translate(size.width * 0.83, size.height * 0.53);
    final scale = math.min(size.width / 360, 1.38);
    canvas.scale(scale);
    final glow = Paint()
      ..shader = const RadialGradient(
        colors: [Color(0x60FFB5B0), Color(0x00FFB5B0)],
      ).createShader(const Rect.fromLTRB(-104, -104, 104, 104));
    canvas.drawCircle(Offset.zero, 104, glow);

    Path heart(double shift) => Path()
      ..moveTo(shift, 49)
      ..cubicTo(shift - 16, 35, shift - 56, 4, shift - 52, -19)
      ..cubicTo(shift - 49, -44, shift - 19, -49, shift, -26)
      ..cubicTo(shift + 19, -49, shift + 49, -44, shift + 52, -19)
      ..cubicTo(shift + 56, 4, shift + 16, 35, shift, 49)
      ..close();

    canvas.save();
    canvas.rotate(-0.2);
    canvas.drawPath(
      heart(5),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0x8BFFC0A4), Color(0x23FFD0DC)],
        ).createShader(const Rect.fromLTWH(-51, -45, 105, 98)),
    );
    canvas.drawPath(
      heart(-7),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.25
        ..color = const Color(0xB2FFD3BA),
    );
    canvas.drawPath(
      heart(11),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8
        ..color = const Color(0x90FFF2E8),
    );
    canvas.restore();

    final orbit = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.65
      ..color = const Color(0x50FFDDCD);
    canvas.save();
    canvas.rotate(-0.58);
    canvas.drawOval(const Rect.fromLTWH(-95, -35, 189, 71), orbit);
    canvas.drawOval(const Rect.fromLTWH(-93, -28, 192, 64), orbit);
    canvas.restore();
    final light = Paint()
      ..strokeWidth = 1.1
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xCFFFDCC8);
    for (final (x, y, radius) in [
      (24.0, -66.0, 5.0),
      (-45.0, 52.0, 4.0),
      (51.0, 39.0, 3.0),
    ]) {
      canvas.drawLine(Offset(x - radius, y), Offset(x + radius, y), light);
      canvas.drawLine(Offset(x, y - radius), Offset(x, y + radius), light);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_HeartArt oldDelegate) => false;
}
