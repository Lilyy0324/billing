import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'providers/admin_provider.dart';
import 'providers/auth_provider.dart';
import 'providers/billing_provider.dart';
import 'providers/customer_provider.dart';
import 'providers/dashboard_provider.dart';
import 'providers/mobile_provider.dart';
import 'providers/printer_provider.dart';
import 'providers/settings_provider.dart';
import 'routes/app_routes.dart';
import 'services/database/hive_service.dart';
import 'theme/app_theme.dart';
import 'utils/constants.dart';

/// Second-Hand Mobile Shop Management, Inventory, QR & Billing System.
///
/// A Windows desktop application that runs entirely offline: all data
/// lives in local Hive boxes on this machine, there is no Firebase, no
/// cloud database and no network call anywhere in the app.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // The database must be open before any provider is constructed —
  // several read from it in their first `load()`.
  try {
    await HiveService().init();
  } catch (e) {
    runApp(_StartupFailureApp(message: e.toString()));
    return;
  }

  runApp(const MobileShopApp());
}

class MobileShopApp extends StatelessWidget {
  const MobileShopApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        // Settings first: the theme depends on it, and the splash screen
        // loads it before anything is rendered.
        ChangeNotifierProvider(create: (_) => SettingsProvider()),
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => MobileProvider()),
        ChangeNotifierProvider(create: (_) => BillingProvider()),
        ChangeNotifierProvider(create: (_) => CustomerProvider()),
        ChangeNotifierProvider(create: (_) => DashboardProvider()),
        ChangeNotifierProvider(create: (_) => PrinterProvider()),
        // Admin last. It holds the gate for every financial figure and
        // starts locked.
        ChangeNotifierProvider(create: (_) => AdminProvider()),
      ],
      child: Consumer<SettingsProvider>(
        builder: (context, settings, _) => MaterialApp(
          title: AppConstants.appName,
          debugShowCheckedModeBanner: false,
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: settings.themeMode,
          initialRoute: AppRoutes.splash,
          routes: AppRoutes.routes,
          onGenerateRoute: AppRoutes.onGenerateRoute,
          onUnknownRoute: AppRoutes.onUnknownRoute,
          // Desktop windows can be resized very small; clamp text scaling
          // so a system-wide font setting cannot break table layouts.
          builder: (context, child) {
            final media = MediaQuery.of(context);
            return MediaQuery(
              data: media.copyWith(
                textScaler: media.textScaler.clamp(
                  minScaleFactor: 0.9,
                  maxScaleFactor: 1.2,
                ),
              ),
              child: child ?? const SizedBox.shrink(),
            );
          },
        ),
      ),
    );
  }
}

/// Shown when the local database cannot be opened.
///
/// Without storage the application genuinely cannot function, so it says
/// so plainly rather than starting up into a broken state — and it shows
/// the reason, because on a shop terminal there is nobody to read a log.
class _StartupFailureApp extends StatelessWidget {
  final String message;

  const _StartupFailureApp({required this.message});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: Scaffold(
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Padding(
              padding: const EdgeInsets.all(36),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.error_outline,
                    size: 44,
                    color: Colors.red,
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    'The application could not start',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    message,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 13, height: 1.5),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Close the application and open it again. If the '
                    'problem continues, restore your most recent backup '
                    'on another machine.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, height: 1.5),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
