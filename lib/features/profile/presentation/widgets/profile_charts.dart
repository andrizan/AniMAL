import 'dart:math' as math;

import 'package:animal/core/theme/app_text_styles.dart';
import 'package:material_ui/material_ui.dart';

const _chartAnimation = Duration(milliseconds: 650);
const _donutGap = 3.0;

Duration _animationFor(BuildContext context) =>
    MediaQuery.disableAnimationsOf(context) ? Duration.zero : _chartAnimation;

class ChartSegment {
  const new({required this.label, required this.value, required this.color});

  final String label;
  final double value;
  final Color color;
}

class BarDatum {
  const new({
    required this.label,
    required this.value,
    this.highlight = false,
    this.color,
    this.valueLabel,
    this.semanticsLabel,
  });

  final String label;
  final num value;
  final bool highlight;
  final Color? color;
  final String? valueLabel;
  final String? semanticsLabel;
}

class DonutChart extends StatelessWidget {
  const new({
    required this.segments,
    required this.size,
    super.key,
    this.strokeWidth = 14,
    this.center,
    this.semanticsLabel,
  });

  final List<ChartSegment> segments;
  final double size;
  final double strokeWidth;
  final Widget? center;
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final track = Theme.of(context).colorScheme.surfaceContainer;
    return Semantics(
      label: semanticsLabel,
      child: SizedBox(
        width: size,
        height: size,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: _animationFor(context),
          curve: Curves.easeOutCubic,
          builder: (context, progress, child) => CustomPaint(
            painter: _DonutPainter(
              segments: segments,
              progress: progress,
              strokeWidth: strokeWidth,
              trackColor: track,
            ),
            child: child,
          ),
          child: Center(child: center),
        ),
      ),
    );
  }
}

class _DonutPainter extends CustomPainter {
  new({
    required this.segments,
    required this.progress,
    required this.strokeWidth,
    required this.trackColor,
  });

  final List<ChartSegment> segments;
  final double progress;
  final double strokeWidth;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    final arc = (Offset.zero & size).deflate(strokeWidth / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..isAntiAlias = true
      ..color = trackColor;
    canvas.drawArc(arc, 0, math.pi * 2, false, paint);

    final visible = segments.where((s) => s.value > 0).toList();
    final total = visible.fold<double>(0, (sum, s) => sum + s.value);
    if (total <= 0) return;

    final gap = visible.length > 1 ? _donutGap / (arc.width / 2) : 0.0;
    var start = -math.pi / 2;
    for (final segment in visible) {
      final sweep = segment.value / total * math.pi * 2;
      final drawn = math.max(sweep - gap, 0.02) * progress;
      canvas.drawArc(
        arc,
        start + gap / 2,
        drawn,
        false,
        paint..color = segment.color,
      );
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_DonutPainter old) =>
      old.progress != progress ||
      old.strokeWidth != strokeWidth ||
      old.trackColor != trackColor ||
      old.segments != segments;
}

class SegmentedBar extends StatelessWidget {
  const new({
    required this.segments,
    super.key,
    this.height = 16,
    this.gap = 3,
  });

  final List<ChartSegment> segments;
  final double height;
  final double gap;

  @override
  Widget build(BuildContext context) {
    final track = Theme.of(context).colorScheme.surfaceContainer;
    final visible = segments.where((s) => s.value > 0).toList();
    final total = visible.fold<double>(0, (sum, s) => sum + s.value);

    return ClipRRect(
      borderRadius: BorderRadius.circular(height / 2),
      child: SizedBox(
        height: height,
        child: total <= 0
            ? ColoredBox(color: track)
            : Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < visible.length; i++) ...[
                    if (i > 0) SizedBox(width: gap),
                    Expanded(
                      flex: math.max(
                        1,
                        (visible[i].value / total * 1000).round(),
                      ),
                      child: ColoredBox(color: visible[i].color),
                    ),
                  ],
                ],
              ),
      ),
    );
  }
}

class ChartLegendItem extends StatelessWidget {
  const new({
    required this.color,
    required this.label,
    required this.value,
    super.key,
  });

  final Color color;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(label, style: theme.textTheme.labelMedium),
        const SizedBox(width: 4),
        Text(
          value,
          style: theme.textTheme.labelMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class BarChart extends StatelessWidget {
  const new({
    required this.bars,
    required this.color,
    required this.highlightColor,
    super.key,
    this.height = 126,
    this.showCounts = true,
  });

  final List<BarDatum> bars;
  final Color color;
  final Color highlightColor;
  final double height;

  /// Print the count above each bar. The profile charts leave it out and
  /// name the highlighted count in a caption instead.
  final bool showCounts;

  static const _labelHeight = 16.0;
  static const _labelGap = 6.0;
  static const _countHeight = 16.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final track = theme.colorScheme.surfaceContainer;
    final peak = bars.fold<num>(0, (m, b) => math.max(m, b.value));
    final maxBar =
        height - _labelHeight - _labelGap - (showCounts ? _countHeight : 0);
    TextStyle emphasis(BarDatum bar) =>
        AppTextStyles.withWeight(
          theme.textTheme.labelSmall!,
          bar.highlight ? FontWeight.w800 : FontWeight.w600,
        ).copyWith(
          color: bar.highlight
              ? theme.colorScheme.onSurface
              : theme.colorScheme.onSurfaceVariant,
        );

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: _animationFor(context),
      curve: Curves.easeOutCubic,
      builder: (context, t, _) => SizedBox(
        height: height,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (final (i, bar) in bars.indexed) ...[
              if (i > 0) const SizedBox(width: 4),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (showCounts)
                      SizedBox(
                        height: _countHeight,
                        child: bar.value > 0
                            ? FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  '${bar.value}',
                                  style: emphasis(bar),
                                ),
                              )
                            : null,
                      ),
                    Container(
                      height: bar.value > 0 && peak > 0
                          ? math.max(6, maxBar * bar.value / peak * t)
                          : 3,
                      decoration: BoxDecoration(
                        color: bar.value == 0
                            ? track
                            : bar.highlight
                            ? highlightColor
                            : color,
                        borderRadius: BorderRadius.circular(7),
                      ),
                    ),
                    const SizedBox(height: _labelGap),
                    SizedBox(
                      height: _labelHeight,
                      child: Center(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(bar.label, style: emphasis(bar)),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class HorizontalBars extends StatelessWidget {
  const new({
    required this.bars,
    required this.color,
    super.key,
    this.highlightColor,
    this.labelWidth = 96,
    this.valueWidth = 44,
    this.rowGap = 4,
  });

  final List<BarDatum> bars;
  final Color color;
  final Color? highlightColor;
  final double labelWidth;
  final double valueWidth;
  final double rowGap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final track = theme.colorScheme.surfaceContainer;
    final peak = bars.fold<num>(0, (m, b) => math.max(m, b.value));
    final rowStyle = AppTextStyles.withWeight(
      theme.textTheme.bodyMedium!,
      FontWeight.w600,
    );

    Color colorOf(BarDatum bar) =>
        bar.color ?? (bar.highlight ? highlightColor ?? color : color);

    return Column(
      spacing: rowGap,
      children: [
        for (final bar in bars)
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 32),
            child: Row(
              children: [
                SizedBox(
                  width: labelWidth,
                  child: Text(
                    bar.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: rowStyle,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Semantics(
                    label: bar.semanticsLabel,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(5),
                      child: Container(
                        height: 10,
                        color: track,
                        alignment: Alignment.centerLeft,
                        child: TweenAnimationBuilder<double>(
                          tween: Tween(
                            begin: 0,
                            end: peak > 0 && bar.value > 0
                                ? math.max(0.02, bar.value / peak)
                                : 0,
                          ),
                          duration: _animationFor(context),
                          curve: Curves.easeOutCubic,
                          builder: (context, factor, _) => FractionallySizedBox(
                            widthFactor: factor,
                            child: ColoredBox(
                              color: colorOf(bar),
                              child: const SizedBox.expand(),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                ConstrainedBox(
                  constraints: BoxConstraints(minWidth: valueWidth),
                  child: Text(
                    bar.valueLabel ?? '${bar.value}',
                    textAlign: TextAlign.end,
                    style: rowStyle.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
