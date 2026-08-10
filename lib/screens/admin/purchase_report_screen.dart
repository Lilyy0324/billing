import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/mobile.dart';
import '../../providers/admin_provider.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_colors.dart';
import '../../utils/date_utils.dart';
import '../../utils/formatters.dart';
import '../../widgets/admin/purchase_value_card.dart';
import '../../widgets/common/empty_state.dart';
import '../../widgets/mobile/mobile_status_badge.dart';
import 'admin_report_scaffold.dart';
import 'date_range_selector.dart';

/// What was bought in the period, and from whom.
///
/// Counts handsets by **purchase date**, not sale date — so it answers
/// "how much cash went out on stock this month", which is a different
/// question from cost-of-goods-sold on the profit report. A handset
/// bought in March and sold in May appears on March's purchase report and
/// May's profit report.
class PurchaseReportScreen extends StatelessWidget {
  const PurchaseReportScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final admin = context.watch<AdminProvider>();

    return AdminReportScaffold(
      title: 'Purchase Report',
      subtitle: admin.range.label,
      icon: Icons.shopping_cart_outlined,
      selector: DateRangeSelector(
        preset: admin.preset,
        customRange: admin.customRange,
        onPresetChanged: admin.setPreset,
        onCustomRange: admin.setCustomRange,
      ),
      children: [
        PurchaseValueCard(
          totalPurchaseValue: admin.purchaseValue,
          unitCount: admin.purchasesInRange.length,
          bySeller: admin.purchaseBySeller,
          periodLabel: admin.range.label,
        ),
        const SizedBox(height: 16),
        _explainer(context),
        const SizedBox(height: 16),
        _table(context, admin),
      ],
    );
  }

  Widget _explainer(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.info.withValues(alpha: .07),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.info.withValues(alpha: .22)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline, size: 16, color: AppColors.info),
          const SizedBox(width: 11),
          Expanded(
            child: Text(
              'This report counts handsets by the date you bought them, '
              'whether or not they have sold. The Profit Report counts '
              'the cost of handsets that actually sold in the period — '
              'the two figures will differ, and that is expected.',
              style: TextStyle(
                fontSize: 12,
                height: 1.5,
                color:
                    theme.colorScheme.onSurface.withValues(alpha: .7),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _table(BuildContext context, AdminProvider admin) {
    final purchases = admin.purchasesInRange;

    if (purchases.isEmpty) {
      return const SectionCard(
        title: 'Handsets Purchased',
        icon: Icons.list_alt_outlined,
        child: EmptyState(
          icon: Icons.shopping_cart_outlined,
          title: 'No purchases in this period',
          message: 'Choose a wider date range to see stock intake.',
          compact: true,
        ),
      );
    }

    final soldCount = purchases.where((m) => m.isSold).length;

    return SectionCard(
      title: 'Handsets Purchased',
      subtitle: '${purchases.length} acquired · $soldCount since sold',
      icon: Icons.list_alt_outlined,
      padding: EdgeInsets.zero,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minWidth: MediaQuery.of(context).size.width - 320,
          ),
          child: DataTable(
            showCheckboxColumn: false,
            columns: const [
              DataColumn(label: Text('INTERNAL ID')),
              DataColumn(label: Text('DEVICE')),
              DataColumn(label: Text('PURCHASED')),
              DataColumn(label: Text('SOURCE')),
              DataColumn(label: Text('COST'), numeric: true),
              DataColumn(label: Text('LISTED AT'), numeric: true),
              DataColumn(label: Text('STATUS')),
              DataColumn(label: Text('DAYS HELD'), numeric: true),
            ],
            rows: [
              for (final mobile in purchases)
                DataRow(
                  onSelectChanged: (_) => Navigator.pushNamed(
                    context,
                    AppRoutes.mobileDetails,
                    arguments: mobile.internalId,
                  ),
                  cells: [
                    DataCell(
                      Text(
                        mobile.internalId,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                    DataCell(Text(mobile.displayName)),
                    DataCell(
                      Text(
                        AppDateUtils.formatShort(mobile.purchaseDate),
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                    DataCell(
                      Text(
                        Formatters.orDash(mobile.sellerSource),
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                    DataCell(
                      Text(
                        Formatters.money(mobile.purchasePrice),
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    DataCell(
                      Text(Formatters.money(mobile.sellingPrice)),
                    ),
                    DataCell(
                      MobileStatusBadge(
                        status: mobile.status,
                        compact: true,
                      ),
                    ),
                    DataCell(_daysHeld(context, mobile)),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// How long the shop's money has been tied up in this handset.
  /// Highlighted once it passes two months, which is the point at which
  /// a second-hand phone usually needs re-pricing.
  Widget _daysHeld(BuildContext context, Mobile mobile) {
    final endDate = mobile.soldDate ?? DateTime.now();
    final days = endDate.difference(mobile.purchaseDate).inDays;
    final isStale = !mobile.isSold && days >= 60;

    return Text(
      '$days',
      style: TextStyle(
        fontWeight: isStale ? FontWeight.w700 : FontWeight.w400,
        color: isStale ? AppColors.warning : null,
      ),
    );
  }
}
