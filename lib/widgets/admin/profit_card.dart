import 'package:flutter/material.dart';

import '../../services/admin/profit_calculation_service.dart';
import '../../theme/app_colors.dart';
import '../../utils/formatters.dart';
import '../common/empty_state.dart';

/// Profit breakdown for a reporting period.
///
/// Lays out the chain the shopkeeper actually reasons about — sales, less
/// tax, less what the stock cost, equals what was earned — rather than
/// four unrelated totals. Tax is subtracted explicitly because it was
/// never the shop's money, and showing it inline stops the gross figure
/// being mistaken for income.
class ProfitBreakdownCard extends StatelessWidget {
  final ProfitSummary summary;

  const ProfitBreakdownCard({super.key, required this.summary});

  @override
  Widget build(BuildContext context) {
    if (summary.isEmpty) {
      return const SectionCard(
        title: 'Profit Breakdown',
        icon: Icons.calculate_outlined,
        child: EmptyState(
          icon: Icons.calculate_outlined,
          title: 'No sales in this period',
          message: 'Choose a different date range to see figures here.',
          compact: true,
        ),
      );
    }

    return SectionCard(
      title: 'Profit Breakdown',
      subtitle: summary.range.label,
      icon: Icons.calculate_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Row(
            label: 'Total sales',
            value: summary.totalSales,
            caption: '${summary.billCount} bill'
                '${summary.billCount == 1 ? '' : 's'}, '
                '${summary.unitsSold} handset'
                '${summary.unitsSold == 1 ? '' : 's'}',
          ),
          if (summary.taxCollected > 0)
            _Row(
              label: 'Less tax collected',
              value: -summary.taxCollected,
              caption: 'Collected on behalf of the government',
            ),
          _Row(
            label: 'Net sales',
            value: summary.netSales,
            isSubtotal: true,
          ),
          _Row(
            label: 'Less cost of handsets sold',
            value: -summary.costOfGoodsSold,
            caption: 'What these handsets were bought for',
          ),
          const SizedBox(height: 6),
          const Divider(),
          const SizedBox(height: 6),
          _Row(
            label: 'Gross profit',
            value: summary.grossProfit,
            isTotal: true,
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _Stat(
                  label: 'Margin',
                  value: Formatters.percent(summary.marginPercent),
                  hint: 'of net sales',
                ),
              ),
              Expanded(
                child: _Stat(
                  label: 'Markup',
                  value: Formatters.percent(summary.markupPercent),
                  hint: 'on cost',
                ),
              ),
              Expanded(
                child: _Stat(
                  label: 'Per handset',
                  value:
                      Formatters.money(summary.averageProfitPerUnit),
                  hint: 'average profit',
                ),
              ),
            ],
          ),
          if (summary.totalDiscountGiven > 0) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 10,
              ),
              decoration: BoxDecoration(
                color: AppColors.warning.withValues(alpha: .08),
                borderRadius: BorderRadius.circular(7),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.discount_outlined,
                    size: 15,
                    color: AppColors.warning,
                  ),
                  const SizedBox(width: 9),
                  const Expanded(
                    child: Text(
                      'Discounts given in this period',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                  Text(
                    Formatters.money(summary.totalDiscountGiven),
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.warning,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  final String label;
  final double value;
  final String? caption;
  final bool isSubtotal;
  final bool isTotal;

  const _Row({
    required this.label,
    required this.value,
    this.caption,
    this.isSubtotal = false,
    this.isTotal = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isNegativeLine = value < 0;

    return Padding(
      padding: EdgeInsets.symmetric(vertical: isTotal ? 4 : 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: isTotal ? 14 : 12.5,
                    fontWeight: isTotal || isSubtotal
                        ? FontWeight.w700
                        : FontWeight.w500,
                    color: theme.colorScheme.onSurface
                        .withValues(alpha: isTotal ? 1 : .72),
                  ),
                ),
                if (caption != null) ...[
                  const SizedBox(height: 1),
                  Text(
                    caption!,
                    style: TextStyle(
                      fontSize: 10.5,
                      color: theme.colorScheme.onSurface
                          .withValues(alpha: .42),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(
            isNegativeLine
                ? '-${Formatters.money(value.abs())}'
                : Formatters.money(value),
            style: TextStyle(
              fontSize: isTotal ? 19 : 13.5,
              fontWeight: isTotal || isSubtotal
                  ? FontWeight.w700
                  : FontWeight.w600,
              fontFeatures: const [FontFeature.tabularFigures()],
              color: isTotal
                  ? (value < 0 ? AppColors.danger : AppColors.success)
                  : isNegativeLine
                      ? AppColors.danger.withValues(alpha: .85)
                      : null,
            ),
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String label;
  final String value;
  final String hint;

  const _Stat({
    required this.label,
    required this.value,
    required this.hint,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label.toUpperCase(),
          style: TextStyle(
            fontSize: 9.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.5,
            color: theme.colorScheme.onSurface.withValues(alpha: .45),
          ),
        ),
        const SizedBox(height: 3),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        Text(
          hint,
          style: TextStyle(
            fontSize: 10,
            color: theme.colorScheme.onSurface.withValues(alpha: .4),
          ),
        ),
      ],
    );
  }
}
