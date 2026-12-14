import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_radii.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../settings/presentation/settings_providers.dart';
import '../../models/factor.dart';

/// 일기에 고른 영향 요인을 작은 알약으로("📚 공부"). [max]를 넘으면 뒤에 "+n".
/// 기록 카드·상세가 같이 쓴다. 직접 만든 요인은 고른 아이콘으로, 지운 요인은 ✏️로 보인다.
class FactorPills extends ConsumerWidget {
  const FactorPills({super.key, required this.labels, this.max});

  final List<String> labels;
  final int? max;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final custom =
        ref.watch(settingsProvider).value?.customFactors ?? const <Factor>[];
    final limit = max;
    final shown = limit == null || labels.length <= limit
        ? labels
        : labels.take(limit).toList();
    final rest = labels.length - shown.length;
    Widget pill(String text) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: colors.cardWhite,
        borderRadius: AppRadii.pillBorderRadius,
      ),
      child: Text(
        text,
        style: AppTextStyles.chipLabel.copyWith(
          color: colors.textStrong,
          height: 1.3,
        ),
      ),
    );
    return Semantics(
      label: '영향 요인: ${labels.join(', ')}',
      excludeSemantics: true,
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final l in shown) pill('${Factor.resolve(l, custom).emoji} $l'),
          if (rest > 0) pill('+$rest'),
        ],
      ),
    );
  }
}
