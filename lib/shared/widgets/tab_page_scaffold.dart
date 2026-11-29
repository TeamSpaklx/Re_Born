import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_spacing.dart';
import '../../app/theme/app_text_styles.dart';
import '../../app/theme/bottom_nav_tokens.dart';

/// 디자인이 없는 탭(기록·관계·전체)의 공통 틀. 임시 디자인: 홈의 고정 상단 바(블러)와 같은 구조에
/// 큰 제목을 놓고, 아래로 스크롤되는 내용과 탭 바 여백을 둔다.
///
/// [pinned]를 주면 [children] 다음에 오는 그 줄이 스크롤하다 제목 바로 아래에 닿으면 거기 붙어 있고,
/// 그 아래 [belowPinned]만 계속 스크롤된다(예: 기록 목록의 달 머리줄 + 감정 칩).
class TabPageScaffold extends StatelessWidget {
  const TabPageScaffold({
    super.key,
    required this.title,
    required this.children,
    this.trailing,
    this.floating,
    this.pinned,
    this.pinnedHeight = 0,
    this.belowPinned = const [],
  });

  /// 제목 아래에 붙는 줄. 높이는 [pinnedHeight]로 정한다(배경을 깔고 위아래 여백을 포함해서).
  final Widget? pinned;
  final double pinnedHeight;
  final List<Widget> belowPinned;

  final String title;
  final List<Widget> children;

  /// 제목 오른쪽 끝에 놓을 것(예: 추가 버튼).
  final Widget? trailing;

  /// 탭 바 위 오른쪽에 떠 있는 버튼(예: [AppFab]).
  final Widget? floating;

  /// 떠 있는 버튼(높이 52) + 위아래 간격.
  static const _floatingClearance = 52.0 + AppSpacing.space16 * 2;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final safeTop = MediaQuery.paddingOf(context).top;
    final barHeight = safeTop + HomeLayout.headerHeight;

    final bottomSpace = SizedBox(
      height:
          BottomNavTokens.scrollBottomPadding +
          (floating == null ? 0 : _floatingClearance),
    );
    final pinnedChild = pinned;
    final Widget titleBar = ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(
          sigmaX: AppSpacing.topBarBlurSigma,
          sigmaY: AppSpacing.topBarBlurSigma,
        ),
        child: ColoredBox(
          color: colors.background.withValues(alpha: 0.7),
          child: Padding(
            padding: EdgeInsets.only(
              top: safeTop,
              left: AppSpacing.pageMargin,
              right: AppSpacing.pageMargin,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: AppTextStyles.greeting.copyWith(
                      color: colors.textBlack,
                    ),
                  ),
                ),
                ?trailing,
              ],
            ),
          ),
        ),
      ),
    );

    return Scaffold(
      backgroundColor: colors.background,
      body: Stack(
        children: [
          if (pinnedChild != null)
            CustomScrollView(
              slivers: [
                // 제목 바와 붙는 줄 둘 다 위에 고정한다(붙는 줄은 제목 바 바로 아래에 쌓인다).
                SliverPersistentHeader(
                  pinned: true,
                  delegate: _PinnedRowDelegate(
                    height: barHeight,
                    child: titleBar,
                  ),
                ),
                SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: children,
                  ),
                ),
                SliverPersistentHeader(
                  pinned: true,
                  delegate: _PinnedRowDelegate(
                    height: pinnedHeight,
                    background: colors.background,
                    child: pinnedChild,
                  ),
                ),
                SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [...belowPinned, bottomSpace],
                  ),
                ),
              ],
            )
          else
            SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(height: barHeight),
                  ...children,
                  // 떠 있는 버튼이 있으면 그 높이만큼 더 내려야 마지막 내용이 버튼에 가리지 않는다.
                  bottomSpace,
                ],
              ),
            ),
          if (pinnedChild == null)
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: barHeight,
              child: titleBar,
            ),
          if (floating != null)
            Positioned(
              right: AppSpacing.pageMargin,
              bottom:
                  math.max(
                    MediaQuery.paddingOf(context).bottom,
                    BottomNavTokens.bottomOffset,
                  ) +
                  BottomNavTokens.height +
                  AppSpacing.space16,
              child: floating!,
            ),
        ],
      ),
    );
  }
}

/// 위에 고정되는 줄(제목 바, 그 아래 붙는 줄). [background]가 있으면 깔아서 뒤로 지나가는 내용을 가린다.
class _PinnedRowDelegate extends SliverPersistentHeaderDelegate {
  _PinnedRowDelegate({
    required this.height,
    required this.child,
    this.background,
  });

  final double height;
  final Widget child;
  final Color? background;

  @override
  double get minExtent => height;

  @override
  double get maxExtent => height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    final bg = background;
    return SizedBox(
      height: height,
      child: bg == null ? child : ColoredBox(color: bg, child: child),
    );
  }

  @override
  bool shouldRebuild(_PinnedRowDelegate old) =>
      old.height != height ||
      old.background != background ||
      old.child != child;
}
