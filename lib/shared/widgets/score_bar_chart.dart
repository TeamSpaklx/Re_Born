import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_motion.dart';
import '../../app/theme/app_radii.dart';
import '../../app/theme/app_spacing.dart';
import '../../app/theme/app_text_styles.dart';
import '../../core/utils/app_haptics.dart';

/// 막대 그래프의 칸 하나.
class ScoreBar {
  const ScoreBar({
    required this.label,
    required this.value,
    required this.semanticLabel,
    this.tooltip,
  });

  /// x축 글자. 빈 문자열이면 적지 않는다.
  final String label;

  /// −5~+5. 기록이 없으면 null(막대 없음, 누를 수 없음).
  final double? value;

  /// 화면 읽기 프로그램이 읽을 이름.
  final String semanticLabel;

  /// 이 막대를 고르면 그래프 위에 뜨는 값·날짜. null이면 툴팁 없음.
  final ScoreBarTooltip? tooltip;
}

/// 선택한 막대 위 툴팁 내용: 큰 [value]와 [unit], 아래 [caption](날짜 등).
class ScoreBarTooltip {
  const ScoreBarTooltip({
    required this.value,
    required this.unit,
    required this.caption,
  });

  final String value;
  final String unit;
  final String caption;
}

/// 감정 수치 위아래 막대 그래프 (SPEC F-09). 패키지 없이 직접 그린다.
/// 0 기준선에서 플러스는 위로 [AppColors.brand], 마이너스는 아래로
/// [AppColors.chartNegative]. [average]가 있으면 점선 가로줄.
/// 누르거나 가로로 끌면 손가락 아래 칸을 [onSelect]로 알리고, 선택된 칸을
/// 다시 누르면 null(선택 해제). 선택 중에는 다른 막대가 흐려진다.
/// 선택한 막대에 [ScoreBar.tooltip]이 있으면 그래프 바로 위(그래프 밖, 머리글
/// 자리)에 회색 툴팁이 뜨고 세로줄이 막대 끝까지 이어진다(애플 건강 앱 해석).
class ScoreBarChart extends StatefulWidget {
  const ScoreBarChart({
    super.key,
    required this.bars,
    this.average,
    this.selectedIndex,
    this.onSelect,
    this.height = 180,
    this.min = -5,
    this.max = 5,
  });

  final List<ScoreBar> bars;
  final double? average;
  final int? selectedIndex;
  final ValueChanged<int?>? onSelect;
  final double height;
  final double min;
  final double max;

  /// 그림 영역 여백(왼쪽은 세로축 글자 자리).
  static const padding = EdgeInsets.fromLTRB(28, 12, 4, 22);

  @override
  State<ScoreBarChart> createState() => _ScoreBarChartState();
}

class _ScoreBarChartState extends State<ScoreBarChart> {
  int? _dragIndex;

  int? _indexAt(double dx, double width) {
    final plotWidth = width - ScoreBarChart.padding.horizontal;
    final n = widget.bars.length;
    if (n == 0 || plotWidth <= 0) return null;
    final i = ((dx - ScoreBarChart.padding.left) / (plotWidth / n)).floor();
    return i < 0 || i >= n ? null : i;
  }

  void _select(int? i) {
    widget.onSelect?.call(i);
    AppHaptics.selection();
  }

  void _tap(int? i) {
    if (i == null || widget.bars[i].value == null) return;
    _select(i == widget.selectedIndex ? null : i);
  }

  void _drag(int? i) {
    if (i == null || i == _dragIndex || widget.bars[i].value == null) return;
    _dragIndex = i;
    _select(i);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (d) => _tap(_indexAt(d.localPosition.dx, width)),
          onHorizontalDragStart: (d) {
            _dragIndex = null;
            _drag(_indexAt(d.localPosition.dx, width));
          },
          onHorizontalDragUpdate: (d) =>
              _drag(_indexAt(d.localPosition.dx, width)),
          onHorizontalDragEnd: (_) => _dragIndex = null,
          child: SizedBox(
            height: widget.height,
            width: width,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: reduceMotion ? 1 : 0, end: 1),
                    duration: reduceMotion ? Duration.zero : _grow,
                    curve: AppMotion.enter,
                    builder: (context, progress, _) => CustomPaint(
                      key: const Key('score-bar-chart-paint'),
                      painter: ScoreBarChartPainter(
                        bars: widget.bars,
                        average: widget.average,
                        selectedIndex: widget.selectedIndex,
                        progress: progress,
                        min: widget.min,
                        max: widget.max,
                        positive: colors.brand,
                        negative: colors.chartNegative,
                        zero: colors.iconMuted,
                        grid: colors.gridLine,
                        label: colors.textSecondary,
                      ),
                    ),
                  ),
                ),
                ..._tooltip(context, width),
                Positioned.fill(
                  child: Padding(
                    padding: ScoreBarChart.padding,
                    child: Row(
                      children: [
                        for (var i = 0; i < widget.bars.length; i++)
                          Expanded(
                            child: Semantics(
                              key: Key('score-bar-$i'),
                              label: widget.bars[i].semanticLabel,
                              button: widget.bars[i].value != null,
                              selected: i == widget.selectedIndex,
                              onTap: widget.bars[i].value == null
                                  ? null
                                  : () => _tap(i),
                              child: const SizedBox.expand(),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// 선택한 막대의 툴팁과 툴팁~막대 끝 세로줄. 툴팁은 그래프 위쪽 밖에 뜨고,
  /// 가로로는 막대 위치 비율에 맞춰 놓여 끝 막대여도 그래프 폭을 넘지 않는다.
  List<Widget> _tooltip(BuildContext context, double width) {
    final i = widget.selectedIndex;
    if (i == null || i < 0 || i >= widget.bars.length) return const [];
    final bar = widget.bars[i];
    final tip = bar.tooltip;
    final v = bar.value;
    if (tip == null || v == null) return const [];
    final colors = context.colors;
    final plot = ScoreBarChart.padding.deflateRect(
      Offset.zero & Size(width, widget.height),
    );
    double yOf(double x) =>
        plot.bottom -
        plot.height *
            (x.clamp(widget.min, widget.max) - widget.min) /
            (widget.max - widget.min);
    final cx = plot.left + plot.width / widget.bars.length * (i + 0.5);
    final lineEnd = v > 0 ? yOf(v) : yOf(0);
    return [
      Positioned(
        left: cx - 0.5,
        top: 0,
        width: 1,
        height: lineEnd,
        child: ColoredBox(color: colors.gridLine),
      ),
      Positioned(
        left: 0,
        right: 0,
        bottom: widget.height,
        child: Align(
          alignment: Alignment(width <= 0 ? 0 : cx / width * 2 - 1, 1),
          heightFactor: 1,
          child: ExcludeSemantics(
            child: DecoratedBox(
              key: const Key('score-bar-tooltip'),
              decoration: BoxDecoration(
                color: colors.chip,
                borderRadius: AppRadii.buttonBorderRadius,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.space12,
                  vertical: AppSpacing.space8,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          tip.value,
                          style: AppTextStyles.statNumber.copyWith(
                            color: colors.textBlack,
                          ),
                        ),
                        const SizedBox(width: 2),
                        Text(
                          tip.unit,
                          style: AppTextStyles.statUnit.copyWith(
                            color: colors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                    Text(
                      tip.caption,
                      style: AppTextStyles.caption.copyWith(
                        color: colors.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ];
  }

  /// 막대가 0에서 자라는 시간(추정).
  static const _grow = Duration(milliseconds: 350);
}

/// [ScoreBarChart]를 그린다. [progress] 0~1만큼 막대가 자란 상태.
class ScoreBarChartPainter extends CustomPainter {
  ScoreBarChartPainter({
    required this.bars,
    required this.average,
    required this.selectedIndex,
    required this.progress,
    required this.min,
    required this.max,
    required this.positive,
    required this.negative,
    required this.zero,
    required this.grid,
    required this.label,
  });

  final List<ScoreBar> bars;
  final double? average;
  final int? selectedIndex;
  final double progress;
  final double min;
  final double max;
  final Color positive;
  final Color negative;
  final Color zero;
  final Color grid;
  final Color label;

  @override
  void paint(Canvas canvas, Size size) {
    final plot = ScoreBarChart.padding.deflateRect(Offset.zero & size);
    double yOf(double v) =>
        plot.bottom - plot.height * (v.clamp(min, max) - min) / (max - min);
    final zeroY = yOf(0);

    final thin = Paint()
      ..color = grid.withValues(alpha: grid.a * 0.5)
      ..strokeWidth = 1;
    for (final v in [max, min]) {
      canvas.drawLine(
        Offset(plot.left, yOf(v)),
        Offset(plot.right, yOf(v)),
        thin,
      );
    }
    canvas.drawLine(
      Offset(plot.left, zeroY),
      Offset(plot.right, zeroY),
      Paint()
        ..color = grid
        ..strokeWidth = 1,
    );
    for (final v in [max, 0.0, min]) {
      _text(canvas, _format(v), Offset(0, yOf(v) - 6));
    }

    final n = bars.length;
    if (n == 0) return;
    final slot = plot.width / n;
    final barWidth = (slot * 0.56).clamp(3.0, 24.0);
    final radius = Radius.circular(
      (barWidth / 2).clamp(0.0, AppRadii.graphBarTop),
    );
    for (var i = 0; i < n; i++) {
      final v = bars[i].value;
      final cx = plot.left + slot * (i + 0.5);
      if (bars[i].label.isNotEmpty) {
        _text(canvas, bars[i].label, Offset(cx, plot.bottom + 6), center: true);
      }
      if (v == null) continue;
      final dim = selectedIndex != null && selectedIndex != i;
      final top = yOf(v * progress);
      final color = v > 0 ? positive : (v < 0 ? negative : zero);
      final paint = Paint()
        ..color = dim ? color.withValues(alpha: 0.35) : color;
      final left = cx - barWidth / 2;
      final right = cx + barWidth / 2;
      if (v == 0) {
        // 0점도 '기록한 날'이라 기준선 위 둥근 알약으로 그린다(기록 없는 칸은 빈칸).
        const half = _zeroPillHeight / 2;
        canvas.drawRRect(
          RRect.fromLTRBR(
            left,
            zeroY - half,
            right,
            zeroY + half,
            const Radius.circular(half),
          ),
          paint,
        );
      } else if (v > 0) {
        canvas.drawRRect(
          RRect.fromRectAndCorners(
            Rect.fromLTRB(left, top, right, zeroY),
            topLeft: radius,
            topRight: radius,
          ),
          paint,
        );
      } else {
        canvas.drawRRect(
          RRect.fromRectAndCorners(
            Rect.fromLTRB(left, zeroY, right, top),
            bottomLeft: radius,
            bottomRight: radius,
          ),
          paint,
        );
      }
    }

    final avg = average;
    if (avg != null) {
      final y = yOf(avg);
      final dash = Paint()
        ..color = label.withValues(alpha: 0.5)
        ..strokeWidth = 1.2;
      for (var x = plot.left; x < plot.right; x += 6) {
        canvas.drawLine(
          Offset(x, y),
          Offset((x + 3).clamp(x, plot.right), y),
          dash,
        );
      }
    }
  }

  /// 0점 막대(알약)의 높이(추정).
  static const double _zeroPillHeight = 6;

  static String _format(double v) {
    final text = v.toStringAsFixed(0);
    return v > 0 ? '+$text' : text;
  }

  /// 축 글자는 [AppTextStyles.caption](10pt)에 [label] 색.
  void _text(Canvas canvas, String text, Offset at, {bool center = false}) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: AppTextStyles.caption.copyWith(color: label),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, center ? at - Offset(tp.width / 2, 0) : at);
  }

  @override
  bool shouldRepaint(ScoreBarChartPainter old) =>
      old.bars != bars ||
      old.average != average ||
      old.selectedIndex != selectedIndex ||
      old.progress != progress ||
      old.positive != positive ||
      old.negative != negative ||
      old.label != label;
}
