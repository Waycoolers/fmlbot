import 'package:flutter/material.dart';

import 'fml_service.dart';
import 'models.dart';
import 'ui.dart';

typedef _Overview = ({Profile me, Profile? partner, List<ImportantDate> dates});

class CouplePage extends StatelessWidget {
  const CouplePage({
    super.key,
    required this.service,
    required this.openProfile,
    required this.openDates,
    required this.openCompliments,
    required this.openPlans,
  });

  final FmlService service;
  final VoidCallback openProfile;
  final VoidCallback openDates;
  final VoidCallback openCompliments;
  final VoidCallback openPlans;

  Future<_Overview> _load() async {
    final (me, dates) = await (service.me(), service.dates()).wait;
    return (
      me: me,
      partner: me.isPaired ? await service.partner() : null,
      dates: dates,
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Для пары')),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: DataPage<_Overview>(
          load: _load,
          buildContent: (context, data, _) {
            final next = upcomingDates(data.dates, DateTime.now()).firstOrNull;
            return [
              Surface(
                color: Palette.paleRose,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final profile in [data.me, ?data.partner])
                          Expanded(
                            child: Column(
                              children: [
                                AccountAvatar(
                                  profile,
                                  service: service,
                                  size: 64,
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  profile.username,
                                  textAlign: TextAlign.center,
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: openProfile,
                      icon: const Icon(Icons.people_outline_rounded),
                      label: Text(
                        data.partner == null
                            ? 'Подключить пару'
                            : 'Профиль пары',
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              _SectionLink(
                icon: Icons.favorite_border_rounded,
                title: 'Комплименты',
                subtitle: 'Тёплые слова',
                open: openCompliments,
              ),
              const SizedBox(height: 8),
              _SectionLink(
                icon: Icons.calendar_month_outlined,
                title: 'Даты',
                subtitle: next?.item.title ?? 'Важные даты',
                open: openDates,
              ),
              const SizedBox(height: 8),
              _SectionLink(
                icon: Icons.auto_awesome_outlined,
                title: 'Планы',
                subtitle: 'Время вместе',
                open: openPlans,
              ),
            ];
          },
        ),
      ),
    ),
  );
}

class _SectionLink extends StatelessWidget {
  const _SectionLink({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.open,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback open;

  @override
  Widget build(BuildContext context) => Surface(
    padding: EdgeInsets.zero,
    child: ListTile(
      leading: TileIcon(icon),
      title: Text(title, style: titleStyle(20)),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: open,
    ),
  );
}
