import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/admin_provider.dart';
import '../../providers/customer_provider.dart';
import '../../theme/app_colors.dart';
import '../../utils/formatters.dart';
import '../../widgets/admin/admin_card.dart';
import '../../widgets/common/empty_state.dart';
import '../../widgets/dashboard/sales_chart.dart';
import 'admin_report_scaffold.dart';
import 'date_range_selector.dart';

/// Sales trends for the period.
///
/// Answers the questions a shopkeeper asks at month end: is business up
/// or down, which brands actually move, how are people paying, and who
/// spends the most.
class SalesAnalysisScreen extends StatelessWidget {
  const SalesAnalysisScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final admin = context.watch<AdminProvider>();

    return AdminReportScaffold(
      title: 'Sales Analysis',
      subtitle: admin.range.label,
      icon: Icons.insights_outlined,
      selector: DateRangeSelector(
        preset: admin.preset,
        customRange: admin.customRange,
        onPresetChanged: admin.setPreset,
        onCustomRange: admin.setCustomRange,
      ),
      children: [
        _summaryTiles(admin),
        const SizedBox(height: 16),
        TrendLineChart(
          data: admin.salesByDay,
          title: 'Sales Trend',
          subtitle: admin.range.label,
          color: AppColors.info,
        ),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth > 1050;
            final brands = BreakdownChart(
              data: admin.unitsByBrand,
              title: 'Handsets Sold by Brand',
              subtitle: 'Units, not value',
              icon: Icons.business_outlined,
              maxItems: 8,
            );
            final payments = BreakdownChart(
              data: admin.revenueByPaymentMethod,
              title: 'Revenue by Payment Method',
              subtitle: admin.range.label,
              showMoney: true,
              icon: Icons.account_balance_wallet_outlined,
            );

            if (!isWide) {
              return Column(
                children: [brands, const SizedBox(height: 16), payments],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: brands),
                const SizedBox(width: 16),
                Expanded(child: payments),
              ],
            );
          },
        ),
        const SizedBox(height: 16),
        _topCustomers(context),
      ],
    );
  }

  Widget _summaryTiles(AdminProvider admin) {
    final summary = admin.summary;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: AdminMetricCard(
            label: 'Revenue',
            amount: summary.totalSales,
            icon: Icons.payments_outlined,
            color: AppColors.info,
            subtitle: '${summary.billCount} bills',
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: AdminMetricCard(
            label: 'Average Sale',
            amount: summary.averageSaleValue,
            icon: Icons.smartphone_outlined,
            color: AppColors.primary,
            subtitle: 'Per handset sold',
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: AdminMetricCard(
            label: 'Average Bill',
            amount: summary.averageBillValue,
            icon: Icons.receipt_long_outlined,
            color: AppColors.accent,
            subtitle: 'Per transaction',
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: AdminMetricCard(
            label: 'Discounts Given',
            amount: summary.totalDiscountGiven,
            icon: Icons.discount_outlined,
            color: AppColors.warning,
            subtitle: 'Total reduction in this period',
          ),
        ),
      ],
    );
  }

  Widget _topCustomers(BuildContext context) {
    final theme = Theme.of(context);
    final customers = context.watch<CustomerProvider>().allCustomers
        .where((c) => c.totalPurchases > 0)
        .toList()
      ..sort((a, b) => b.totalPurchases.compareTo(a.totalPurchases));

    if (customers.isEmpty) {
      return const SectionCard(
        title: 'Top Customers',
        icon: Icons.people_outline,
        child: EmptyState(
          icon: Icons.people_outline,
          title: 'No customer purchases recorded',
          message: 'Bills linked to a customer will build this list.',
          compact: true,
        ),
      );
    }

    final top = customers.take(10).toList();

    return SectionCard(
      title: 'Top Customers',
      subtitle: 'By lifetime spend, all time',
      icon: Icons.people_outline,
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (var i = 0; i < top.length; i++) ...[
            if (i > 0) const Divider(height: 1, indent: 18),
            Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
              child: Row(
                children: [
                  SizedBox(
                    width: 22,
                    child: Text(
                      '${i + 1}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: theme.colorScheme.onSurface
                            .withValues(alpha: .4),
                      ),
                    ),
                  ),
                  CircleAvatar(
                    radius: 13,
                    backgroundColor:
                        theme.colorScheme.primary.withValues(alpha: .1),
                    child: Text(
                      top[i].initial,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          top[i].name,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          '${top[i].purchaseCount} purchase'
                          '${top[i].purchaseCount == 1 ? '' : 's'}'
                          '${top[i].phone.trim().isEmpty
                              ? ''
                              : ' · ${top[i].phone}'}',
                          style: TextStyle(
                            fontSize: 11,
                            color: theme.colorScheme.onSurface
                                .withValues(alpha: .52),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    Formatters.money(top[i].totalPurchases),
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 6),
        ],
      ),
    );
  }
}
