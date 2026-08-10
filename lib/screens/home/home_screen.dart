import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/admin_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/billing_provider.dart';
import '../../providers/customer_provider.dart';
import '../../providers/dashboard_provider.dart';
import '../../providers/mobile_provider.dart';
import '../../providers/printer_provider.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_colors.dart';
import '../../utils/constants.dart';
import '../../widgets/common/confirmation_dialog.dart';
import '../admin/admin_gate.dart';
import '../billing/bill_history_screen.dart';
import '../billing/billing_screen.dart';
import '../customers/customer_list_screen.dart';
import '../mobile/mobile_list_screen.dart';
import '../settings/settings_screen.dart';
import 'dashboard_screen.dart';

/// Sections reachable from the sidebar.
enum ShellSection {
  dashboard,
  stock,
  billing,
  bills,
  customers,
  settings,
  admin;

  String get label => switch (this) {
        ShellSection.dashboard => 'Dashboard',
        ShellSection.stock => 'Mobile Stock',
        ShellSection.billing => 'New Bill',
        ShellSection.bills => 'Bill History',
        ShellSection.customers => 'Customers',
        ShellSection.settings => 'Settings',
        ShellSection.admin => 'Admin',
      };

  IconData get icon => switch (this) {
        ShellSection.dashboard => Icons.dashboard_outlined,
        ShellSection.stock => Icons.smartphone_outlined,
        ShellSection.billing => Icons.point_of_sale_outlined,
        ShellSection.bills => Icons.receipt_long_outlined,
        ShellSection.customers => Icons.people_outline,
        ShellSection.settings => Icons.settings_outlined,
        ShellSection.admin => Icons.admin_panel_settings_outlined,
      };

  IconData get selectedIcon => switch (this) {
        ShellSection.dashboard => Icons.dashboard,
        ShellSection.stock => Icons.smartphone,
        ShellSection.billing => Icons.point_of_sale,
        ShellSection.bills => Icons.receipt_long,
        ShellSection.customers => Icons.people,
        ShellSection.settings => Icons.settings,
        ShellSection.admin => Icons.admin_panel_settings,
      };
}

/// The desktop application shell.
///
/// A persistent sidebar plus a content pane, rather than a phone-style
/// stack of full-screen pages. Sections live in an [IndexedStack], so
/// switching between Stock and Billing keeps each one's scroll position,
/// search text and half-built bill — losing a bill in progress because
/// someone checked a price would be unacceptable at a counter.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  ShellSection _section = ShellSection.dashboard;
  bool _isCollapsed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadAll());
  }

  Future<void> _loadAll() async {
    if (!mounted) return;
    await Future.wait([
      context.read<MobileProvider>().load(),
      context.read<BillingProvider>().loadBills(),
      context.read<CustomerProvider>().load(),
      context.read<PrinterProvider>().load(),
    ]);
    if (!mounted) return;
    await context.read<DashboardProvider>().load();
  }

  void _goTo(ShellSection section) {
    if (_section == section) return;

    // Leaving the admin area re-locks it, so walking away from the
    // terminal cannot leave profit figures one click from view.
    if (_section == ShellSection.admin && section != ShellSection.admin) {
      context.read<AdminProvider>().lock();
    }

    setState(() => _section = section);

    if (section == ShellSection.dashboard) {
      context.read<DashboardProvider>().refresh();
    }
  }

  Future<void> _logout() async {
    final confirmed = await ConfirmationDialog.show(
      context,
      title: 'Log out?',
      message: 'You will need to sign in again to use the application.',
      confirmLabel: 'Log out',
      icon: Icons.logout,
    );
    if (!confirmed || !mounted) return;

    context.read<AdminProvider>().lock();
    await context.read<AuthProvider>().logout();
    if (!mounted) return;
    Navigator.of(context)
        .pushNamedAndRemoveUntil(AppRoutes.login, (route) => false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Row(
        children: [
          _Sidebar(
            current: _section,
            isCollapsed: _isCollapsed,
            onSelect: _goTo,
            onToggleCollapse: () =>
                setState(() => _isCollapsed = !_isCollapsed),
            onLogout: _logout,
          ),
          const VerticalDivider(width: 1),
          Expanded(
            child: IndexedStack(
              index: _section.index,
              // Order must match ShellSection's declaration order.
              children: const [
                DashboardScreen(),
                MobileListScreen(embedded: true),
                BillingScreen(embedded: true),
                BillHistoryScreen(embedded: true),
                CustomerListScreen(embedded: true),
                SettingsScreen(embedded: true),
                AdminGate(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Sidebar extends StatelessWidget {
  final ShellSection current;
  final bool isCollapsed;
  final void Function(ShellSection) onSelect;
  final VoidCallback onToggleCollapse;
  final VoidCallback onLogout;

  const _Sidebar({
    required this.current,
    required this.isCollapsed,
    required this.onSelect,
    required this.onToggleCollapse,
    required this.onLogout,
  });

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final isAdminUnlocked =
        context.select<AdminProvider, bool>((p) => p.isUnlocked);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      curve: Curves.easeOut,
      width: isCollapsed
          ? AppConstants.sidebarCollapsedWidth
          : AppConstants.sidebarWidth,
      color: AppColors.sidebar,
      child: Column(
        children: [
          _brand(context),
          const SizedBox(height: 6),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              children: [
                for (final section in [
                  ShellSection.dashboard,
                  ShellSection.stock,
                  ShellSection.billing,
                  ShellSection.bills,
                  ShellSection.customers,
                ])
                  _NavItem(
                    section: section,
                    isSelected: current == section,
                    isCollapsed: isCollapsed,
                    onTap: () => onSelect(section),
                  ),
                const SizedBox(height: 14),
                if (!isCollapsed)
                  const Padding(
                    padding: EdgeInsets.fromLTRB(12, 0, 12, 8),
                    child: Text(
                      'SYSTEM',
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1,
                        color: AppColors.textMuted,
                      ),
                    ),
                  )
                else
                  const Divider(
                    color: Color(0xFF1E293B),
                    height: 18,
                    indent: 12,
                    endIndent: 12,
                  ),
                _NavItem(
                  section: ShellSection.settings,
                  isSelected: current == ShellSection.settings,
                  isCollapsed: isCollapsed,
                  onTap: () => onSelect(ShellSection.settings),
                ),
                _NavItem(
                  section: ShellSection.admin,
                  isSelected: current == ShellSection.admin,
                  isCollapsed: isCollapsed,
                  // A padlock badge shows at a glance whether the
                  // financial area is currently open.
                  badge: isAdminUnlocked
                      ? const Icon(
                          Icons.lock_open,
                          size: 12,
                          color: AppColors.success,
                        )
                      : const Icon(
                          Icons.lock_outline,
                          size: 12,
                          color: AppColors.textMuted,
                        ),
                  onTap: () => onSelect(ShellSection.admin),
                ),
              ],
            ),
          ),
          const Divider(color: Color(0xFF1E293B), height: 1),
          _userTile(context, auth),
        ],
      ),
    );
  }

  Widget _brand(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(isCollapsed ? 10 : 16, 18, 10, 14),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppColors.primaryLight, AppColors.primary],
                ),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(
                Icons.smartphone,
                color: Colors.white,
                size: 19,
              ),
            ),
            if (!isCollapsed) ...[
              const SizedBox(width: 11),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Mobile Shop',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                        height: 1.1,
                      ),
                    ),
                    Text(
                      'Manager',
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.textMuted,
                        height: 1.2,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            IconButton(
              onPressed: onToggleCollapse,
              tooltip: isCollapsed ? 'Expand sidebar' : 'Collapse sidebar',
              icon: Icon(
                isCollapsed
                    ? Icons.chevron_right
                    : Icons.chevron_left,
                size: 17,
                color: AppColors.textMuted,
              ),
              visualDensity: VisualDensity.compact,
              constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
              padding: EdgeInsets.zero,
            ),
          ],
        ),
      );

  Widget _userTile(BuildContext context, AuthProvider auth) => Padding(
        padding: EdgeInsets.all(isCollapsed ? 8 : 12),
        child: Row(
          children: [
            CircleAvatar(
              radius: 15,
              backgroundColor: AppColors.primary,
              child: Text(
                auth.initial,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ),
            if (!isCollapsed) ...[
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      auth.userName.isEmpty ? 'Staff' : auth.userName,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                    Text(
                      auth.userEmail,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 10.5,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: onLogout,
                tooltip: 'Log out',
                icon: const Icon(
                  Icons.logout,
                  size: 15,
                  color: AppColors.textMuted,
                ),
                visualDensity: VisualDensity.compact,
                constraints:
                    const BoxConstraints(minWidth: 28, minHeight: 28),
                padding: EdgeInsets.zero,
              ),
            ],
          ],
        ),
      );
}

class _NavItem extends StatelessWidget {
  final ShellSection section;
  final bool isSelected;
  final bool isCollapsed;
  final VoidCallback onTap;
  final Widget? badge;

  const _NavItem({
    required this.section,
    required this.isSelected,
    required this.isCollapsed,
    required this.onTap,
    this.badge,
  });

  @override
  Widget build(BuildContext context) {
    final item = Material(
      color: isSelected ? AppColors.sidebarActive : Colors.transparent,
      borderRadius: BorderRadius.circular(7),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(7),
        hoverColor: Colors.white.withValues(alpha: .06),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: isCollapsed ? 0 : 12,
            vertical: 11,
          ),
          child: Row(
            mainAxisAlignment: isCollapsed
                ? MainAxisAlignment.center
                : MainAxisAlignment.start,
            children: [
              Icon(
                isSelected ? section.selectedIcon : section.icon,
                size: 18,
                color: isSelected ? Colors.white : AppColors.sidebarText,
              ),
              if (!isCollapsed) ...[
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    section.label,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight:
                          isSelected ? FontWeight.w600 : FontWeight.w500,
                      color:
                          isSelected ? Colors.white : AppColors.sidebarText,
                    ),
                  ),
                ),
                ?badge,
              ],
            ],
          ),
        ),
      ),
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: isCollapsed
          ? Tooltip(message: section.label, child: item)
          : item,
    );
  }
}
