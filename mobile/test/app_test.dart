import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fml_mobile/api.dart';
import 'package:fml_mobile/main.dart';
import 'package:fml_mobile/profile_page.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

Future<void> openDemo(
  WidgetTester tester, {
  Size size = const Size(360, 780),
}) async {
  FlutterSecureStorage.setMockInitialValues({});
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(const TogetherApp());
  await tester.pumpAndSettle();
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
    'a saved date stays on the home screen with reminders turned off',
    (tester) async {
      await openDemo(tester);
      expect(find.text('Привет, Саша!'), findsOneWidget);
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
      await tester.tap(find.text('Главная'));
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
    for (final tab in ['Даты', 'Слова', 'Планы', 'Профиль']) {
      await tester.tap(find.text(tab).first);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: tab);
    }
  });

  testWidgets(
    'demo compliments and plan invitations can be opened and accepted',
    (tester) async {
      await openDemo(tester);
      await tester.tap(find.text('Слова'));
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
