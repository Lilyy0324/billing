import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../utils/formatters.dart';
import '../common/empty_state.dart';
import 'stock_value_card.dart' show AdminFigureTile;

/// Purchase spend for a reporting period, broken down by supplier.
///
/// "Total spent" is cash that left the business to buy handsets during
/// the period, whether or not they have since sold. That is deliberately
/// different from cost-of-goods-sold on the profit report, which counts
/// only the handsets that actually went out the door — conflating the two
/// is the classic way to conclude a profitable month was a loss.
class PurchaseValueCard extends StatelessWidget {
  final double totalPurchaseValue;
  final int unitCount;
  final Map<String, double> bySeller;
  final String periodLabel;

  const PurchaseValueCard({
    super.key,
    required this.totalPurchaseValue,
    required this.unitCount,
    required this.bySeller,
    required this.periodLabel,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (unitCount == 0) {
      return SectionCard(
        title: 'Purchases',
        subtitle: periodLabel,
        icon: Icons.shopping_cart_outlined,
        child: const EmptyState(
          icon: Icons.shopping_cart_outlined,
          title: 'No purchases in this period',
          message: 'Handsets bought in the selected range appear here.',
          compact: true,
        ),
      );
    }

    final maxValue = bySeller.values.isEmpty
        ? 0.0
        : bySeller.values.reduce((a, b) => a > b ? a : b);

    return SectionCard(
      title: 'Purchases',
      subtitle: periodLabel,
      icon: Icons.shopping_cart_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: AdminFigureTile(
                  label: 'Total spent',
                  value: totalPurchaseValue,
                  hint: '$unitCount handset'
                      '${unitCount == 1 ? '' : 's'} acquired',
                  color: AppColors.warning,
                  icon: Icons.payments_outlined,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: AdminFigureTile(
                  label: 'Average cost',
                  value: unitCount == 0 ? 0 : totalPurchaseValue / unitCount,
                  hint: 'Per handset',
                  color: AppColors.info,
                  icon: Icons.calculate_outlined,
                ),
              ),
            ],
          ),
          if (bySeller.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(
              'BY SOURCE',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.6,
                color: theme.colorScheme.onSurface.withValues(alpha: .45),
              ),
            ),
            const SizedBox(height: 10),
            for (final entry in bySeller.entries.take(6))
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            entry.key,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Text(
                          Formatters.money(entry.value),
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(3),
                      child: LinearProgressIndicator(
                        value: maxValue <= 0
                            ? 0
                            : (entry.value / maxValue).clamp(0.0, 1.0),
                        minHeight: 6,
                        backgroundColor:
                            theme.colorScheme.surfaceContainerHighest,
                        valueColor: const AlwaysStoppedAnimation<Color>(
                          AppColors.warning,
                        ),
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
