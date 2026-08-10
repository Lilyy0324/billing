import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../utils/date_utils.dart';
import '../../utils/formatters.dart';
import '../common/empty_state.dart';

/// A bar chart of daily activity over the last week.
///
/// Two series are supported through [showMoney]: units sold (staff
/// dashboard) and revenue (admin). Same widget, different data — which
/// keeps the axis formatting and empty-state handling in one place.
class ActivityChart extends StatelessWidget {
  final Map<DateTime, num> data;
  final String title;
  final String? subtitle;
  final bool showMoney;
  final Color color;
  final double height;

  const ActivityChart({
    super.key,
    required this.data,
    this.title = 'Activity',
    this.subtitle,
    this.showMoney = false,
    this.color = AppColors.primary,
    this.height = 190,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final entries = data.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));

    final maxValue = entries.fold<double>(
      0,
      (max, e) => e.value.toDouble() > max ? e.value.toDouble() : max,
    );

    if (entries.isEmpty) {
      return SectionCard(
        title: title,
        subtitle: subtitle,
        icon: Icons.bar_chart_rounded,
        child: SizedBox(
          height: height,
          child: const EmptyState(
            icon: Icons.bar_chart_rounded,
            title: 'No activity yet',
            compact: true,
          ),
        ),
      );
    }

    // A flat-zero chart with an auto-scaled axis looks broken, so give it
    // a sensible ceiling when there is nothing to plot.
    final maxY = maxValue > 0 ? maxValue * 1.25 : (showMoney ? 1000 : 5);

    return SectionCard(
      title: title,
      subtitle: subtitle,
      icon: Icons.bar_chart_rounded,
      child: SizedBox(
        height: height,
        child: BarChart(
          BarChartData(
            alignment: BarChartAlignment.spaceAround,
            maxY: maxY.toDouble(),
            barTouchData: BarTouchData(
              enabled: true,
              touchTooltipData: BarTouchTooltipData(
                tooltipBgColor: theme.colorScheme.inverseSurface,
                getTooltipItem: (group, groupIndex, rod, rodIndex) {
                  final entry = entries[group.x];
                  return BarTooltipItem(
                    '${AppDateUtils.formatDayMonth(entry.key)}\n',
                    TextStyle(
                      color: theme.colorScheme.onInverseSurface
                          .withValues(alpha: .7),
                      fontSize: 10,
                      fontWeight: FontWeight.w500,
                    ),
                    children: [
                      TextSpan(
                        text: showMoney
                            ? Formatters.money(rod.toY)
                            : '${rod.toY.toInt()} '
                                'unit${rod.toY == 1 ? '' : 's'}',
                        style: TextStyle(
                          color: theme.colorScheme.onInverseSurface,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
            titlesData: FlTitlesData(
              show: true,
              topTitles: const AxisTitles(
                sideTitles: SideTitles(showTitles: false),
              ),
              rightTitles: const AxisTitles(
                sideTitles: SideTitles(showTitles: false),
              ),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 30,
                  getTitlesWidget: (value, meta) {
                    final index = value.toInt();
                    if (index < 0 || index >= entries.length) {
                      return const SizedBox.shrink();
                    }
                    final day = entries[index].key;
                    final isToday = AppDateUtils.isToday(day);
                    return Padding(
                      padding: const EdgeInsets.only(top: 7),
                      child: Text(
                        isToday
                            ? 'Today'
                            : AppDateUtils.formatWeekday(day),
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: isToday
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: isToday
                              ? color
                              : theme.colorScheme.onSurface
                                  .withValues(alpha: .5),
                        ),
                      ),
                    );
                  },
                ),
              ),
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: showMoney ? 52 : 32,
                  interval: maxY / 4,
                  getTitlesWidget: (value, meta) {
                    if (value >= maxY) return const SizedBox.shrink();
                    return Text(
                      showMoney
                          ? Formatters.moneyCompact(value)
                          : value.toInt().toString(),
                      style: TextStyle(
                        fontSize: 9.5,
                        color: theme.colorScheme.onSurface
                            .withValues(alpha: .42),
                      ),
                    );
                  },
                ),
              ),
            ),
            gridData: FlGridData(
              show: true,
              drawVerticalLine: false,
              horizontalInterval: maxY / 4,
              getDrawingHorizontalLine: (_) => FlLine(
                color: theme.colorScheme.outline,
                strokeWidth: 1,
                dashArray: const [4, 4],
              ),
            ),
            borderData: FlBorderData(show: false),
            barGroups: [
              for (var i = 0; i < entries.length; i++)
                BarChartGroupData(
                  x: i,
                  barRods: [
                    BarChartRodData(
                      toY: entries[i].value.toDouble(),
                      width: 22,
                      color: AppDateUtils.isToday(entries[i].key)
                          ? color
                          : color.withValues(alpha: .55),
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(4),
                      ),
                      // A faint full-height backdrop makes short bars
                      // readable against the grid.
                      backDrawRodData: BackgroundBarChartRodData(
                        show: true,
                        toY: maxY.toDouble(),
                        color: theme.colorScheme.surfaceContainerHighest
                            .withValues(alpha: .5),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A horizontal bar breakdown, for "top brands" style data.
///
/// Preferred over a pie chart: with a handful of categories that differ
/// by small amounts, bars sharing a baseline are far easier to compare
/// than wedge angles.
class BreakdownChart extends StatelessWidget {
  final Map<String, num> data;
  final String title;
  final String? subtitle;
  final bool showMoney;
  final int maxItems;
  final IconData icon;

  const BreakdownChart({
    super.key,
    required this.data,
    required this.title,
    this.subtitle,
    this.showMoney = false,
    this.maxItems = 6,
    this.icon = Icons.leaderboard_outlined,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final entries = data.entries.take(maxItems).toList();

    if (entries.isEmpty) {
      return SectionCard(
        title: title,
        subtitle: subtitle,
        icon: icon,
        child: const EmptyState(
          icon: Icons.leaderboard_outlined,
          title: 'Nothing to show yet',
          compact: true,
        ),
      );
    }

    final maxValue = entries.fold<double>(
      0,
      (max, e) => e.value.toDouble() > max ? e.value.toDouble() : max,
    );

    return SectionCard(
      title: title,
      subtitle: subtitle,
      icon: icon,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < entries.length; i++) ...[
            if (i > 0) const SizedBox(height: 13),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        entries[i].key,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      showMoney
                          ? Formatters.money(entries[i].value)
                          : '${entries[i].value.toInt()}',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: theme.colorScheme.onSurface
                            .withValues(alpha: .75),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(
                    value: maxValue <= 0
                        ? 0
                        : (entries[i].value / maxValue).clamp(0.0, 1.0),
                    minHeight: 7,
                    backgroundColor:
                        theme.colorScheme.surfaceContainerHighest,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      AppColors
                          .chartSeries[i % AppColors.chartSeries.length],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// A line chart of a value over time, for the admin profit/sales trend.
class TrendLineChart extends StatelessWidget {
  final Map<DateTime, double> data;
  final String title;
  final String? subtitle;
  final Color color;
  final double height;

  const TrendLineChart({
    super.key,
    required this.data,
    required this.title,
    this.subtitle,
    this.color = AppColors.success,
    this.height = 220,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final entries = data.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));

    if (entries.length < 2) {
      return SectionCard(
        title: title,
        subtitle: subtitle,
        icon: Icons.show_chart,
        child: SizedBox(
          height: height,
          child: const EmptyState(
            icon: Icons.show_chart,
            title: 'Not enough data',
            message: 'At least two days of activity are needed to show '
                'a trend.',
            compact: true,
          ),
        ),
      );
    }

    final maxValue = entries.fold<double>(
      0,
      (max, e) => e.value > max ? e.value : max,
    );
    final minValue = entries.fold<double>(
      0,
      (min, e) => e.value < min ? e.value : min,
    );
    final maxY = maxValue > 0 ? maxValue * 1.2 : 1000.0;

    return SectionCard(
      title: title,
      subtitle: subtitle,
      icon: Icons.show_chart,
      child: SizedBox(
        height: height,
        child: LineChart(
          LineChartData(
            minY: minValue < 0 ? minValue * 1.2 : 0,
            maxY: maxY,
            lineTouchData: LineTouchData(
              touchTooltipData: LineTouchTooltipData(
                tooltipBgColor: theme.colorScheme.inverseSurface,
                getTooltipItems: (spots) => spots.map((spot) {
                  final entry = entries[spot.x.toInt()];
                  return LineTooltipItem(
                    '${AppDateUtils.formatDayMonth(entry.key)}\n'
                    '${Formatters.money(spot.y)}',
                    TextStyle(
                      color: theme.colorScheme.onInverseSurface,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  );
                }).toList(),
              ),
            ),
            titlesData: FlTitlesData(
              topTitles: const AxisTitles(
                sideTitles: SideTitles(showTitles: false),
              ),
              rightTitles: const AxisTitles(
                sideTitles: SideTitles(showTitles: false),
              ),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 28,
                  // Label roughly six points regardless of range length,
                  // so a year-long report does not overlap its own axis.
                  interval: (entries.length / 6).ceilToDouble(),
                  getTitlesWidget: (value, meta) {
                    final index = value.toInt();
                    if (index < 0 || index >= entries.length) {
                      return const SizedBox.shrink();
                    }
                    return Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        AppDateUtils.formatDayMonth(entries[index].key),
                        style: TextStyle(
                          fontSize: 9.5,
                          color: theme.colorScheme.onSurface
                              .withValues(alpha: .45),
                        ),
                      ),
                    );
                  },
                ),
              ),
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 54,
                  interval: maxY / 4,
                  getTitlesWidget: (value, meta) => Text(
                    Formatters.moneyCompact(value),
                    style: TextStyle(
                      fontSize: 9.5,
                      color: theme.colorScheme.onSurface
                          .withValues(alpha: .45),
                    ),
                  ),
                ),
              ),
            ),
            gridData: FlGridData(
              show: true,
              drawVerticalLine: false,
              horizontalInterval: maxY / 4,
              getDrawingHorizontalLine: (_) => FlLine(
                color: theme.colorScheme.outline,
                strokeWidth: 1,
                dashArray: const [4, 4],
              ),
            ),
            borderData: FlBorderData(show: false),
            lineBarsData: [
              LineChartBarData(
                spots: [
                  for (var i = 0; i < entries.length; i++)
                    FlSpot(i.toDouble(), entries[i].value),
                ],
                isCurved: true,
                curveSmoothness: 0.25,
                color: color,
                barWidth: 2.4,
                // Dots would be noise on a 90-day range; only show them
                // when the series is short enough for each to mean
                // something.
                dotData: FlDotData(show: entries.length <= 14),
                belowBarData: BarAreaData(
                  show: true,
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      color.withValues(alpha: .22),
                      color.withValues(alpha: .01),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
