import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 로그인 없이 "둘러보기"로 들어왔는지. 켜져 있으면 기록·체크리스트·설정 저장소가 빈 상태로 바뀌고
/// (`data_providers.dart`), 마이 탭 계정 칸에 "로그인하기"가 보인다. 로그인·가입하면 꺼진다.
/// 기기에 남기지 않으므로 앱을 다시 켜면 로그인 화면부터 시작한다.
class GuestModeNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void set(bool value) => state = value;
}

final guestModeProvider = NotifierProvider<GuestModeNotifier, bool>(
  GuestModeNotifier.new,
);
