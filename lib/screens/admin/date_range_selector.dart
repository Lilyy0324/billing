import 'package:flutter/material.dart';

import '../../utils/date_utils.dart';

/// Period picker for the admin reports.
///
/// Offers the presets a shopkeeper actually asks for — today, this week,
/// this month, this year — plus a custom range. Shared by the dashboard
/// and all four reports so the wording and behaviour match everywhere.
class DateRangeSelector extends StatelessWidget {
  final DateRangePreset preset;
  final DateRange? customRange;
  final void Function(DateRangePreset) onPresetChanged;
  final void Function(DateRange) onCustomRange;

  const DateRangeSelector({
    super.key,
    required this.preset,
    required this.customRange,
    required this.onPresetChanged,
    required this.onCustomRange,
  });

  Future<void> _pickCustom(BuildContext context) async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2015),
      // Reporting on the future is never meaningful.
      lastDate: now,
      initialDateRange: customRange == null
          ? DateTimeRange(
              start: AppDateUtils.startOfMonth(now),
              end: now,
            )
          : DateTimeRange(
              start: customRange!.start,
              end: customRange!.end.isAfter(now) ? now : customRange!.end,
            ),
      helpText: 'Select a reporting period',
    );

    if (picked != null) {
      onCustomRange(DateRange.days(picked.start, picked.end));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: theme.colorScheme.outline),
        color: theme.colorScheme.surface,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final option in const [
            DateRangePreset.today,
            DateRangePreset.thisWeek,
            DateRangePreset.thisMonth,
            DateRangePreset.thisYear,
            DateRangePreset.allTime,
          ])
            _segment(
              context,
              label: option.label,
              isSelected: preset == option,
              onTap: () => onPresetChanged(option),
            ),
          Container(
            width: 1,
            height: 26,
            color: theme.colorScheme.outline,
          ),
          _segment(
            context,
            label: preset == DateRangePreset.custom && customRange != null
                ? customRange!.label
                : 'Custom',
            icon: Icons.date_range_outlined,
            isSelected: preset == DateRangePreset.custom,
            onTap: () => _pickCustom(context),
          ),
        ],
      ),
    );
  }

  Widget _segment(
    BuildContext context, {
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
    IconData? icon,
  }) {
    final theme = Theme.of(context);

    return Material(
      color: isSelected
          ? theme.colorScheme.primary.withValues(alpha: .1)
          : Colors.transparent,
      borderRadius: BorderRadius.circular(6),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(
                  icon,
                  size: 14,
                  color: isSelected
                      ? theme.colorScheme.primary
                      : theme.colorScheme.onSurface.withValues(alpha: .55),
                ),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight:
                      isSelected ? FontWeight.w700 : FontWeight.w500,
                  color: isSelected
                      ? theme.colorScheme.primary
                      : theme.colorScheme.onSurface.withValues(alpha: .62),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
