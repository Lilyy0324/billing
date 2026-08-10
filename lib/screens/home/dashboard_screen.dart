import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/mobile.dart';
import '../../providers/auth_provider.dart';
import '../../providers/dashboard_provider.dart';
import '../../providers/settings_provider.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_colors.dart';
import '../../utils/constants.dart';
import '../../utils/date_utils.dart';
import '../../utils/formatters.dart';
import '../../widgets/common/app_button.dart';
import '../../widgets/dashboard/dashboard_card.dart';
import '../../widgets/dashboard/recent_transactions.dart';
import '../../widgets/dashboard/sales_card.dart';
import '../../widgets/dashboard/sales_chart.dart';
import '../../widgets/dashboard/stock_card.dart';

/// The staff dashboard.
///
/// Shows operational information only: how many handsets are in stock,
/// what sold today, what has been happening. **No profit, no purchase
/// cost, no stock valuation** — those are on the admin dashboard behind
/// a password.
///
/// Today's revenue *is* shown: staff physically took that money, so
/// hiding it would be theatre rather than protection. What is withheld
/// is margin, which reveals what the shop paid for its stock.
class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final dashboard = context.watch<DashboardProvider>();
    final auth = context.watch<AuthProvider>();
    final shop = context.watch<SettingsProvider>().shop;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: RefreshIndicator(
        onRefresh: dashboard.refresh,
        child: ListView(
          padding: const EdgeInsets.all(22),
          children: [
            _header(context, auth, shop.shopName, dashboard),
            const SizedBox(height: 20),
            _tiles(context, dashboard),
            const SizedBox(height: 20),
            _quickActions(context),
            const SizedBox(height: 20),
            LayoutBuilder(
              builder: (context, constraints) {
                final isWide = constraints.maxWidth > 1080;
                final chart = ActivityChart(
                  data: dashboard.unitsByDay,
                  title: 'Handsets Sold — Last 7 Days',
                  subtitle: 'Units sold per day',
                  color: AppColors.primary,
                );
                final stock = StockSummaryCard(
                  countsByStatus: dashboard.statusCounts,
                  onStatusTap: (status) =>
                      _openStock(context, status: status),
                );

                if (!isWide) {
                  return Column(
                    children: [
                      chart,
                      const SizedBox(height: 16),
                      stock,
                    ],
                  );
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 3, child: chart),
                    const SizedBox(width: 16),
                    Expanded(flex: 2, child: stock),
                  ],
                );
              },
            ),
            const SizedBox(height: 16),
            LayoutBuilder(
              builder: (context, constraints) {
                final isWide = constraints.maxWidth > 1080;
                final sales = RecentSalesCard(
                  bills: dashboard.recentBills,
                  onBillTap: (bill) => Navigator.pushNamed(
                    context,
                    AppRoutes.billPreview,
                    arguments: bill,
                  ),
                );
                final activity = RecentTransactionsCard(
                  transactions: dashboard.recentActivity,
                  onTap: (internalId) => Navigator.pushNamed(
                    context,
                    AppRoutes.mobileDetails,
                    arguments: internalId,
                  ),
                );
                final stock = RecentStockCard(
                  mobiles: dashboard.recentStock,
                  onTap: (mobile) => Navigator.pushNamed(
                    context,
                    AppRoutes.mobileDetails,
                    arguments: mobile.internalId,
                  ),
                );

                if (!isWide) {
                  return Column(
                    children: [
                      sales,
                      const SizedBox(height: 16),
                      stock,
                      const SizedBox(height: 16),
                      activity,
                    ],
                  );
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: sales),
                    const SizedBox(width: 16),
                    Expanded(child: stock),
                    const SizedBox(width: 16),
                    Expanded(child: activity),
                  ],
                );
              },
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _header(
    BuildContext context,
    AuthProvider auth,
    String shopName,
    DashboardProvider dashboard,
  ) {
    final theme = Theme.of(context);
    final hour = DateTime.now().hour;
    final greeting = hour < 12
        ? 'Good morning'
        : hour < 17
            ? 'Good afternoon'
            : 'Good evening';

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '$greeting, ${auth.displayName}',
                style: const TextStyle(
                  fontSize: 23,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                '$shopName  ·  '
                '${AppDateUtils.formatDate(DateTime.now())}',
                style: TextStyle(
                  fontSize: 13,
                  color:
                      theme.colorScheme.onSurface.withValues(alpha: .55),
                ),
              ),
            ],
          ),
        ),
        if (dashboard.lastRefreshed != null)
          Padding(
            padding: const EdgeInsets.only(right: 10, top: 4),
            child: Text(
              'Updated '
              '${AppDateUtils.formatTime(dashboard.lastRefreshed!)}',
              style: TextStyle(
                fontSize: 11,
                color: theme.colorScheme.onSurface.withValues(alpha: .4),
              ),
            ),
          ),
        AppButton.secondary(
          text: 'Refresh',
          icon: Icons.refresh,
          size: AppButtonSize.small,
          isLoading: dashboard.isLoading,
          onPressed: dashboard.refresh,
        ),
      ],
    );
  }

  Widget _tiles(BuildContext context, DashboardProvider dashboard) {
    final agedCount = dashboard.agedStockCount();

    return DashboardCardGrid(
      cards: [
        DashboardCard(
          label: 'Phones in Stock',
          value: '${dashboard.phonesInStock}',
          icon: Icons.smartphone,
          color: AppColors.statusInStock,
          subtitle: dashboard.addedToday > 0
              ? '${dashboard.addedToday} added today'
              : 'Available to sell now',
          isLoading: dashboard.isLoading,
          onTap: () => _openStock(context, status: MobileStatus.inStock),
        ),
        DashboardCard(
          label: 'Sold Today',
          value: '${dashboard.soldToday}',
          icon: Icons.shopping_bag_outlined,
          color: AppColors.statusSold,
          subtitle: '${dashboard.billsToday} '
              'bill${dashboard.billsToday == 1 ? '' : 's'} created',
          isLoading: dashboard.isLoading,
        ),
        DashboardCard(
          label: "Today's Sales",
          value: Formatters.money(dashboard.revenueToday),
          icon: Icons.payments_outlined,
          color: AppColors.info,
          subtitle: 'Amount collected today',
          isLoading: dashboard.isLoading,
        ),
        DashboardCard(
          label: 'Reserved',
          value: '${dashboard.phonesReserved}',
          icon: Icons.bookmark_outline,
          color: AppColors.statusReserved,
          subtitle: dashboard.phonesInService > 0
              ? '${dashboard.phonesInService} in service'
              : 'Held for customers',
          isLoading: dashboard.isLoading,
          onTap: () => _openStock(context, status: MobileStatus.reserved),
        ),
        DashboardCard(
          label: 'Customers',
          value: '${dashboard.totalCustomers}',
          icon: Icons.people_outline,
          color: AppColors.accent,
          subtitle: 'On record',
          isLoading: dashboard.isLoading,
        ),
        if (agedCount > 0)
          DashboardCard(
            label: 'Ageing Stock',
            value: '$agedCount',
            icon: Icons.hourglass_bottom_outlined,
            color: AppColors.warning,
            subtitle: 'In stock over 60 days',
            isLoading: dashboard.isLoading,
            onTap: () => _openStock(context),
          ),
      ],
    );
  }

  Widget _quickActions(BuildContext context) {
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [
        AppButton(
          text: 'Add Mobile',
          icon: Icons.add_circle_outline,
          onPressed: () =>
              Navigator.pushNamed(context, AppRoutes.addMobile),
        ),
        AppButton.secondary(
          text: 'New Bill',
          icon: Icons.point_of_sale_outlined,
          onPressed: () => Navigator.pushNamed(context, AppRoutes.billing),
        ),
        AppButton.secondary(
          text: 'Mobile Stock',
          icon: Icons.inventory_2_outlined,
          onPressed: () => _openStock(context),
        ),
        AppButton.secondary(
          text: 'Bill History',
          icon: Icons.receipt_long_outlined,
          onPressed: () =>
              Navigator.pushNamed(context, AppRoutes.billHistory),
        ),
        AppButton.secondary(
          text: 'Customers',
          icon: Icons.people_outline,
          onPressed: () =>
              Navigator.pushNamed(context, AppRoutes.customers),
        ),
      ],
    );
  }

  void _openStock(BuildContext context, {MobileStatus? status}) {
    Navigator.pushNamed(
      context,
      AppRoutes.mobileList,
      arguments: status,
    );
  }
}

/// Shown on the dashboard when the shop details are still the factory
/// placeholders, because those details print on every bill.
class ShopSetupPrompt extends StatelessWidget {
  const ShopSetupPrompt({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      decoration: BoxDecoration(
        color: AppColors.warning.withValues(alpha: .09),
        borderRadius: BorderRadius.circular(AppConstants.borderRadius),
        border: Border.all(color: AppColors.warning.withValues(alpha: .3)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.storefront_outlined,
            size: 18,
            color: AppColors.warning,
          ),
          const SizedBox(width: 11),
          const Expanded(
            child: Text(
              'Your shop name and address are still the defaults. '
              'They appear on every bill you print.',
              style: TextStyle(fontSize: 12.5),
            ),
          ),
          TextButton(
            onPressed: () =>
                Navigator.pushNamed(context, AppRoutes.shopSettings),
            child: const Text('Set up now'),
          ),
        ],
      ),
    );
  }
}
