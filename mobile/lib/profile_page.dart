import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'avatar_editor_page.dart';
import 'fml_service.dart';
import 'models.dart';
import 'ui.dart';

typedef _Account = ({
  Profile me,
  Profile? partner,
  List<PartnerRequest> requests,
});

class ProfilePage extends StatefulWidget {
  const ProfilePage({
    super.key,
    required this.service,
    required this.demo,
    required this.signOut,
  });

  final FmlService service;
  final bool demo;
  final Future<void> Function() signOut;

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  bool _busy = false;
  Avatar? _updatedAvatar;

  Future<_Account> _load() async {
    final (me, requests) = await (
      widget.service.me(),
      widget.service.partnerRequests(),
    ).wait;
    final partner = me.isPaired ? await widget.service.partner() : null;
    _updatedAvatar = null;
    return (me: me, partner: partner, requests: requests);
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (error) {
      if (mounted) notify(context, errorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _invite() async {
    final sent = await editText(
      context,
      title: 'Пригласить партнёра',
      label: 'Имя партнёра в FMLBot',
      action: 'Отправить приглашение',
      submit: widget.service.invite,
    );
    if (sent && mounted) notify(context, 'Приглашение отправлено.');
  }

  Future<void> _unlink(Future<void> Function() reload) async {
    final accepted = await confirm(
      context,
      'Разъединить пару?',
      'Совместные планы пропадут из списка. Каждый сохранит свои даты как личные.',
      'Разъединить',
    );
    if (!mounted || !accepted) return;
    await _run(() async {
      await widget.service.unpair();
      await reload();
    });
  }

  Future<void> _telegram() async {
    final command = await widget.service.telegramLink();
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Привязать Telegram'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Отправьте эту команду боту FMLBot в Telegram. Код действует 10 минут.',
            ),
            const SizedBox(height: 12),
            SelectableText(command),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Закрыть'),
          ),
          FilledButton(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: command));
              if (context.mounted) {
                Navigator.pop(context);
                if (mounted) notify(this.context, 'Команда скопирована.');
              }
            },
            child: const Text('Скопировать'),
          ),
        ],
      ),
    );
  }

  Future<void> _password() async {
    var current = '';
    var next = '';
    final saved = await openEditor(
      context,
      FormPage(
        title: 'Изменить пароль',
        action: 'Обновить пароль',
        submit: () => widget.service.changePassword(current, next),
        children: [
          TextFormField(
            obscureText: true,
            enableSuggestions: false,
            autocorrect: false,
            decoration: const InputDecoration(labelText: 'Текущий пароль'),
            validator: requiredText,
            onSaved: (value) => current = value!,
          ),
          const SizedBox(height: 12),
          TextFormField(
            obscureText: true,
            enableSuggestions: false,
            autocorrect: false,
            decoration: const InputDecoration(labelText: 'Новый пароль'),
            validator: validatePassword,
            onSaved: (value) => next = value!,
          ),
        ],
      ),
    );
    if (saved && mounted) {
      notify(context, 'Пароль обновлён. Войдите с новым паролем.');
      await widget.signOut();
    }
  }

  Future<void> _editAvatar(Profile me) async {
    final updated = await Navigator.of(context).push<Profile>(
      MaterialPageRoute(
        builder: (_) => AvatarEditorPage(profile: me, service: widget.service),
      ),
    );
    if (mounted && updated != null) {
      setState(() => _updatedAvatar = updated.avatar);
      if (me.avatar.hasImage && !updated.avatar.hasImage) {
        notify(context, 'Аватарка удалена');
      }
    }
  }

  @override
  Widget build(BuildContext context) => DataPage<_Account>(
    load: _load,
    header: const PageTitle('Профиль'),
    footer: Padding(
      padding: const EdgeInsets.only(top: 18),
      child: OutlinedButton.icon(
        onPressed: _busy ? null : () => _run(widget.signOut),
        icon: const Icon(Icons.logout_rounded),
        label: Text(widget.demo ? 'Выйти из деморежима' : 'Выйти из аккаунта'),
      ),
    ),
    buildContent: (context, data, reload) {
      final partner = data.partner;
      final me = data.me.withAvatar(_updatedAvatar ?? data.me.avatar);
      return [
        Surface(
          color: Palette.sand,
          child: Row(
            children: [
              AccountAvatar(me, service: widget.service, size: 64),
              const SizedBox(width: 15),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      data.me.username,
                      style: titleStyle(25),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      widget.demo ? 'Демопрофиль' : 'Аккаунт FMLBot',
                      style: mutedText,
                    ),
                    TextButton(
                      onPressed: _busy ? null : () => _editAvatar(me),
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.zero,
                        alignment: Alignment.centerLeft,
                      ),
                      child: const Text('Сменить аватар'),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Изменить имя',
                onPressed: _busy
                    ? null
                    : () async {
                        final saved = await editText(
                          context,
                          title: 'Изменить имя',
                          label: 'Имя в FMLBot',
                          initial: data.me.username,
                          action: 'Сохранить имя',
                          submit: widget.service.rename,
                        );
                        if (saved) await reload();
                      },
                icon: const Icon(Icons.edit_outlined),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        Text('Пара', style: titleStyle(25)),
        const SizedBox(height: 10),
        if (partner == null)
          EmptyState(
            Icons.people_outline_rounded,
            'Подключите партнёра',
            'После принятия приглашения у вас появятся общие даты, комплименты и планы.',
            action: FilledButton(
              onPressed: _busy ? null : _invite,
              child: const Text('Пригласить по имени'),
            ),
          )
        else
          Surface(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    AccountAvatar(partner, service: widget.service, size: 64),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        partner.username,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: _busy ? null : () => _unlink(reload),
                  child: const Text('Разъединить пару'),
                ),
              ],
            ),
          ),
        if (data.requests.isNotEmpty) ...[
          const SizedBox(height: 17),
          Text('Входящие приглашения', style: titleStyle(23)),
          const SizedBox(height: 10),
          for (final request in data.requests)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Surface(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      request.username,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        FilledButton(
                          onPressed: _busy
                              ? null
                              : () => _run(() async {
                                  await widget.service.answerInvite(
                                    request.id,
                                    accept: true,
                                  );
                                  await reload();
                                }),
                          child: const Text('Принять'),
                        ),
                        OutlinedButton(
                          onPressed: _busy
                              ? null
                              : () => _run(() async {
                                  await widget.service.answerInvite(
                                    request.id,
                                    accept: false,
                                  );
                                  await reload();
                                }),
                          child: const Text('Отклонить'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
        ],
        if (!widget.demo) ...[
          const SizedBox(height: 24),
          Surface(
            padding: const EdgeInsets.symmetric(horizontal: 5),
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.send_outlined),
                  title: const Text('Привязать Telegram'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: _busy ? null : () => _run(_telegram),
                ),
                const Divider(height: 1, indent: 16, endIndent: 16),
                ListTile(
                  leading: const Icon(Icons.lock_outline_rounded),
                  title: const Text('Изменить пароль'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: _busy ? null : () => _run(_password),
                ),
              ],
            ),
          ),
        ],
      ];
    },
  );
}
