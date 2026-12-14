import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:flutter_svg/flutter_svg.dart';

import '../../app/theme/app_assets.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_radii.dart';
import '../../app/theme/app_spacing.dart';
import '../../core/utils/app_haptics.dart';

/// 오른쪽에서 왼쪽으로 밀어 지우는 행: 밀면 빨간 배경에 휴지통이 드러나고, 끝까지 밀면 [onDelete]가 불린다.
/// 접근성: 스크린 리더에는 "삭제" 동작이 따로 붙는다. [confirm]이 false를 돌려주면 제자리로 돌아온다.
///
/// 밀어서 지운 뒤에는 스스로 숨는다. `Dismissible`은 지워진 즉시 트리에서 빠져야 하는데,
/// 저장소 삭제·목록 다시 불러오기는 비동기라 그사이 부모가 이전 목록으로 다시 그리면
/// "A dismissed Dismissible widget is still part of the tree" 오류가 난다. 같은 자리에
/// 다른 [dismissKey]가 오면 다시 보인다.
class SwipeToDelete extends StatefulWidget {
  const SwipeToDelete({
    super.key,
    required this.dismissKey,
    required this.onDelete,
    required this.child,
    this.confirm,
  });

  final Key dismissKey;
  final VoidCallback onDelete;
  final Future<bool> Function()? confirm;
  final Widget child;

  @override
  State<SwipeToDelete> createState() => _SwipeToDeleteState();
}

class _SwipeToDeleteState extends State<SwipeToDelete> {
  bool _dismissed = false;

  @override
  void didUpdateWidget(SwipeToDelete oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 목록이 바뀌어 이 자리에 다른 항목이 오면 숨김을 푼다.
    if (oldWidget.dismissKey != widget.dismissKey) _dismissed = false;
  }

  @override
  Widget build(BuildContext context) {
    if (_dismissed) return const SizedBox.shrink();
    final colors = context.colors;
    final confirm = widget.confirm;
    return Semantics(
      customSemanticsActions: {
        const CustomSemanticsAction(label: '삭제'): widget.onDelete,
      },
      child: Dismissible(
        key: widget.dismissKey,
        direction: DismissDirection.endToStart,
        confirmDismiss: (_) async {
          AppHaptics.tap();
          return confirm == null ? true : await confirm();
        },
        onDismissed: (_) {
          setState(() => _dismissed = true);
          widget.onDelete();
        },
        background: const SizedBox.shrink(),
        secondaryBackground: Container(
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.only(right: AppSpacing.space24),
          decoration: BoxDecoration(
            color: colors.dangerTile,
            borderRadius: BorderRadius.circular(AppRadii.card - 8),
          ),
          child: SvgPicture.asset(
            AppAssets.phTrashBold,
            width: 24,
            height: 24,
            colorFilter: ColorFilter.mode(colors.danger, BlendMode.srcIn),
          ),
        ),
        child: widget.child,
      ),
    );
  }
}
