import 'package:flutter/material.dart';

import '../../models/mobile.dart';
import '../../models/stock_transaction.dart';
import '../../theme/app_colors.dart';
import '../../utils/date_utils.dart';
import '../../utils/formatters.dart';
import '../common/empty_state.dart';
import '../mobile/mobile_status_badge.dart';

/// Stock activity feed.
///
/// Reads from the stock transaction log, so it covers everything that
/// happened to inventory — additions, edits, reservations, service, QR
/// reprints — not only sales.
///
/// The [amount] recorded on a transaction is **not** rendered: added
/// events carry the purchase price, which is admin-only.
class RecentTransactionsCard extends StatelessWidget {
  final List<StockTransaction> transactions;
  final void Function(String internalId)? onTap;
  final int maxItems;

  const RecentTransactionsCard({
    super.key,
    required this.transactions,
    this.onTap,
    this.maxItems = 8,
  });

  @override
  Widget build(BuildContext context) {
    final visible = transactions.take(maxItems).toList();

    return SectionCard(
      title: 'Recent Activity',
      icon: Icons.history,
      padding: EdgeInsets.zero,
      child: visible.isEmpty
          ? const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: EmptyState(
                icon: Icons.history,
                title: 'No activity yet',
                message: 'Stock changes will be logged here.',
                compact: true,
              ),
            )
          : Column(
              children: [
                for (var i = 0; i < visible.length; i++) ...[
                  if (i > 0) const Divider(height: 1, indent: 16),
                  _TransactionRow(
                    transaction: visible[i],
                    onTap: onTap == null
                        ? null
                        : () => onTap!(visible[i].mobileInternalId),
                  ),
                ],
                const SizedBox(height: 6),
              ],
            ),
    );
  }
}

class _TransactionRow extends StatelessWidget {
  final StockTransaction transaction;
  final VoidCallback? onTap;

  const _TransactionRow({required this.transaction, this.onTap});

  ({IconData icon, Color color}) get _style => switch (transaction.type) {
        StockTransactionType.added => (
            icon: Icons.add_circle_outline,
            color: AppColors.success,
          ),
        StockTransactionType.sold => (
            icon: Icons.shopping_bag_outlined,
            color: AppColors.statusSold,
          ),
        StockTransactionType.reserved => (
            icon: Icons.bookmark_outline,
            color: AppColors.statusReserved,
          ),
        StockTransactionType.unreserved => (
            icon: Icons.bookmark_remove_outlined,
            color: AppColors.textSecondary,
          ),
        StockTransactionType.returned => (
            icon: Icons.undo_rounded,
            color: AppColors.statusReturned,
          ),
        StockTransactionType.sentToService => (
            icon: Icons.build_outlined,
            color: AppColors.statusService,
          ),
        StockTransactionType.backFromService => (
            icon: Icons.build_circle_outlined,
            color: AppColors.success,
          ),
        StockTransactionType.qrPrinted => (
            icon: Icons.qr_code_2,
            color: AppColors.info,
          ),
        StockTransactionType.edited => (
            icon: Icons.edit_outlined,
            color: AppColors.textSecondary,
          ),
        StockTransactionType.removed => (
            icon: Icons.delete_outline,
            color: AppColors.danger,
          ),
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = _style;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: style.color.withValues(alpha: .1),
                borderRadius: BorderRadius.circular(7),
              ),
              child: Icon(style.icon, size: 14, color: style.color),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          transaction.type.label,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (transaction.toStatus != null) ...[
                        const SizedBox(width: 8),
                        MobileStatusBadge(
                          status: transaction.toStatus!,
                          compact: true,
                          showIcon: false,
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    [
                      transaction.mobileInternalId,
                      if (transaction.deviceName.trim().isNotEmpty)
                        transaction.deviceName,
                      if (transaction.billNumber != null)
                        transaction.billNumber!,
                    ].join(' · '),
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: theme.colorScheme.onSurface
                          .withValues(alpha: .55),
                    ),
                  ),
                  if (transaction.note != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      transaction.note!,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        fontStyle: FontStyle.italic,
                        color: theme.colorScheme.onSurface
                            .withValues(alpha: .45),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 10),
            Text(
              AppDateUtils.relative(transaction.timestamp),
              style: TextStyle(
                fontSize: 10.5,
                color: theme.colorScheme.onSurface.withValues(alpha: .42),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Recently added stock.
class RecentStockCard extends StatelessWidget {
  final List<Mobile> mobiles;
  final void Function(Mobile mobile)? onTap;
  final VoidCallback? onViewAll;
  final int maxItems;

  const RecentStockCard({
    super.key,
    required this.mobiles,
    this.onTap,
    this.onViewAll,
    this.maxItems = 6,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final visible = mobiles.take(maxItems).toList();

    return SectionCard(
      title: 'Recently Added',
      icon: Icons.add_box_outlined,
      padding: EdgeInsets.zero,
      actions: [
        if (onViewAll != null)
          TextButton(onPressed: onViewAll, child: const Text('View all')),
      ],
      child: visible.isEmpty
          ? const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: EmptyState(
                icon: Icons.smartphone_outlined,
                title: 'No stock yet',
                message: 'Newly added handsets will appear here.',
                compact: true,
              ),
            )
          : Column(
              children: [
                for (var i = 0; i < visible.length; i++) ...[
                  if (i > 0) const Divider(height: 1, indent: 16),
                  InkWell(
                    onTap: onTap == null ? null : () => onTap!(visible[i]),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 11,
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(7),
                            decoration: BoxDecoration(
                              color: visible[i]
                                  .status
                                  .color
                                  .withValues(alpha: .1),
                              borderRadius: BorderRadius.circular(7),
                            ),
                            child: Icon(
                              Icons.smartphone,
                              size: 14,
                              color: visible[i].status.color,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  visible[i].shortName,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${visible[i].internalId} · '
                                  '${AppDateUtils.relative(
                                    visible[i].createdAt,
                                  )}',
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
                            Formatters.money(visible[i].sellingPrice),
                            style: const TextStyle(
                              fontSize: 12.5,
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
