import 'package:flutter/material.dart';

import '../../models/mobile.dart';
import '../../services/admin/profit_calculation_service.dart';
import '../../theme/app_colors.dart';
import '../../utils/formatters.dart';
import '../common/empty_state.dart';
import '../mobile/mobile_status_badge.dart';

/// Valuation of the stock currently on the shelf.
///
/// Shows cost and retail side by side, because the gap between them is
/// the number that matters: it is the profit still locked up in unsold
/// inventory, and it is only real if the stock actually sells.
///
/// Sold handsets are excluded — their money has already been counted as
/// revenue, and including them would double-count the business.
class StockValueCard extends StatelessWidget {
  final StockValuation valuation;

  const StockValueCard({super.key, required this.valuation});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (valuation.unitCount == 0) {
      return const SectionCard(
        title: 'Stock Valuation',
        icon: Icons.account_balance_outlined,
        child: EmptyState(
          icon: Icons.inventory_2_outlined,
          title: 'No stock on hand',
          message: 'Add handsets to see their valuation here.',
          compact: true,
        ),
      );
    }

    return SectionCard(
      title: 'Stock Valuation',
      subtitle: '${valuation.unitCount} handset'
          '${valuation.unitCount == 1 ? '' : 's'} on hand',
      icon: Icons.account_balance_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: AdminFigureTile(
                  label: 'Purchase value',
                  value: valuation.purchaseValue,
                  hint: 'Cash tied up in stock',
                  color: AppColors.warning,
                  icon: Icons.shopping_cart_outlined,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: AdminFigureTile(
                  label: 'Retail value',
                  value: valuation.retailValue,
                  hint: 'At current listed prices',
                  color: AppColors.info,
                  icon: Icons.sell_outlined,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: AppColors.success.withValues(alpha: .08),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: AppColors.success.withValues(alpha: .25),
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.trending_up,
                  size: 17,
                  color: AppColors.success,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'Potential profit',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        'If everything sells at the listed price',
                        style: TextStyle(
                          fontSize: 10.5,
                          color: theme.colorScheme.onSurface
                              .withValues(alpha: .5),
                        ),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      Formatters.money(valuation.potentialProfit),
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: AppColors.success,
                      ),
                    ),
                    Text(
                      '${valuation.potentialMarginPercent.toStringAsFixed(1)}'
                      '% margin',
                      style: TextStyle(
                        fontSize: 10.5,
                        color: theme.colorScheme.onSurface
                            .withValues(alpha: .5),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: AdminMiniStat(
                  label: 'Average cost per handset',
                  value: Formatters.money(valuation.averageCostPerUnit),
                ),
              ),
              Expanded(
                child: AdminMiniStat(
                  label: 'Available to sell',
                  value:
                      '${valuation.countByStatus[MobileStatus.inStock] ?? 0}',
                ),
              ),
            ],
          ),
          if (valuation.countByStatus.length > 1) ...[
            const SizedBox(height: 12),
            const Divider(),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final entry in valuation.countByStatus.entries)
                  if (entry.value > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: entry.key.color.withValues(alpha: .09),
                        borderRadius: BorderRadius.circular(5),
                        border: Border.all(
                          color: entry.key.color.withValues(alpha: .25),
                        ),
                      ),
                      child: Text(
                        '${entry.key.label}  ${entry.value}',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: entry.key.color,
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

/// A labelled money figure in a tinted box.
///
/// Public rather than private because `purchase_value_card.dart` uses
/// the same tile, and two copies would drift apart.
class AdminFigureTile extends StatelessWidget {
  final String label;
  final double value;
  final String hint;
  final Color color;
  final IconData icon;

  const AdminFigureTile({
    super.key,
    required this.label,
    required this.value,
    required this.hint,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .06),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: .18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(icon, size: 13, color: color),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.3,
                    color: color,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              Formatters.money(value),
              style: const TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            hint,
            style: TextStyle(
              fontSize: 10,
              color: theme.colorScheme.onSurface.withValues(alpha: .45),
            ),
          ),
        ],
      ),
    );
  }
}

/// A small label/value pair used under the figure tiles.
class AdminMiniStat extends StatelessWidget {
  final String label;
  final String value;

  const AdminMiniStat({
    super.key,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 10.5,
            color: theme.colorScheme.onSurface.withValues(alpha: .5),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}
