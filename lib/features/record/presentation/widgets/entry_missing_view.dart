import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/widgets/empty_state.dart';
import '../../../../shared/widgets/page_scaffold.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../shared/widgets/skeleton.dart';
import '../../../entries/models/entry.dart';

/// 기록 한 건을 아직 못 보여 줄 때의 화면.
/// 불러오는 중에는 스켈레톤, 불러오기에 실패하면 "다시 시도", 정말 없을 때만 "기록을 찾을 수 없어요".
/// (불러오는 중이거나 잠깐 실패했을 때도 "찾을 수 없어요"가 뜨던 문제를 막는다.)
class EntryMissingView extends StatelessWidget {
  const EntryMissingView({
    super.key,
    required this.entry,
    required this.onRetry,
  });

  final AsyncValue<Entry?> entry;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final Widget body;
    if (entry.hasError) {
      body = Center(child: ErrorState(onRetry: onRetry));
    } else if (entry.isLoading) {
      body = const _EntrySkeleton();
    } else {
      body = const Center(child: EmptyState(message: '기록을 찾을 수 없어요'));
    }
    return PageScaffold(title: '기록', body: body);
  }
}

/// 기록 한 건을 불러오는 동안의 스켈레톤(감정 카드 + 본문 카드 자리).
class _EntrySkeleton extends StatelessWidget {
  const _EntrySkeleton();

  @override
  Widget build(BuildContext context) {
    return const SkeletonPulse(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.pageMargin,
          AppSpacing.space8,
          AppSpacing.pageMargin,
          0,
        ),
        child: Column(
          children: [
            SkeletonCard(
              height: 104,
              children: [
                Positioned(
                  left: 20,
                  top: 20,
                  child: SkeletonBox.circle(size: 64),
                ),
                Positioned(
                  left: 100,
                  top: 30,
                  child: SkeletonBox(width: 120, height: 18),
                ),
                Positioned(
                  left: 100,
                  top: 62,
                  child: SkeletonBox(width: 160, height: 12),
                ),
              ],
            ),
            SizedBox(height: AppSpacing.space16),
            SkeletonCard(
              height: 160,
              children: [
                Positioned(
                  left: 20,
                  top: 24,
                  child: SkeletonBox(width: 80, height: 16),
                ),
                Positioned(
                  left: 20,
                  top: 60,
                  child: SkeletonBox(width: 260, height: 12),
                ),
                Positioned(
                  left: 20,
                  top: 84,
                  child: SkeletonBox(width: 200, height: 12),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
