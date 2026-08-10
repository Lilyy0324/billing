import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/admin_provider.dart';
import 'admin_dashboard_screen.dart';
import 'admin_login_screen.dart';

/// Shows the admin login or the admin dashboard, depending on whether
/// the admin area is currently unlocked.
///
/// This exists so the sidebar has a single "Admin" destination whose
/// content follows the lock state. Putting the switch here rather than
/// inside the dashboard means the dashboard widget is only ever built
/// when unlocked — a locked user's widget tree never contains the
/// financial screen at all.
class AdminGate extends StatelessWidget {
  const AdminGate({super.key});

  @override
  Widget build(BuildContext context) {
    final isUnlocked =
        context.select<AdminProvider, bool>((p) => p.isUnlocked);

    return isUnlocked
        ? const AdminDashboardScreen(embedded: true)
        : const AdminLoginScreen(embedded: true);
  }
}
