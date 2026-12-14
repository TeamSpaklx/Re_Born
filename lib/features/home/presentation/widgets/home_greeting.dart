import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_motion.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/utils/korean_date.dart';
import '../../../../shared/widgets/centered_line.dart';
import '../../models/greeting_pool.dart';

/// 날짜와 인사말 ("9월 13일 목요일 / 규리님, 오늘도 즐거운 하루 보내세요!"). 인사말은 실행마다 풀에서 하나가 뽑힌다.
class HomeGreeting extends ConsumerStatefulWidget {
  const HomeGreeting({
    super.key,
    required this.today,
    required this.nickname,
    this.revision = 0,
  });

  final DateTime today;
  final String nickname;
  final int revision;

  @override
  ConsumerState<HomeGreeting> createState() => _HomeGreetingState();
}

class _HomeGreetingState extends ConsumerState<HomeGreeting>
    with SingleTickerProviderStateMixin {
  late int _index = ref.read(greetingIndexProvider);
  late final AnimationController _controller = AnimationController(vsync: this);

  String get _message => GreetingPool.format(_index, widget.nickname);

  void _play() {
    _controller.duration =
        AppMotion.greetingLetter +
        AppMotion.greetingStagger * (_message.characters.length - 1);
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1;
    } else {
      _controller.forward(from: 0);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_controller.duration == null) {
      _play();
    } else if (MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
      _controller.value = 1;
    }
  }

  @override
  void didUpdateWidget(HomeGreeting oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.revision != widget.revision) {
      _index =
          (_index + 1 + Random().nextInt(GreetingPool.messages.length - 1)) %
          GreetingPool.messages.length;
      _play();
    } else if (oldWidget.nickname != widget.nickname) {
      _play();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final style = AppTextStyles.homeGreeting.copyWith(color: colors.textBlack);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.pageMargin),
      child: SizedBox(
        width: double.infinity,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Figma 날짜 상자 높이 17. 글꼴 줄 높이와 상관없이 고정한다.
            CenteredLine(
              height: HomeLayout.dateHeight,
              child: Text(
                formatKoreanDate(widget.today),
                style: AppTextStyles.date.copyWith(color: colors.textDate),
              ),
            ),
            const SizedBox(height: HomeLayout.dateToGreeting),
            // 원래 Text의 줄바꿈과 크기를 유지하고 각 글자만 따로 그린다.
            Semantics(
              label: _message,
              excludeSemantics: true,
              child: RepaintBoundary(
                child: CustomPaint(
                  foregroundPainter: _GreetingPainter(
                    text: _message,
                    style: style,
                    direction: Directionality.of(context),
                    scaler: MediaQuery.textScalerOf(context),
                    animation: _controller,
                  ),
                  child: Opacity(
                    opacity: 0,
                    child: Text(_message, style: style),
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

class _GreetingPainter extends CustomPainter {
  _GreetingPainter({
    required this.text,
    required this.style,
    required this.direction,
    required this.scaler,
    required this.animation,
  }) : super(repaint: animation);

  final String text;
  final TextStyle style;
  final TextDirection direction;
  final TextScaler scaler;
  final Animation<double> animation;

  @override
  void paint(Canvas canvas, Size size) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: direction,
      textScaler: scaler,
    )..layout(maxWidth: size.width);
    if (animation.value == 1) {
      painter.paint(canvas, Offset.zero);
      painter.dispose();
      return;
    }
    final letters = text.characters.toList();
    final letterMs = AppMotion.greetingLetter.inMilliseconds;
    final staggerMs = AppMotion.greetingStagger.inMilliseconds;
    final elapsed =
        animation.value * (letterMs + staggerMs * (letters.length - 1));
    var offset = 0;
    for (var i = 0; i < letters.length; i++) {
      final end = offset + letters[i].length;
      final progress = ((elapsed - i * staggerMs) / letterMs).clamp(0.0, 1.0);
      if (progress > 0 && letters[i].trim().isNotEmpty) {
        final eased = AppMotion.enter.transform(progress);
        for (final box in painter.getBoxesForSelection(
          TextSelection(baseOffset: offset, extentOffset: end),
        )) {
          final rect = box.toRect();
          canvas.save();
          canvas.translate(0, AppMotion.greetingTravel * (1 - eased));
          canvas.saveLayer(
            rect.inflate(AppMotion.greetingBlur * 2),
            Paint()
              ..color = style.color!.withValues(alpha: eased)
              ..imageFilter = ui.ImageFilter.blur(
                sigmaX: AppMotion.greetingBlur * (1 - eased),
                sigmaY: AppMotion.greetingBlur * (1 - eased),
              ),
          );
          canvas.clipRect(rect);
          painter.paint(canvas, Offset.zero);
          canvas.restore();
          canvas.restore();
        }
      }
      offset = end;
    }
    painter.dispose();
  }

  @override
  bool shouldRepaint(_GreetingPainter oldDelegate) =>
      text != oldDelegate.text ||
      style != oldDelegate.style ||
      direction != oldDelegate.direction ||
      scaler != oldDelegate.scaler ||
      animation != oldDelegate.animation;
}
