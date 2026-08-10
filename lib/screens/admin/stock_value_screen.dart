import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/mobile.dart';
import '../../providers/admin_provider.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_colors.dart';
import '../../utils/date_utils.dart';
import '../../utils/formatters.dart';
import '../../widgets/admin/stock_value_card.dart';
import '../../widgets/common/empty_state.dart';
import '../../widgets/dashboard/sales_chart.dart';
import '../../widgets/mobile/mobile_status_badge.dart';
import 'admin_report_scaffold.dart';
import 'date_range_selector.dart';

/// What the unsold stock is worth.
///
/// Stock valuation is a snapshot of *now*, not of a period, so the date
/// selector does not change the headline figures — that is stated on the
/// screen rather than left to surprise the reader.
///
/// The ageing table is the part with teeth: it lists handsets whose money
/// has been sitting on a shelf longest, which is usually where a
/// second-hand shop's working capital quietly disappears.
class StockValueScreen extends StatelessWidget {
  const StockValueScreen({super.key});

  static const int _ageThresholdDays = 60;

  @override
  Widget build(BuildContext context) {
    final admin = context.watch<AdminProvider>();

    return AdminReportScaffold(
      title: 'Stock Valuation',
      subtitle: 'Current stock on hand — a snapshot of right now',
      icon: Icons.account_balance_outlined,
      selector: DateRangeSelector(
        preset: admin.preset,
        customRange: admin.customRange,
        onPresetChanged: admin.setPreset,
        onCustomRange: admin.setCustomRange,
      ),
      children: [
        _snapshotNote(context),
        const SizedBox(height: 16),
        StockValueCard(valuation: admin.stockValuation),
        const SizedBox(height: 16),
        BreakdownChart(
          data: admin.stockValuation.purchaseValueByBrand,
          title: 'Stock Value by Brand',
          subtitle: 'Purchase cost of unsold handsets',
          showMoney: true,
          icon: Icons.business_outlined,
          maxItems: 8,
        ),
        const SizedBox(height: 16),
        _agedStock(context, admin),
        const SizedBox(height: 16),
        _fullStockTable(context, admin),
      ],
    );
  }

  Widget _snapshotNote(BuildContext context) {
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
              'Valuation always reflects the stock you hold right now, '
              'so the date range above does not change these figures. '
              'Sold handsets are excluded — their value has already been '
              'counted as revenue.',
              style: TextStyle(
                fontSize: 12,
                height: 1.5,
                color: theme.colorScheme.onSurface.withValues(alpha: .7),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _agedStock(BuildContext context, AdminProvider admin) {
    final aged = admin.agedStock(thresholdDays: _ageThresholdDays);

    if (aged.isEmpty) {
      return const SectionCard(
        title: 'Ageing Stock',
        subtitle: 'Handsets held over 60 days',
        icon: Icons.hourglass_bottom_outlined,
        child: EmptyState(
          icon: Icons.check_circle_outline,
          title: 'Nothing is sitting too long',
          message: 'Every handset in stock was acquired within the last '
              '60 days.',
          compact: true,
        ),
      );
    }

    final tiedUp =
        aged.fold<double>(0, (sum, m) => sum + m.purchasePrice);

    return SectionCard(
      title: 'Ageing Stock',
      subtitle: '${aged.length} handset'
          '${aged.length == 1 ? '' : 's'} held over '
          '$_ageThresholdDays days · '
          '${Formatters.money(tiedUp)} tied up',
      icon: Icons.hourglass_bottom_outlined,
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (var i = 0; i < aged.length && i < 12; i++) ...[
            if (i > 0) const Divider(height: 1, indent: 18),
            _agedRow(context, aged[i]),
          ],
          if (aged.length > 12)
            Padding(
              padding: const EdgeInsets.all(14),
              child: Text(
                'and ${aged.length - 12} more…',
                style: TextStyle(
                  fontSize: 12,
                  fontStyle: FontStyle.italic,
                  color: Theme.of(context)
                      .colorScheme
                      .onSurface
                      .withValues(alpha: .5),
                ),
              ),
            ),
          const SizedBox(height: 6),
        ],
      ),
    );
  }

  Widget _agedRow(BuildContext context, Mobile mobile) {
    final theme = Theme.of(context);
    final days = DateTime.now().difference(mobile.purchaseDate).inDays;

    return InkWell(
      onTap: () => Navigator.pushNamed(
        context,
        AppRoutes.mobileDetails,
        arguments: mobile.internalId,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        child: Row(
          children: [
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.warning.withValues(alpha: .12),
                borderRadius: BorderRadius.circular(5),
              ),
              child: Text(
                '$days d',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: AppColors.warning,
                ),
              ),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    mobile.displayName,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    '${mobile.internalId} · bought '
                    '${AppDateUtils.formatDate(mobile.purchaseDate)}',
                    style: TextStyle(
                      fontSize: 11,
                      color: theme.colorScheme.onSurface
                          .withValues(alpha: .52),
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
                  'Cost ${Formatters.money(mobile.purchasePrice)}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  'Listed ${Formatters.money(mobile.sellingPrice)}',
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
    );
  }

  Widget _fullStockTable(BuildContext context, AdminProvider admin) {
    final stock = admin.stockOnHand;

    if (stock.isEmpty) {
      return const SectionCard(
        title: 'All Stock on Hand',
        icon: Icons.list_alt_outlined,
        child: EmptyState(
          icon: Icons.inventory_2_outlined,
          title: 'No stock on hand',
          compact: true,
        ),
      );
    }

    final sorted = List<Mobile>.from(stock)
      ..sort((a, b) => b.purchasePrice.compareTo(a.purchasePrice));

    return SectionCard(
      title: 'All Stock on Hand',
      subtitle: '${sorted.length} handset'
          '${sorted.length == 1 ? '' : 's'}, highest cost first',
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
              DataColumn(label: Text('STATUS')),
              DataColumn(label: Text('ACQUIRED')),
              DataColumn(label: Text('COST'), numeric: true),
              DataColumn(label: Text('LISTED AT'), numeric: true),
              DataColumn(label: Text('POTENTIAL'), numeric: true),
            ],
            rows: [
              for (final mobile in sorted)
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
                      MobileStatusBadge(
                        status: mobile.status,
                        compact: true,
                      ),
                    ),
                    DataCell(
                      Text(
                        AppDateUtils.formatShort(mobile.purchaseDate),
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                    DataCell(
                      Text(Formatters.money(mobile.purchasePrice)),
                    ),
                    DataCell(
                      Text(Formatters.money(mobile.sellingPrice)),
                    ),
                    DataCell(
                      Text(
                        Formatters.money(mobile.expectedProfit),
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: mobile.expectedProfit < 0
                              ? AppColors.danger
                              : AppColors.success,
                        ),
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
