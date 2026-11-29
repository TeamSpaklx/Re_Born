import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';

import '../../app/theme/app_assets.dart';
import '../../core/utils/app_haptics.dart';

/// 해냈을 때 한 번 재생하는 체크 애니메이션(리본 핑크 체크 + 진한 장미색 원, Lottie).
/// 화면에 처음 나타날 때 한 번만 재생하고 진동을 한 번 준다.
/// '동작 줄이기'가 켜져 있으면 움직이지 않고 마지막 장면(완성된 체크)만 보여 준다.
/// [onPlayed]는 재생이 끝났을 때(동작 줄이기면 바로) 불린다.
class SuccessBurst extends StatefulWidget {
  const SuccessBurst({
    super.key,
    this.size = 112,
    this.semanticLabel = '저장했어요',
    this.onPlayed,
  });

  final double size;
  final String semanticLabel;
  final VoidCallback? onPlayed;

  @override
  State<SuccessBurst> createState() => _SuccessBurstState();
}

class _SuccessBurstState extends State<SuccessBurst>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this)
    ..addStatusListener((status) {
      if (status == AnimationStatus.completed) widget.onPlayed?.call();
    });
  bool _started = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onLoaded(LottieComposition composition) {
    if (_started) return;
    _started = true;
    _controller.duration = composition.duration;
    AppHaptics.success();
    if (MediaQuery.disableAnimationsOf(context)) {
      // 끝으로 바로 옮기면 상태가 completed가 되어 onPlayed가 한 번 불린다.
      _controller.value = 1;
    } else {
      _controller.forward();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      label: widget.semanticLabel,
      image: true,
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: widget.size,
        child: Lottie.asset(
          AppAssets.lottieRecordSuccess,
          controller: _controller,
          onLoaded: _onLoaded,
          fit: BoxFit.contain,
        ),
      ),
    );
  }
}
