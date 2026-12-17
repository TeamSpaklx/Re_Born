import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reborn_app/features/auth/presentation/login_screen.dart';
import 'package:reborn_app/app/app.dart';
import 'package:reborn_app/app/data_providers.dart';
import 'package:reborn_app/app/guest_mode.dart';
import 'package:reborn_app/app/main_shell.dart';
import 'package:reborn_app/app/theme/app_assets.dart';
import 'package:reborn_app/app/theme/app_spacing.dart';
import 'package:reborn_app/core/platform/image_picker_service.dart';
import 'package:reborn_app/core/providers/clock_provider.dart';
import 'package:reborn_app/features/auth/data/in_memory_auth_repository.dart';
import 'package:reborn_app/features/ai_comment/models/ai_feedback.dart';
import 'package:reborn_app/features/auth/presentation/auth_providers.dart';
import 'package:reborn_app/features/settings/data/in_memory_settings_repository.dart';
import 'package:reborn_app/features/settings/data/settings_repository.dart';
import 'package:reborn_app/features/settings/models/app_settings.dart';
import 'package:reborn_app/shared/widgets/app_bottom_nav_bar.dart';
import 'package:reborn_app/shared/widgets/tinted_svg.dart';
import 'package:reborn_app/shared/widgets/user_avatar.dart';

import '../../helpers/fakes.dart';

final fixedNow = DateTime(2026, 10, 22, 12);

/// 고른 사진 경로를 정해 둔 가짜 선택기. [fail]이면 권한 거부처럼 실패한다.
class _FakePicker implements ImagePickerService {
  _FakePicker({this.path, this.fail = false});

  final String? path;
  final bool fail;
  final picked = <PhotoSource>[];

  @override
  Future<String?> pick(PhotoSource source) async {
    picked.add(source);
    if (fail) throw PhotoPickException(source);
    return path;
  }
}

/// [fail]이 켜져 있으면 저장이 실패하는 설정 저장소.
class _FlakySettings extends InMemorySettingsRepository {
  _FlakySettings(super.settings);

  bool fail = false;

  @override
  Future<void> save(AppSettings settings) async {
    if (fail) throw StateError('save failed');
    await super.save(settings);
  }
}

void main() {
  Future<ProviderContainer> pumpAll(
    WidgetTester tester, {
    bool signedIn = false,
    ImagePickerService? picker,
    SettingsRepository? settings,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(402, 1400);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          notificationServiceProvider.overrideWithValue(
            FakeNotificationService(),
          ),

          clockProvider.overrideWithValue(() => fixedNow),
          if (picker != null)
            imagePickerServiceProvider.overrideWithValue(picker),
          if (settings != null)
            settingsRepositoryProvider.overrideWithValue(settings),
          if (signedIn)
            authRepositoryProvider.overrideWithValue(
              InMemoryAuthRepository(
                signedInEmail: InMemoryAuthRepository.demoEmail,
              ),
            ),
        ],
        child: const RebornApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(AppBottomNavBar),
        matching: find.text('마이'),
      ),
    );
    await tester.pumpAndSettle();
    return ProviderScope.containerOf(tester.element(find.byType(MainShell)));
  }

  testWidgets('마이 탭 설정 행 아이콘은 Phosphor Bold다', (tester) async {
    await pumpAll(tester);
    // 계정 섹션까지 그려지도록 아래로 내린다.
    await tester.drag(find.text('AI 코멘트'), const Offset(0, -500));
    await tester.pumpAndSettle();
    bool uses(String asset) => find
        .byWidgetPredicate((w) => w is TintedSvg && w.asset == asset)
        .evaluate()
        .isNotEmpty;
    for (final asset in [
      AppAssets.phSignOutBold,
      AppAssets.phTrashBold,
      AppAssets.phUserMinusBold,
      AppAssets.phChatCenteredTextBold,
    ]) {
      expect(uses(asset), isTrue, reason: asset);
    }
    await tester.drag(find.text('AI 코멘트'), const Offset(0, 800));
    await tester.pumpAndSettle();
    for (final asset in [
      AppAssets.phBellBold,
      AppAssets.phGearSixBold,
      AppAssets.phMoonBold,
      AppAssets.phLockBold,
    ]) {
      expect(uses(asset), isTrue, reason: asset);
    }
    // 예전 Iconsax 아이콘이 없다는 것은 app_theme_test의 에셋 검사가 지킨다.
  });

  testWidgets('마이 탭: 설정이 보이고 체크리스트는 없다(기록 탭으로 옮김)', (tester) async {
    await pumpAll(tester);

    expect(find.text('체크리스트'), findsNothing);
    expect(find.byKey(const Key('todo-title')), findsNothing);
    // 설정은 카드 밖 소제목으로 묶인다(레퍼런스 설정 화면 구조).
    for (final title in ['앱 사용', 'AI 코멘트', '계정']) {
      expect(find.text(title), findsOneWidget, reason: title);
    }
    // 동의 관련 항목은 없앴다(2026-11-28 회의).
    expect(find.text('개인정보 보호 및 보안'), findsNothing);
    expect(find.text('동의 관리'), findsNothing);
    expect(find.text('도움받을 곳'), findsNothing);
    expect(find.byKey(const Key('app-lock')), findsOneWidget);
  });

  testWidgets('마이 탭 맨 아래에 의료·상담 서비스 안내 문구가 없다', (tester) async {
    await pumpAll(tester);
    await tester.drag(find.text('AI 코멘트'), const Offset(0, -1500));
    await tester.pumpAndSettle();
    expect(find.textContaining('의료·상담 서비스'), findsNothing);
  });

  testWidgets('AI 코멘트 말투를 고르면 설정에 저장되고 행에 보인다', (tester) async {
    final container = await pumpAll(tester);
    await tester.scrollUntilVisible(
      find.byKey(const Key('comment-tone')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('다정하게'), findsOneWidget);

    await tester.tap(find.byKey(const Key('comment-tone')));
    await tester.pumpAndSettle();
    expect(find.text('차분하게'), findsOneWidget);
    expect(find.text('짧고 담담한 말투'), findsOneWidget);
    expect(find.text('담백하게'), findsNothing);
    await tester.tap(find.byKey(const Key('comment-tone-plain')));
    await tester.pumpAndSettle();

    final settings = await container.read(settingsRepositoryProvider).get();
    expect(settings.commentTone, CommentTone.plain);
    expect(find.text('차분하게'), findsOneWidget);
  });

  testWidgets('F-11: 기록 전체 삭제는 확인 후 일기와 체크리스트를 모두 지운다', (tester) async {
    final container = await pumpAll(tester);
    await tester.scrollUntilVisible(
      find.byKey(const Key('delete-records')),
      200,
      scrollable: find.byType(Scrollable).first,
    );

    await tester.tap(find.byKey(const Key('delete-records')));
    await tester.pumpAndSettle();
    expect(find.text('기록을 모두 삭제할까요?'), findsOneWidget);
    expect(find.text('일기, AI 코멘트, 체크리스트가 모두 지워지고, 되돌릴 수 없어요.'), findsOneWidget);
    expect(
      await container.read(todosRepositoryProvider).list(),
      isNotEmpty,
      reason: '샘플 체크리스트가 있는 상태에서 시작',
    );
    await tester.tap(find.text('삭제').last);
    await tester.pumpAndSettle();

    expect(await container.read(entriesRepositoryProvider).list(), isEmpty);
    expect(await container.read(todosRepositoryProvider).list(), isEmpty);
  });

  testWidgets('계정 삭제 행은 재인증 화면으로 이동한다', (tester) async {
    await pumpAll(tester);
    await tester.scrollUntilVisible(
      find.byKey(const Key('delete-account')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const Key('delete-account')));
    await tester.pumpAndSettle();
    expect(find.text('계정을\n삭제할까요?'), findsOneWidget);
    expect(find.byKey(const Key('delete-password')), findsOneWidget);
  });

  testWidgets('로그아웃은 확인 뒤 세션을 지우고 로그인 화면으로 간다', (tester) async {
    final container = await pumpAll(tester, signedIn: true);
    await tester.scrollUntilVisible(
      find.byKey(const Key('logout')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const Key('logout')));
    await tester.pumpAndSettle();
    expect(find.text('로그아웃할까요?'), findsOneWidget);
    await tester.tap(find.text('로그아웃').last);
    await tester.pumpAndSettle();

    expect(container.read(sessionProvider), isNull);
    expect(find.byType(LoginScreen), findsOneWidget);
  });

  testWidgets('둘러보기 중이면 계정 칸에 "로그인하기"만 있고 누르면 로그인 화면으로 간다', (tester) async {
    final container = await pumpAll(tester);
    container.read(guestModeProvider.notifier).set(true);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const Key('guest-login')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.byKey(const Key('logout')), findsNothing);
    expect(find.byKey(const Key('delete-account')), findsNothing);
    await tester.tap(find.byKey(const Key('guest-login')));
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);
  });

  testWidgets('프로필: 닉네임과 이메일이 보이고 닉네임을 바꿀 수 있다', (tester) async {
    final container = await pumpAll(tester, signedIn: true);
    expect(find.text('규리'), findsOneWidget);
    expect(find.text(InMemoryAuthRepository.demoEmail), findsOneWidget);

    await tester.tap(find.text('규리'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('nickname-field')), '새이름');
    await tester.pumpAndSettle();
    await tester.tap(find.text('저장'));
    await tester.pump();
    await tester.pump(ComponentLayout.toastFade);

    expect(
      (await container.read(settingsRepositoryProvider).get()).nickname,
      '새이름',
    );
    expect(find.text('닉네임을 바꿨어요'), findsOneWidget);
  });

  testWidgets('요약 카드: 총 기록·연속 기록·최장 연속이 보인다', (tester) async {
    final container = await pumpAll(tester);
    final count =
        (await container.read(entriesRepositoryProvider).list()).length;
    expect(find.text('총 기록'), findsOneWidget);
    expect(find.text('$count'), findsOneWidget);
    expect(find.text('5일'), findsOneWidget, reason: '샘플은 최근 5일 연속');
    expect(find.text('20일'), findsOneWidget, reason: '샘플 최장 20일');
  });

  testWidgets('프로필 편집: 편집 시트에는 사진 옵션이 없고, 사진(연필)을 누르면 옵션 시트가 뜬다', (
    tester,
  ) async {
    await pumpAll(tester, signedIn: true);
    await tester.tap(find.text('규리'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('profile-camera')), findsNothing);
    expect(find.byKey(const Key('profile-gallery')), findsNothing);

    await tester.tap(find.byKey(const Key('profile-photo')));
    await tester.pumpAndSettle();
    expect(find.text('프로필 사진'), findsOneWidget);
    expect(find.byKey(const Key('profile-camera')), findsOneWidget);
    expect(find.byKey(const Key('profile-gallery')), findsOneWidget);
    expect(
      find.byKey(const Key('profile-reset')),
      findsNothing,
      reason: '사진이 없으면 되돌리기는 없다',
    );
  });

  testWidgets('프로필 편집: 고른 사진은 미리보기만 바뀌고 "저장"을 눌러야 저장된다', (tester) async {
    final picker = _FakePicker(path: '/tmp/none.jpg');
    final container = await pumpAll(tester, signedIn: true, picker: picker);
    Future<String?> saved() async =>
        (await container.read(settingsRepositoryProvider).get())
            .profileImagePath;
    Finder avatarWith(String? path) => find.byWidgetPredicate(
      (w) => w is UserAvatar && w.size == 96 && w.photoPath == path,
    );

    await tester.tap(find.text('규리'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('profile-photo')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('profile-gallery')));
    await tester.pumpAndSettle();
    expect(picker.picked, [PhotoSource.gallery]);
    expect(avatarWith('/tmp/none.jpg'), findsOneWidget, reason: '시트 안 미리보기');
    expect(await saved(), isNull, reason: '저장을 누르기 전에는 저장하지 않는다');

    await tester.tap(find.text('저장'));
    await tester.pump();
    await tester.pump(ComponentLayout.toastFade);
    expect(await saved(), '/tmp/none.jpg');
    expect(find.text('프로필이 변경되었어요'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();

    // 기본 캐릭터로 되돌리기도 저장을 눌러야 반영된다.
    await tester.tap(find.text('규리'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('profile-photo')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('profile-reset')));
    await tester.pumpAndSettle();
    expect(avatarWith(null), findsOneWidget);
    expect(await saved(), '/tmp/none.jpg');
    await tester.tap(find.text('저장'));
    await tester.pumpAndSettle();
    expect(await saved(), isNull);
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('프로필 편집: 사진을 골라도 저장하지 않고 닫으면 바뀌지 않는다', (tester) async {
    final container = await pumpAll(
      tester,
      signedIn: true,
      picker: _FakePicker(path: '/tmp/none.jpg'),
    );
    await tester.tap(find.text('규리'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('profile-photo')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('profile-gallery')));
    await tester.pumpAndSettle();

    Navigator.of(
      tester.element(find.byKey(const Key('nickname-field'))),
      rootNavigator: true,
    ).pop();
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('nickname-field')), findsNothing);
    expect(
      (await container.read(settingsRepositoryProvider).get()).profileImagePath,
      isNull,
    );
    expect(find.text('프로필이 변경되었어요'), findsNothing);
  });

  testWidgets('프로필 편집: 저장이 실패하면 시트가 남아 안내하고, 다시 누르면 저장된다', (tester) async {
    final settings = _FlakySettings(const AppSettings(nickname: '규리'))
      ..fail = true;
    await pumpAll(
      tester,
      signedIn: true,
      picker: _FakePicker(path: '/tmp/none.jpg'),
      settings: settings,
    );
    await tester.tap(find.text('규리'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('profile-photo')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('profile-gallery')));
    await tester.pumpAndSettle();

    await tester.tap(find.text('저장'));
    await tester.pump();
    await tester.pump(ComponentLayout.toastFade);
    expect(find.text('저장하지 못했어요. 다시 시도해 주세요.'), findsOneWidget);
    expect(find.byKey(const Key('nickname-field')), findsOneWidget);
    expect((await settings.get()).profileImagePath, isNull);

    settings.fail = false;
    await tester.tap(find.text('저장'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('nickname-field')), findsNothing);
    expect((await settings.get()).profileImagePath, '/tmp/none.jpg');
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('프로필 편집: 카메라 권한이 거부되면 안내 토스트가 나온다', (tester) async {
    final container = await pumpAll(
      tester,
      signedIn: true,
      picker: _FakePicker(fail: true),
    );
    await tester.tap(find.text('규리'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('profile-photo')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('profile-camera')));
    await tester.pump();
    await tester.pump(ComponentLayout.toastFade);

    expect(find.textContaining('카메라를 쓸 수 없어요'), findsOneWidget);
    expect(
      (await container.read(settingsRepositoryProvider).get()).profileImagePath,
      isNull,
    );
    await tester.pump(const Duration(seconds: 4));
  });
}
