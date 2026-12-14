import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 알림 맞추기의 "세대". 알림 맞추기는 설정·권한을 읽느라 늦게 끝날 수 있어,
/// 그 사이에 로그아웃·계정 삭제가 알림을 취소하면 옛 작업이 알림을 다시 걸 수 있다.
/// 취소하기 전에 [expire]를 부르고, 맞추는 쪽은 시작할 때의 [current]가 [isStale]이면 그만둔다.
class ReminderEpoch {
  int _current = 0;

  int get current => _current;

  void expire() => _current++;

  bool isStale(int since) => since != _current;
}

final reminderEpochProvider = Provider<ReminderEpoch>((ref) => ReminderEpoch());
