import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/admin_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/printer_provider.dart';
import '../../providers/settings_provider.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_colors.dart';
import '../../utils/constants.dart';
import '../../widgets/common/app_button.dart';
import '../../widgets/common/confirmation_dialog.dart';
import '../../widgets/common/empty_state.dart';
import '../../widgets/printers/printer_status.dart';

/// The settings hub.
///
/// Four sections, matching the requirement: Shop, Printer, Admin, and
/// Backup & Restore. Each opens its own screen rather than being crammed
/// into one long list — printer configuration in particular needs room.
class SettingsScreen extends StatelessWidget {
  final bool embedded;

  const SettingsScreen({super.key, this.embedded = false});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    final printer = context.watch<PrinterProvider>();
    final admin = context.watch<AdminProvider>();

    final body = Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 940),
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            if (embedded) ...[
              const Text(
                'Settings',
                style: TextStyle(fontSize: 21, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 18),
            ],
            if (settings.needsShopSetup) ...[
              _setupPrompt(context),
              const SizedBox(height: 16),
            ],
            _shopSection(context, settings),
            const SizedBox(height: 16),
            _printerSection(context, printer),
            const SizedBox(height: 16),
            _adminSection(context, admin),
            const SizedBox(height: 16),
            _backupSection(context),
            const SizedBox(height: 16),
            _appearanceSection(context, settings),
            const SizedBox(height: 16),
            _aboutSection(context),
            const SizedBox(height: 16),
            _accountSection(context),
            const SizedBox(height: 28),
          ],
        ),
      ),
    );

    if (embedded) {
      return Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        body: body,
      );
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: body,
    );
  }

  Widget _setupPrompt(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: AppColors.warning.withValues(alpha: .09),
          borderRadius: BorderRadius.circular(10),
          border:
              Border.all(color: AppColors.warning.withValues(alpha: .3)),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.storefront_outlined,
              size: 19,
              color: AppColors.warning,
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Text(
                'Your shop name and address are still the defaults — and '
                'they print on every bill. Set them up before your first '
                'sale.',
                style: TextStyle(fontSize: 12.5, height: 1.45),
              ),
            ),
            AppButton(
              text: 'Set up shop',
              size: AppButtonSize.small,
              onPressed: () =>
                  Navigator.pushNamed(context, AppRoutes.shopSettings),
            ),
          ],
        ),
      );

  Widget _shopSection(BuildContext context, SettingsProvider settings) =>
      SectionCard(
        title: 'Shop Settings',
        subtitle: 'Name, address and the details printed on bills',
        icon: Icons.storefront_outlined,
        padding: EdgeInsets.zero,
        child: Column(
          children: [
            _tile(
              context,
              icon: Icons.badge_outlined,
              title: settings.shop.shopName,
              subtitle: settings.shop.address,
              route: AppRoutes.shopSettings,
            ),
          ],
        ),
      );

  Widget _printerSection(BuildContext context, PrinterProvider printer) =>
      SectionCard(
        title: 'Printer Settings',
        subtitle: 'Choose which installed printers to use',
        icon: Icons.print_outlined,
        padding: EdgeInsets.zero,
        child: Column(
          children: [
            _tile(
              context,
              icon: Icons.qr_code_2,
              title: 'QR / Label Printer',
              subtitle: printer.settings.qrPrinterName ??
                  'Not selected — QR stickers cannot be printed',
              route: AppRoutes.printerSettings,
              trailing: PrinterStatusDot(
                isReady: printer.isQrPrinterReady,
                isMissing: printer.isQrPrinterMissing,
                isUnset: !printer.settings.hasQrPrinter,
              ),
            ),
            const Divider(height: 1, indent: 18),
            _tile(
              context,
              icon: Icons.receipt_long_outlined,
              title: 'Thermal Bill Printer (80mm)',
              subtitle: printer.settings.thermalPrinterName ??
                  'Not selected — receipts cannot be printed',
              route: AppRoutes.printerSettings,
              trailing: PrinterStatusDot(
                isReady: printer.isThermalPrinterReady,
                isMissing: printer.isThermalPrinterMissing,
                isUnset: !printer.settings.hasThermalPrinter,
              ),
            ),
          ],
        ),
      );

  Widget _adminSection(BuildContext context, AdminProvider admin) =>
      SectionCard(
        title: 'Admin Settings',
        subtitle: 'Password for profit, cost and valuation screens',
        icon: Icons.admin_panel_settings_outlined,
        padding: EdgeInsets.zero,
        child: Column(
          children: [
            _tile(
              context,
              icon: admin.isUnlocked
                  ? Icons.lock_open_outlined
                  : Icons.lock_outline,
              title: 'Admin Password',
              subtitle: admin.isUnlocked
                  ? admin.isUsingDefaultPassword
                      ? 'Still using the first-run password — change it'
                      : 'Unlocked. Tap to change the password.'
                  : 'Locked. Unlock the Admin section to change it.',
              route: admin.isUnlocked
                  ? AppRoutes.adminSettings
                  : AppRoutes.adminLogin,
              trailing: admin.isUsingDefaultPassword && admin.isUnlocked
                  ? const Icon(
                      Icons.warning_amber_rounded,
                      size: 17,
                      color: AppColors.warning,
                    )
                  : null,
            ),
          ],
        ),
      );

  Widget _backupSection(BuildContext context) => SectionCard(
        title: 'Backup & Restore',
        subtitle: 'This application stores everything on this computer '
            'only — keep a backup',
        icon: Icons.backup_outlined,
        padding: EdgeInsets.zero,
        child: Column(
          children: [
            _tile(
              context,
              icon: Icons.save_outlined,
              title: 'Backup and Restore Data',
              subtitle: 'Save your stock, bills and customers to a '
                  'folder, or restore from a previous backup',
              route: AppRoutes.backupRestore,
            ),
          ],
        ),
      );

  Widget _appearanceSection(
    BuildContext context,
    SettingsProvider settings,
  ) =>
      SectionCard(
        title: 'Appearance',
        icon: Icons.palette_outlined,
        padding: EdgeInsets.zero,
        child: SwitchListTile(
          value: settings.isDarkMode,
          onChanged: (_) => settings.toggleTheme(),
          title: const Text(
            'Dark mode',
            style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
          ),
          subtitle: const Text(
            'Easier on the eyes in a dimly lit shop',
            style: TextStyle(fontSize: 11.5),
          ),
          secondary: Icon(
            settings.isDarkMode
                ? Icons.dark_mode_outlined
                : Icons.light_mode_outlined,
            size: 19,
          ),
          contentPadding: const EdgeInsets.symmetric(horizontal: 18),
        ),
      );

  Widget _aboutSection(BuildContext context) {
    final theme = Theme.of(context);

    return SectionCard(
      title: 'About',
      icon: Icons.info_outline,
      child: Column(
        children: [
          InfoRow(
            label: 'Application',
            value: AppConstants.appName,
            labelWidth: 130,
          ),
          InfoRow(
            label: 'Version',
            value: AppConstants.appVersion,
            labelWidth: 130,
          ),
          InfoRow(
            label: 'Developer',
            value: AppConstants.developer,
            labelWidth: 130,
          ),
          const Divider(height: 22),
          Row(
            children: [
              const Icon(
                Icons.wifi_off,
                size: 15,
                color: AppColors.success,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'This application works entirely offline. All your '
                  'data is stored on this computer and is never sent '
                  'anywhere.',
                  style: TextStyle(
                    fontSize: 11.5,
                    height: 1.5,
                    color: theme.colorScheme.onSurface
                        .withValues(alpha: .6),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _accountSection(BuildContext context) {
    final auth = context.watch<AuthProvider>();

    return SectionCard(
      title: 'Account',
      icon: Icons.person_outline,
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          ListTile(
            leading: const Icon(Icons.person_outline, size: 19),
            title: Text(
              auth.userName.isEmpty ? 'Staff' : auth.userName,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            subtitle: Text(
              auth.userEmail,
              style: const TextStyle(fontSize: 11.5),
            ),
            contentPadding: const EdgeInsets.symmetric(horizontal: 18),
          ),
          const Divider(height: 1, indent: 18),
          ListTile(
            leading: const Icon(
              Icons.person_add_alt,
              size: 19,
            ),
            title: const Text(
              'Add a staff account',
              style: TextStyle(fontSize: 13.5),
            ),
            trailing: const Icon(Icons.chevron_right, size: 18),
            contentPadding: const EdgeInsets.symmetric(horizontal: 18),
            onTap: () =>
                Navigator.pushNamed(context, AppRoutes.register),
          ),
          const Divider(height: 1, indent: 18),
          ListTile(
            leading: const Icon(
              Icons.logout,
              size: 19,
              color: AppColors.danger,
            ),
            title: const Text(
              'Log out',
              style: TextStyle(
                fontSize: 13.5,
                color: AppColors.danger,
              ),
            ),
            contentPadding: const EdgeInsets.symmetric(horizontal: 18),
            onTap: () => _logout(context),
          ),
        ],
      ),
    );
  }

  Future<void> _logout(BuildContext context) async {
    final confirmed = await ConfirmationDialog.show(
      context,
      title: 'Log out?',
      message: 'You will need to sign in again to use the application.',
      confirmLabel: 'Log out',
      icon: Icons.logout,
    );
    if (!confirmed || !context.mounted) return;

    context.read<AdminProvider>().lock();
    await context.read<AuthProvider>().logout();
    if (!context.mounted) return;
    Navigator.of(context)
        .pushNamedAndRemoveUntil(AppRoutes.login, (route) => false);
  }

  Widget _tile(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required String route,
    Widget? trailing,
  }) {
    final theme = Theme.of(context);

    return ListTile(
      leading: Icon(icon, size: 19, color: theme.colorScheme.primary),
      title: Text(
        title,
        style: const TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.w600,
        ),
      ),
      subtitle: Text(
        subtitle,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 11.5),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (trailing != null) ...[
            trailing,
            const SizedBox(width: 10),
          ],
          const Icon(Icons.chevron_right, size: 18),
        ],
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 18),
      onTap: () => Navigator.pushNamed(context, route),
    );
  }
}
