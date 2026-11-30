import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fml_mobile/api.dart';
import 'package:fml_mobile/avatar_editor_page.dart';
import 'package:fml_mobile/main.dart';
import 'package:fml_mobile/models.dart';
import 'package:fml_mobile/pet_catalog.dart';
import 'package:fml_mobile/profile_page.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

Future<void> openDemo(
  WidgetTester tester, {
  Size size = const Size(360, 780),
}) async {
  await tester.runAsync(loadPetDemoCatalog);
  FlutterSecureStorage.setMockInitialValues({});
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(const TogetherApp());
  await tester.pumpAndSettle();
  expect(find.text('FML'), findsOneWidget);
  expect(tester.widget<MaterialApp>(find.byType(MaterialApp)).title, 'FML');
  final demo = find.text('Открыть деморежим');
  await tester.scrollUntilVisible(
    demo,
    110,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.tap(demo);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'a saved date is visible for the couple with reminders turned off',
    (tester) async {
      await openDemo(tester);
      expect(find.text('Завести питомца'), findsOneWidget);
      await tester.tap(find.widgetWithText(NavigationDestination, 'Для пары'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Даты'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Добавить дату'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextFormField).first,
        'Наш первый концерт',
      );
      await tester.tap(find.text('Сохранить дату'));
      await tester.pumpAndSettle();
      expect(find.text('Наш первый концерт'), findsOneWidget);
      await tester.tap(find.text('Наш первый концерт'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Изменить'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(SwitchListTile, 'Напоминания'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Сохранить дату'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Без напоминаний'), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text('Наш первый концерт'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('a profile load failure still allows signing out', (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({});
    final api = FmlApi(
      Backend('https://example.test/api', 'https://example.test/login'),
      onSessionExpired: () => fail('Unexpected expiry'),
      client: MockClient((request) async {
        if (request.url.path.endsWith('/auth/token')) {
          return http.Response(
            '{"access_token":"access","refresh_token":"refresh"}',
            200,
          );
        }
        throw http.ClientException('Offline');
      }),
    );
    addTearDown(api.close);
    await api.authenticate('Саша', 'ValidTest1', register: false);
    var signedOut = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ProfilePage(
            service: api,
            demo: false,
            signOut: () async {
              await api.signOut();
              signedOut = true;
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Не удалось загрузить'), findsOneWidget);
    final signOut = find.text('Выйти из аккаунта');
    await tester.ensureVisible(signOut);
    await tester.tap(signOut);
    await tester.pumpAndSettle();
    expect(signedOut, isTrue);
    expect(
      await const FlutterSecureStorage().read(key: api.backend.sessionKey),
      isNull,
    );
  });

  testWidgets('main screens fit a narrow phone with larger text', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.4;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await openDemo(tester, size: const Size(320, 720));
    expect(tester.takeException(), isNull);
    await tester.tap(find.widgetWithText(NavigationDestination, 'Для пары'));
    await tester.pumpAndSettle();
    for (final section in ['Даты', 'Комплименты', 'Планы', 'Профиль пары']) {
      await tester.tap(find.text(section).first);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: section);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
    }
  });

  testWidgets('the profile can choose a preset and restore initials', (
    tester,
  ) async {
    await openDemo(tester, size: const Size(320, 720));
    await tester.tap(find.widgetWithText(NavigationDestination, 'Для пары'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Профиль пары'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Сменить аватар'));
    await tester.pumpAndSettle();
    expect(find.text('Удалить аватарку'), findsNothing);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Лиса'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Сохранить'));
    await tester.tap(find.text('Сохранить'));
    await tester.pumpAndSettle();
    final foxPreset = find.byWidgetPredicate(
      (widget) =>
          widget is Image &&
          widget.image is ResizeImage &&
          (widget.image as ResizeImage).imageProvider is AssetImage &&
          ((widget.image as ResizeImage).imageProvider as AssetImage)
                  .assetName ==
              AvatarPreset.fox.asset,
    );
    expect(foxPreset, findsOneWidget);
    await tester.tap(find.text('Сменить аватар'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Удалить аватарку'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Назад'));
    await tester.pumpAndSettle();
    expect(find.text('Удалить аватарку'), findsOneWidget);
    await tester.tap(find.text('Удалить аватарку'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Удалить'));
    await tester.pumpAndSettle();
    expect(foxPreset, findsNothing);
    expect(find.text('С'), findsWidgets);
    await tester.tap(find.text('Сменить аватар'));
    await tester.pumpAndSettle();
    expect(find.text('Удалить аватарку'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'failed server avatar removal preserves the stored selection for a retry',
    (tester) async {
      FlutterSecureStorage.setMockInitialValues({});
      var attempts = 0;
      final api = FmlApi(
        Backend('https://example.test/api', 'https://example.test/auth'),
        onSessionExpired: () => fail('Unexpected session expiry'),
        client: MockClient((request) async {
          if (request.url.path.endsWith('/auth/token')) {
            return http.Response(
              '{"access_token":"fixture","refresh_token":"fixture-refresh"}',
              200,
            );
          }
          expect(request.method, 'PATCH');
          expect(request.url.path, '/api/users/me/avatar');
          expect(jsonDecode(request.body), {'kind': 'initials'});
          if (++attempts == 1) return http.Response('Temporary failure', 503);
          return http.Response.bytes(
            utf8.encode(
              '{"user_id":101,"username":"Тест","avatar":{"kind":"initials"}}',
            ),
            200,
          );
        }),
      );
      addTearDown(api.close);
      await api.authenticate('Тест', 'FixturePassword', register: false);
      Profile? updated;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async {
                  updated = await Navigator.of(context).push<Profile>(
                    MaterialPageRoute(
                      builder: (_) => AvatarEditorPage(
                        profile: const Profile(
                          id: 101,
                          username: 'Тест',
                          avatar: Avatar.ready(AvatarPreset.fox),
                        ),
                        service: api,
                      ),
                    ),
                  );
                },
                child: const Text('Редактор'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Редактор'));
      await tester.pumpAndSettle();
      Future<void> remove() async {
        await tester.tap(find.text('Удалить аватарку'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Удалить'));
        await tester.pumpAndSettle();
      }

      await remove();
      expect(updated, isNull);
      expect(
        find.text('Не удалось удалить аватарку. Попробуй ещё раз.'),
        findsOneWidget,
      );
      expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Лиса'))
            .selected,
        isTrue,
      );
      await remove();
      expect(updated?.avatar.hasImage, isFalse);
      expect(attempts, 2);
    },
  );

  testWidgets(
    'demo compliments and plan invitations can be opened and accepted',
    (tester) async {
      await openDemo(tester);
      await tester.tap(find.widgetWithText(NavigationDestination, 'Для пары'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Комплименты'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Открыть комплимент'));
      await tester.pumpAndSettle();
      expect(find.text('Для вас'), findsOneWidget);
      await tester.tap(find.text('Закрыть'));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'Мне нравится, как мы можем смеяться над одной шуткой весь вечер.',
        ),
        findsOneWidget,
      );

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Планы'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Пикник с термосом'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Принять план'));
      await tester.tap(find.text('Принять план'));
      await tester.pumpAndSettle();
      expect(find.text('Подтверждён'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
