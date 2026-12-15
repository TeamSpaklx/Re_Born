import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/widgets/empty_state.dart';
import '../../../../shared/widgets/page_scaffold.dart';
import '../../../entries/models/entry.dart';

/// 기록 한 건을 아직 못 보여 줄 때의 화면.
/// 불러오는 중에는 빈 화면, 불러오기에 실패하면 "다시 시도", 정말 없을 때만 "기록을 찾을 수 없어요".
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
      body = const SizedBox.expand();
    } else {
      body = const Center(child: EmptyState(message: '기록을 찾을 수 없어요'));
    }
    return PageScaffold(title: '기록', body: body);
  }
}
