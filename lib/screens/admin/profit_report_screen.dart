import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/admin_provider.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_colors.dart';
import '../../utils/date_utils.dart';
import '../../utils/formatters.dart';
import '../../widgets/admin/profit_card.dart';
import '../../widgets/admin/stock_value_card.dart' show AdminFigureTile;
import '../../widgets/common/empty_state.dart';
import 'admin_report_scaffold.dart';
import 'date_range_selector.dart';

/// Profit for every handset sold in the period.
///
/// The per-handset table is the point: an aggregate margin hides the
/// individual phone bought at the wrong price, and that is exactly what
/// the shopkeeper needs to find.
class ProfitReportScreen extends StatelessWidget {
  const ProfitReportScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final admin = context.watch<AdminProvider>();

    return AdminReportScaffold(
      title: 'Profit Report',
      subtitle: admin.range.label,
      icon: Icons.savings_outlined,
      selector: DateRangeSelector(
        preset: admin.preset,
        customRange: admin.customRange,
        onPresetChanged: admin.setPreset,
        onCustomRange: admin.setCustomRange,
      ),
      children: [
        ProfitBreakdownCard(summary: admin.summary),
        const SizedBox(height: 16),
        _perMobileTable(context, admin),
      ],
    );
  }

  Widget _perMobileTable(BuildContext context, AdminProvider admin) {
    final lines = admin.profitPerMobile;

    if (lines.isEmpty) {
      return const SectionCard(
        title: 'Profit per Mobile',
        icon: Icons.list_alt_outlined,
        child: EmptyState(
          icon: Icons.receipt_long_outlined,
          title: 'No handsets sold in this period',
          message: 'Choose a wider date range to see individual sales.',
          compact: true,
        ),
      );
    }

    final best = lines.first;
    final worst = lines.last;

    return SectionCard(
      title: 'Profit per Mobile',
      subtitle: '${lines.length} handset'
          '${lines.length == 1 ? '' : 's'}, most profitable first',
      icon: Icons.list_alt_outlined,
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 4),
            child: Row(
              children: [
                Expanded(
                  child: AdminFigureTile(
                    label: 'Best sale',
                    value: best.profit,
                    hint: '${best.deviceName} · ${best.internalId}',
                    color: AppColors.success,
                    icon: Icons.arrow_upward,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: AdminFigureTile(
                    label: 'Lowest sale',
                    value: worst.profit,
                    hint: '${worst.deviceName} · ${worst.internalId}',
                    color: worst.profit < 0
                        ? AppColors.danger
                        : AppColors.warning,
                    icon: Icons.arrow_downward,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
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
                  DataColumn(label: Text('SOLD')),
                  DataColumn(label: Text('BILL')),
                  DataColumn(label: Text('COST'), numeric: true),
                  DataColumn(label: Text('SOLD FOR'), numeric: true),
                  DataColumn(label: Text('PROFIT'), numeric: true),
                  DataColumn(label: Text('MARGIN'), numeric: true),
                ],
                rows: [
                  for (final line in lines)
                    DataRow(
                      onSelectChanged: (_) => Navigator.pushNamed(
                        context,
                        AppRoutes.mobileDetails,
                        arguments: line.internalId,
                      ),
                      cells: [
                        DataCell(
                          Text(
                            line.internalId,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                        DataCell(Text(line.deviceName)),
                        DataCell(
                          Text(
                            line.soldDate == null
                                ? '—'
                                : AppDateUtils.formatShort(line.soldDate!),
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                        DataCell(
                          Text(
                            line.billNumber ?? '—',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                        DataCell(
                          Text(Formatters.money(line.purchasePrice)),
                        ),
                        DataCell(Text(Formatters.money(line.soldPrice))),
                        DataCell(
                          Text(
                            Formatters.money(line.profit),
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: line.profit < 0
                                  ? AppColors.danger
                                  : AppColors.success,
                            ),
                          ),
                        ),
                        DataCell(
                          Text(
                            Formatters.percent(line.marginPercent),
                            style: TextStyle(
                              color: line.profit < 0
                                  ? AppColors.danger
                                  : null,
                            ),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
