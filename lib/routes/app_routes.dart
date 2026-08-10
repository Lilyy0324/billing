import 'package:flutter/material.dart';

import '../models/bill.dart';
import '../models/customer.dart';
import '../models/mobile.dart';
import '../screens/admin/admin_dashboard_screen.dart';
import '../screens/admin/admin_login_screen.dart';
import '../screens/admin/admin_settings_screen.dart';
import '../screens/admin/profit_report_screen.dart';
import '../screens/admin/purchase_report_screen.dart';
import '../screens/admin/sales_analysis_screen.dart';
import '../screens/admin/stock_value_screen.dart';
import '../screens/auth/login_screen.dart';
import '../screens/auth/register_screen.dart';
import '../screens/auth/splash_screen.dart';
import '../screens/billing/bill_history_screen.dart';
import '../screens/billing/bill_preview_screen.dart';
import '../screens/billing/billing_screen.dart';
import '../screens/customers/customer_add_screen.dart';
import '../screens/customers/customer_details_screen.dart';
import '../screens/customers/customer_list_screen.dart';
import '../screens/home/home_screen.dart';
import '../screens/mobile/add_mobile_screen.dart';
import '../screens/mobile/edit_mobile_screen.dart';
import '../screens/mobile/mobile_details_screen.dart';
import '../screens/mobile/mobile_list_screen.dart';
import '../screens/settings/backup_restore_screen.dart';
import '../screens/settings/printer_settings_screen.dart';
import '../screens/settings/settings_screen.dart';
import '../screens/settings/shop_settings_screen.dart';

/// Route names and the routing table.
///
/// Two kinds of destination exist:
///
///  * **Shell destinations** — dashboard, stock, billing, customers,
///    bills, settings, admin. These are swapped inside [HomeScreen]'s
///    sidebar layout rather than pushed, so the navigation rail stays put
///    and does not flicker between sections.
///  * **Pushed routes** — add/edit/details, previews, admin reports.
///    These stack on top and have their own back navigation.
class AppRoutes {
  AppRoutes._();

  // Auth
  static const String splash = '/';
  static const String login = '/login';
  static const String register = '/register';

  // Shell
  static const String home = '/home';

  // Mobile stock
  static const String mobileList = '/mobiles';
  static const String addMobile = '/mobiles/add';
  static const String editMobile = '/mobiles/edit';
  static const String mobileDetails = '/mobiles/details';

  // Billing
  static const String billing = '/billing';
  static const String billPreview = '/billing/preview';
  static const String billHistory = '/billing/history';

  // Customers
  static const String customers = '/customers';
  static const String addCustomer = '/customers/add';
  static const String customerDetails = '/customers/details';

  // Settings
  static const String settings = '/settings';
  static const String shopSettings = '/settings/shop';
  static const String printerSettings = '/settings/printers';
  static const String backupRestore = '/settings/backup';

  // Admin
  static const String adminLogin = '/admin';
  static const String adminDashboard = '/admin/dashboard';
  static const String adminSettings = '/admin/settings';
  static const String profitReport = '/admin/reports/profit';
  static const String purchaseReport = '/admin/reports/purchase';
  static const String stockValue = '/admin/reports/stock-value';
  static const String salesAnalysis = '/admin/reports/sales';

  /// Static routes that take no arguments.
  static Map<String, WidgetBuilder> get routes => {
        splash: (_) => const SplashScreen(),
        login: (_) => const LoginScreen(),
        register: (_) => const RegisterScreen(),
        home: (_) => const HomeScreen(),
        mobileList: (_) => const MobileListScreen(),
        addMobile: (_) => const AddMobileScreen(),
        billing: (_) => const BillingScreen(),
        billHistory: (_) => const BillHistoryScreen(),
        customers: (_) => const CustomerListScreen(),
        addCustomer: (_) => const CustomerAddScreen(),
        settings: (_) => const SettingsScreen(),
        shopSettings: (_) => const ShopSettingsScreen(),
        printerSettings: (_) => const PrinterSettingsScreen(),
        backupRestore: (_) => const BackupRestoreScreen(),
        adminLogin: (_) => const AdminLoginScreen(),
        adminDashboard: (_) => const AdminDashboardScreen(),
        adminSettings: (_) => const AdminSettingsScreen(),
        profitReport: (_) => const ProfitReportScreen(),
        purchaseReport: (_) => const PurchaseReportScreen(),
        stockValue: (_) => const StockValueScreen(),
        salesAnalysis: (_) => const SalesAnalysisScreen(),
      };

  /// Routes that need a typed argument.
  ///
  /// Handled here rather than through `routes` so the argument can be
  /// type-checked once, in one place, instead of every screen casting
  /// `ModalRoute.of(context)!.settings.arguments` and hoping.
  static Route<dynamic>? onGenerateRoute(RouteSettings settings) {
    switch (settings.name) {
      case mobileDetails:
        final internalId = settings.arguments;
        if (internalId is! String) return _badArgument(settings);
        return MaterialPageRoute(
          settings: settings,
          builder: (_) => MobileDetailsScreen(internalId: internalId),
        );

      case editMobile:
        final mobile = settings.arguments;
        if (mobile is! Mobile) return _badArgument(settings);
        return MaterialPageRoute(
          settings: settings,
          builder: (_) => EditMobileScreen(mobile: mobile),
        );

      case billPreview:
        final bill = settings.arguments;
        if (bill is! Bill) return _badArgument(settings);
        return MaterialPageRoute(
          settings: settings,
          builder: (_) => BillPreviewScreen(bill: bill),
        );

      case customerDetails:
        final customer = settings.arguments;
        if (customer is! Customer) return _badArgument(settings);
        return MaterialPageRoute(
          settings: settings,
          builder: (_) => CustomerDetailsScreen(customer: customer),
        );

      default:
        return null;
    }
  }

  /// Shown when a route is reached with a missing or wrong argument.
  /// Reaching it means a caller has a bug, so it says so plainly rather
  /// than showing a blank screen.
  static Route<dynamic> _badArgument(RouteSettings settings) =>
      MaterialPageRoute(
        builder: (context) => Scaffold(
          appBar: AppBar(title: const Text('Cannot open page')),
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.error_outline, size: 40),
                  const SizedBox(height: 14),
                  Text(
                    'This page was opened without the information it '
                    'needs (${settings.name}).',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 13.5),
                  ),
                  const SizedBox(height: 18),
                  FilledButton(
                    onPressed: () => Navigator.of(context)
                        .pushNamedAndRemoveUntil(home, (r) => false),
                    child: const Text('Back to dashboard'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

  /// Fallback for an unknown route name.
  static Route<dynamic> onUnknownRoute(RouteSettings settings) =>
      MaterialPageRoute(
        builder: (context) => Scaffold(
          appBar: AppBar(title: const Text('Page not found')),
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.help_outline, size: 40),
                const SizedBox(height: 14),
                Text('No page exists at "${settings.name}".'),
                const SizedBox(height: 18),
                FilledButton(
                  onPressed: () => Navigator.of(context)
                      .pushNamedAndRemoveUntil(home, (r) => false),
                  child: const Text('Back to dashboard'),
                ),
              ],
            ),
          ),
        ),
      );
}
