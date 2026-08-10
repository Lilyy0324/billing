import 'package:flutter/material.dart';

import '../../models/bill.dart';
import '../../utils/date_utils.dart';
import '../../utils/formatters.dart';
import '../common/empty_state.dart';

/// Recent sales, newest first.
///
/// Shows the sale amount — money the staff member handled — but never
/// the margin on it.
class RecentSalesCard extends StatelessWidget {
  final List<Bill> bills;
  final void Function(Bill bill)? onBillTap;
  final VoidCallback? onViewAll;
  final int maxItems;

  const RecentSalesCard({
    super.key,
    required this.bills,
    this.onBillTap,
    this.onViewAll,
    this.maxItems = 6,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final visible = bills.take(maxItems).toList();

    return SectionCard(
      title: 'Recent Sales',
      icon: Icons.receipt_long_outlined,
      padding: EdgeInsets.zero,
      actions: [
        if (onViewAll != null)
          TextButton(
            onPressed: onViewAll,
            child: const Text('View all'),
          ),
      ],
      child: visible.isEmpty
          ? const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: EmptyState(
                icon: Icons.receipt_long_outlined,
                title: 'No sales yet',
                message: 'Completed bills will appear here.',
                compact: true,
              ),
            )
          : Column(
              children: [
                for (var i = 0; i < visible.length; i++) ...[
                  if (i > 0) const Divider(height: 1, indent: 16),
                  InkWell(
                    onTap: onBillTap == null
                        ? null
                        : () => onBillTap!(visible[i]),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 12,
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.primary
                                  .withValues(alpha: .09),
                              borderRadius: BorderRadius.circular(7),
                            ),
                            child: Icon(
                              Icons.receipt_outlined,
                              size: 15,
                              color: theme.colorScheme.primary,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      visible[i].billNumber,
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        fontFeatures: [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      '${visible[i].itemCount} '
                                      'item${visible[i].itemCount == 1
                                          ? ''
                                          : 's'}',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: theme.colorScheme.onSurface
                                            .withValues(alpha: .45),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  [
                                    visible[i].hasCustomer
                                        ? visible[i].customerName
                                        : 'Walk-in',
                                    AppDateUtils.relative(
                                      visible[i].dateTime,
                                    ),
                                  ].join(' · '),
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: theme.colorScheme.onSurface
                                        .withValues(alpha: .55),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            Formatters.money(visible[i].grandTotal),
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 6),
              ],
            ),
    );
  }
}
