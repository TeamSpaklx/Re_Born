import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_motion.dart';
import '../../core/utils/app_haptics.dart';
import 'pressable.dart';

/// [SwipeActionRow]의 동작 버튼 하나: 아이콘·색·스크린 리더용 이름.
class SwipeAction {
  const SwipeAction({
    required this.label,
    required this.asset,
    required this.color,
    required this.onTap,
    this.key,
  });

  /// 스크린 리더에 읽히는 이름("수정", "삭제").
  final String label;
  final String asset;

  /// 버튼 면 색. 아이콘은 `onSwipeAction`(흰색)으로 칠한다.
  final Color color;
  final VoidCallback onTap;
  final Key? key;
}

/// 오른쪽에서 왼쪽으로 밀면 뒤에 숨어 있던 동작 버튼(수정·삭제 등)이 드러나는 행.
///
/// - 버튼 폭의 반 이상 밀거나 빠르게 밀면 열린 채로 멈추고, 덜 밀면 제자리로 돌아온다.
///   밀기만으로는 아무것도 지워지지 않는다(예전 [SwipeToDelete]는 끝까지 밀면 바로 지웠다).
/// - 버튼을 누르면 행이 닫히고 그 버튼의 [SwipeAction.onTap]이 불린다(수정 시트·삭제 확인 등 다음 단계).
/// - 열린 행을 누르거나 오른쪽으로 밀면 닫힌다. 다른 행을 열면 먼저 열린 행은 닫힌다.
/// - 스크린 리더에는 각 버튼이 사용자 지정 동작으로 붙는다.
class SwipeActionRow extends StatefulWidget {
  const SwipeActionRow({
    super.key,
    required this.actions,
    required this.child,
    this.borderRadius = BorderRadius.zero,
  });

  final List<SwipeAction> actions;
  final Widget child;

  /// 버튼 모서리. 행 카드와 같은 값을 준다.
  final BorderRadius borderRadius;

  /// 버튼 하나의 폭과 버튼·행 사이 간격.
  static const actionWidth = 64.0;
  static const actionGap = 8.0;

  @override
  State<SwipeActionRow> createState() => SwipeActionRowState();
}

/// 테스트에서 열림 상태를 읽을 수 있게 공개한다.
class SwipeActionRowState extends State<SwipeActionRow>
    with SingleTickerProviderStateMixin {
  /// 한 번에 하나만 열려 있게 하려고 지금 열린 행을 기억한다.
  static SwipeActionRowState? _openRow;

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: AppMotion.fast,
  );

  bool get isOpen => _controller.value > 0;

  double get _revealWidth =>
      widget.actions.length *
      (SwipeActionRow.actionWidth + SwipeActionRow.actionGap);

  @override
  void dispose() {
    if (_openRow == this) _openRow = null;
    _controller.dispose();
    super.dispose();
  }

  void _animateTo(double target) {
    if (target > 0) {
      if (_openRow != null && _openRow != this) _openRow!.close();
      _openRow = this;
      if (_controller.value < 1) AppHaptics.selection();
    } else if (_openRow == this) {
      _openRow = null;
    }
    _controller.animateTo(
      target,
      curve: AppMotion.enter,
      duration: AppMotion.fast,
    );
  }

  void close() => _animateTo(0);

  void _onDragStart(DragStartDetails _) {
    if (_openRow != null && _openRow != this) _openRow!.close();
  }

  void _onDragUpdate(DragUpdateDetails details) {
    final delta = -(details.primaryDelta ?? 0) / _revealWidth;
    _controller.value = (_controller.value + delta).clamp(0.0, 1.0);
  }

  void _onDragEnd(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0;
    if (velocity < -300) {
      _animateTo(1);
    } else if (velocity > 300) {
      _animateTo(0);
    } else {
      _animateTo(_controller.value >= 0.5 ? 1 : 0);
    }
  }

  void _run(SwipeAction action) {
    AppHaptics.tap();
    close();
    action.onTap();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Semantics(
      customSemanticsActions: {
        for (final action in widget.actions)
          CustomSemanticsAction(label: action.label): action.onTap,
      },
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onHorizontalDragStart: _onDragStart,
        onHorizontalDragUpdate: _onDragUpdate,
        onHorizontalDragEnd: _onDragEnd,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, child) {
            final t = _controller.value;
            return Stack(
              children: [
                if (t > 0)
                  Positioned(
                    top: 0,
                    bottom: 0,
                    right: 0,
                    child: Row(
                      children: [
                        for (final action in widget.actions) ...[
                          const SizedBox(width: SwipeActionRow.actionGap),
                          Opacity(
                            opacity: t,
                            child: Semantics(
                              button: true,
                              label: action.label,
                              excludeSemantics: true,
                              child: Pressable(
                                key: action.key,
                                onTap: () => _run(action),
                                child: Container(
                                  width: SwipeActionRow.actionWidth,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: action.color,
                                    borderRadius: widget.borderRadius,
                                  ),
                                  child: SvgPicture.asset(
                                    action.asset,
                                    width: 24,
                                    height: 24,
                                    colorFilter: ColorFilter.mode(
                                      colors.onSwipeAction,
                                      BlendMode.srcIn,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                Transform.translate(
                  offset: Offset(-t * _revealWidth, 0),
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    // 열려 있을 때 행을 누르면 닫기만 하고 안쪽(체크 등)은 눌리지 않는다.
                    onTap: t > 0 ? close : null,
                    child: IgnorePointer(ignoring: t > 0, child: child),
                  ),
                ),
              ],
            );
          },
          child: widget.child,
        ),
      ),
    );
  }
}
