import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/admin_provider.dart';
import '../../widgets/admin/admin_card.dart';

/// Shared chrome for the four admin reports.
///
/// Every report needs the same three things: the admin-mode banner with
/// its Lock button, a title row with the period selector, and a guard
/// that refuses to render if the admin area is not unlocked. Putting them
/// here means a new report cannot accidentally omit the guard.
class AdminReportScaffold extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Widget selector;
  final List<Widget> children;

  const AdminReportScaffold({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.selector,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    final admin = context.watch<AdminProvider>();
    final theme = Theme.of(context);

    if (!admin.isUnlocked) {
      return Scaffold(
        appBar: AppBar(title: Text(title)),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.lock_outline, size: 38),
                SizedBox(height: 14),
                Text(
                  'The admin area is locked. Unlock it to view this '
                  'report.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13.5),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1400),
          child: ListView(
            padding: const EdgeInsets.all(22),
            children: [
              AdminModeBanner(onLock: () {
                admin.lock();
                Navigator.of(context).pop();
              }),
              const SizedBox(height: 18),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Icon(icon, size: 20, color: theme.colorScheme.primary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          title,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.3,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: theme.colorScheme.onSurface
                                .withValues(alpha: .55),
                          ),
                        ),
                      ],
                    ),
                  ),
                  selector,
                ],
              ),
              const SizedBox(height: 18),
              ...children,
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}
