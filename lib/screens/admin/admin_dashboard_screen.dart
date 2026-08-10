import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/admin_provider.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_colors.dart';
import '../../utils/formatters.dart';
import '../../widgets/admin/admin_card.dart';
import '../../widgets/admin/profit_card.dart';
import '../../widgets/admin/purchase_value_card.dart';
import '../../widgets/admin/stock_value_card.dart';
import '../../widgets/common/app_button.dart';
import '../../widgets/dashboard/dashboard_card.dart';
import '../../widgets/dashboard/sales_chart.dart';
import 'date_range_selector.dart';

/// The admin dashboard.
///
/// This is the only place the shop's money is shown in full: total sales,
/// profit, purchase value and current stock value. It renders solely
/// while [AdminProvider.isUnlocked], and every figure comes from getters
/// on that provider which return zero when locked — so the gate holds
/// even if this widget were somehow built without it.
class AdminDashboardScreen extends StatelessWidget {
  final bool embedded;

  const AdminDashboardScreen({super.key, this.embedded = false});

  @override
  Widget build(BuildContext context) {
    final admin = context.watch<AdminProvider>();

    // Defence in depth: the gate widget already prevents this, but a
    // direct route push must not slip past.
    if (!admin.isUnlocked) {
      return Scaffold(
        appBar: embedded ? null : AppBar(title: const Text('Admin')),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.lock_outline, size: 38),
                SizedBox(height: 14),
                Text(
                  'The admin area is locked.',
                  style: TextStyle(fontSize: 14),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final body = ListView(
      padding: const EdgeInsets.all(22),
      children: [
        AdminModeBanner(
          onLock: () => admin.lock(),
          warning: admin.isUsingDefaultPassword
              ? 'You are still using the password generated on first '
                  'run. Change it in Admin Settings.'
              : null,
        ),
        const SizedBox(height: 18),
        _header(context, admin),
        const SizedBox(height: 18),
        _headlineTiles(admin),
        const SizedBox(height: 18),
        LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth > 1050;
            final profit = ProfitBreakdownCard(summary: admin.summary);
            final stock = StockValueCard(valuation: admin.stockValuation);

            if (!isWide) {
              return Column(
                children: [profit, const SizedBox(height: 16), stock],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: profit),
                const SizedBox(width: 16),
                Expanded(child: stock),
              ],
            );
          },
        ),
        const SizedBox(height: 16),
        TrendLineChart(
          data: admin.profitByDay,
          title: 'Profit Trend',
          subtitle: admin.range.label,
          color: AppColors.success,
        ),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth > 1050;
            final purchases = PurchaseValueCard(
              totalPurchaseValue: admin.purchaseValue,
              unitCount: admin.purchasesInRange.length,
              bySeller: admin.purchaseBySeller,
              periodLabel: admin.range.label,
            );
            final brands = BreakdownChart(
              data: admin.profitByBrand,
              title: 'Profit by Brand',
              subtitle: admin.range.label,
              showMoney: true,
              icon: Icons.business_outlined,
            );

            if (!isWide) {
              return Column(
                children: [purchases, const SizedBox(height: 16), brands],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: purchases),
                const SizedBox(width: 16),
                Expanded(child: brands),
              ],
            );
          },
        ),
        const SizedBox(height: 18),
        _reportLinks(context),
        const SizedBox(height: 24),
      ],
    );

    if (embedded) {
      return Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        body: body,
      );
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Admin Dashboard')),
      body: body,
    );
  }

  Widget _header(BuildContext context, AdminProvider admin) {
    final theme = Theme.of(context);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Financial Overview',
                style: TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                admin.range.label,
                style: TextStyle(
                  fontSize: 12.5,
                  color:
                      theme.colorScheme.onSurface.withValues(alpha: .55),
                ),
              ),
            ],
          ),
        ),
        DateRangeSelector(
          preset: admin.preset,
          customRange: admin.customRange,
          onPresetChanged: admin.setPreset,
          onCustomRange: admin.setCustomRange,
        ),
        const SizedBox(width: 10),
        AppButton.secondary(
          text: 'Refresh',
          icon: Icons.refresh,
          size: AppButtonSize.small,
          onPressed: admin.refresh,
        ),
      ],
    );
  }

  Widget _headlineTiles(AdminProvider admin) => DashboardCardGrid(
        minCardWidth: 250,
        cards: [
          AdminMetricCard(
            label: 'Total Sales',
            amount: admin.totalSales,
            icon: Icons.trending_up,
            color: AppColors.info,
            subtitle: '${admin.summary.billCount} bills · '
                '${admin.unitsSold} handsets',
            secondaryLabel: 'Average bill',
            secondaryValue:
                Formatters.money(admin.summary.averageBillValue),
          ),
          AdminMetricCard(
            label: 'Total Profit',
            amount: admin.totalProfit,
            icon: Icons.savings_outlined,
            color: AppColors.success,
            subtitle: 'After cost of handsets, before tax',
            secondaryLabel: 'Margin',
            secondaryValue: Formatters.percent(admin.marginPercent),
          ),
          AdminMetricCard(
            label: 'Purchase Value',
            amount: admin.purchaseValue,
            icon: Icons.shopping_cart_outlined,
            color: AppColors.warning,
            subtitle: 'Spent on stock in this period',
            secondaryLabel: 'Handsets bought',
            secondaryValue: '${admin.purchasesInRange.length}',
          ),
          AdminMetricCard(
            label: 'Current Stock Value',
            amount: admin.currentStockValue,
            icon: Icons.inventory_2_outlined,
            color: AppColors.accent,
            subtitle: 'Cost of unsold handsets on hand',
            secondaryLabel: 'Retail value',
            secondaryValue:
                Formatters.money(admin.currentStockRetailValue),
          ),
          AdminMetricCard(
            label: 'Profit per Handset',
            amount: admin.averageProfitPerUnit,
            icon: Icons.smartphone_outlined,
            color: AppColors.primary,
            subtitle: 'Average across this period',
            secondaryLabel: 'Avg days to sell',
            secondaryValue:
                '${admin.averageDaysToSell.toStringAsFixed(0)} days',
          ),
        ],
      );

  Widget _reportLinks(BuildContext context) {
    const links = [
      (
        'Profit Report',
        'Profit for every handset sold',
        Icons.savings_outlined,
        AppRoutes.profitReport,
      ),
      (
        'Purchase Report',
        'What was bought, and from whom',
        Icons.shopping_cart_outlined,
        AppRoutes.purchaseReport,
      ),
      (
        'Stock Valuation',
        'What the unsold stock is worth',
        Icons.account_balance_outlined,
        AppRoutes.stockValue,
      ),
      (
        'Sales Analysis',
        'Trends, brands and payment methods',
        Icons.insights_outlined,
        AppRoutes.salesAnalysis,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        const spacing = 16.0;
        final columns =
            (constraints.maxWidth / 280).floor().clamp(1, links.length);
        final width =
            (constraints.maxWidth - (columns - 1) * spacing) / columns;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final link in links)
              SizedBox(
                width: width,
                child: _ReportLink(
                  title: link.$1,
                  subtitle: link.$2,
                  icon: link.$3,
                  route: link.$4,
                ),
              ),
          ],
        );
      },
    );
  }
}

class _ReportLink extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final String route;

  const _ReportLink({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.route,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      child: InkWell(
        onTap: () => Navigator.pushNamed(context, route),
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary.withValues(alpha: .09),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  icon,
                  size: 17,
                  color: theme.colorScheme.primary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 11,
                        color: theme.colorScheme.onSurface
                            .withValues(alpha: .55),
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right,
                size: 18,
                color:
                    theme.colorScheme.onSurface.withValues(alpha: .35),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
