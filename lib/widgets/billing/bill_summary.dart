import 'package:flutter/material.dart';

import '../../services/billing/bill_calculation_service.dart';
import '../../theme/app_colors.dart';
import '../../utils/formatters.dart';

/// The totals panel on the billing screen.
///
/// Reads a [BillTotals] rather than recomputing anything, so the number
/// on screen is provably the number that will be charged, saved and
/// printed — there is only one calculation.
class BillSummary extends StatelessWidget {
  final BillTotals totals;
  final double amountPaid;
  final bool showPayment;

  const BillSummary({
    super.key,
    required this.totals,
    required this.amountPaid,
    this.showPayment = true,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final balance = totals.grandTotal - amountPaid;
    final change = balance < 0 ? -balance : 0.0;
    final due = balance > 0.01 ? balance : 0.0;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Line(
          label: 'Subtotal',
          value: Formatters.money(totals.grossSubtotal),
        ),
        if (totals.lineDiscountTotal > 0)
          _Line(
            label: 'Item discounts',
            value: '-${Formatters.money(totals.lineDiscountTotal)}',
            color: AppColors.warning,
          ),
        if (totals.billDiscount > 0)
          _Line(
            label: 'Bill discount',
            value: '-${Formatters.money(totals.billDiscount)}',
            color: AppColors.warning,
          ),
        if (totals.hasTax)
          _Line(
            label: 'Tax (${_formatPercent(totals.taxPercentage)}%)',
            value: Formatters.money(totals.taxAmount),
          ),
        if (totals.hasRoundOff)
          _Line(
            label: 'Round off',
            value: (totals.roundOff < 0 ? '-' : '+') +
                Formatters.money(totals.roundOff.abs()),
            isSubtle: true,
          ),
        const SizedBox(height: 8),
        const Divider(),
        const SizedBox(height: 8),
        Row(
          children: [
            const Text(
              'TOTAL',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.6,
              ),
            ),
            const Spacer(),
            Text(
              Formatters.money(totals.grandTotal),
              style: TextStyle(
                fontSize: 25,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.6,
                color: theme.colorScheme.primary,
              ),
            ),
          ],
        ),
        if (showPayment && (due > 0 || change > 0)) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 10,
            ),
            decoration: BoxDecoration(
              color: (due > 0 ? AppColors.danger : AppColors.success)
                  .withValues(alpha: .09),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                Icon(
                  due > 0
                      ? Icons.account_balance_wallet_outlined
                      : Icons.savings_outlined,
                  size: 16,
                  color: due > 0 ? AppColors.danger : AppColors.success,
                ),
                const SizedBox(width: 9),
                Text(
                  due > 0 ? 'Balance due' : 'Change to give',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color:
                        due > 0 ? AppColors.danger : AppColors.success,
                  ),
                ),
                const Spacer(),
                Text(
                  Formatters.money(due > 0 ? due : change),
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color:
                        due > 0 ? AppColors.danger : AppColors.success,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  /// Drops the decimal point on whole percentages, so 18% is not "18.0%".
  static String _formatPercent(double value) =>
      value.truncateToDouble() == value
          ? value.toStringAsFixed(0)
          : value.toStringAsFixed(2);
}

class _Line extends StatelessWidget {
  final String label;
  final String value;
  final Color? color;
  final bool isSubtle;

  const _Line({
    required this.label,
    required this.value,
    this.color,
    this.isSubtle = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final baseColor = color ??
        theme.colorScheme.onSurface.withValues(alpha: isSubtle ? .45 : .7);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3.5),
      child: Row(
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              color: baseColor,
              fontWeight: FontWeight.w500,
            ),
          ),
          const Spacer(),
          Text(
            value,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: color ??
                  theme.colorScheme.onSurface
                      .withValues(alpha: isSubtle ? .5 : .85),
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
