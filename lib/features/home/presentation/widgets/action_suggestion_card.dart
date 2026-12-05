import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../../app/theme/app_assets.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_radii.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/centered_line.dart';
import '../../../../app/theme/app_motion.dart';
import '../../../../core/utils/app_haptics.dart';
import '../../models/action_suggestion.dart';
import '../../../../shared/widgets/tinted_svg.dart';
import '../../../../shared/widgets/pressable.dart';

/// "오늘 해볼까요?" 카드 하나 (높이 90, docs/DESIGN_HOME.md 5.6).
class ActionSuggestionCard extends StatelessWidget {
  const ActionSuggestionCard({
    super.key,
    required this.suggestion,
    required this.onTap,
    required this.onAdd,
  });

  final ActionSuggestion suggestion;

  /// 카드를 누르면 제안이 나온 일기 상세로.
  final VoidCallback onTap;

  /// 오른쪽 원을 누르면 체크리스트에 담는다(이미 담았으면 눌러도 그대로).
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Pressable(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AppCard.white(
        height: HomeLayout.actionCardHeight,
        padding: const EdgeInsets.symmetric(horizontal: 18),
        child: Row(
          children: [
            Container(
              width: HomeLayout.iconTileSize,
              height: HomeLayout.iconTileSize,
              decoration: BoxDecoration(
                color: colors.iconTile,
                borderRadius: BorderRadius.circular(AppRadii.iconTile),
              ),
              child: Center(
                child: TintedSvg(
                  AppAssets.forum,
                  color: context.colors.textBlack,
                  width: HomeLayout.forumIconSize,
                  height: HomeLayout.forumIconSize,
                ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    suggestion.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.actionTitle.copyWith(
                      color: colors.textBlack,
                    ),
                  ),
                  CenteredLine(
                    height: 16,
                    child: Text(
                      suggestion.reason,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.signalText.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Semantics(
              button: true,
              checked: suggestion.added,
              label: suggestion.added ? '체크리스트에 담았어요' : '체크리스트에 담기',
              excludeSemantics: true,
              onTap: onAdd,
              child: Pressable(
                key: const Key('suggestion-add'),
                behavior: HitTestBehavior.opaque,
                onTap: suggestion.added
                    ? null
                    : () {
                        AppHaptics.tap();
                        onAdd();
                      },
                child: SizedBox(
                  width: AppSpacing.minTouchTarget,
                  height: AppSpacing.minTouchTarget,
                  child: Center(
                    child: AnimatedSwitcher(
                      duration: AppMotion.fast,
                      switchInCurve: AppMotion.enter,
                      transitionBuilder: (child, animation) => ScaleTransition(
                        scale: animation,
                        child: FadeTransition(opacity: animation, child: child),
                      ),
                      child: suggestion.added
                          ? Container(
                              key: const ValueKey('added'),
                              width: HomeLayout.radioSize + 4,
                              height: HomeLayout.radioSize + 4,
                              decoration: BoxDecoration(
                                color: colors.brand,
                                shape: BoxShape.circle,
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(5),
                                child: SvgPicture.asset(
                                  AppAssets.check,
                                  colorFilter: ColorFilter.mode(
                                    colors.onCta,
                                    BlendMode.srcIn,
                                  ),
                                ),
                              ),
                            )
                          : TintedSvg(
                              AppAssets.radioCircle,
                              key: const ValueKey('open'),
                              color: context.colors.iconMuted,
                            ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "오늘 해볼까요?" 한 칸: 담은 카드가 다음 제안으로 바뀔 때 겹쳐 흐리게 바꾼다.
///
/// 빠르게 연달아 담으면 같은 제안이 사라지는 중에 이 칸으로 다시 올 수 있다(a → b → a).
/// 기본 전환은 카드의 키를 그대로 전환 위젯의 키로 써서 겹쳐 그리는 Stack에 같은 키가 두 번
/// 생기므로("Duplicate keys found"), 키 없는 전환을 써서 AnimatedSwitcher가 전환마다
/// 새 번호 키를 붙이게 한다.
class ActionSuggestionSlot extends StatelessWidget {
  const ActionSuggestionSlot({super.key, required this.child});

  /// 제안 id로 키를 단 카드.
  final Widget child;

  static Widget _fade(Widget child, Animation<double> animation) =>
      FadeTransition(opacity: animation, child: child);

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: AppMotion.normal,
    switchInCurve: AppMotion.enter,
    transitionBuilder: _fade,
    child: child,
  );
}
