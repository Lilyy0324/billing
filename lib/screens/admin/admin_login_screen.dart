import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/admin_provider.dart';
import '../../theme/app_colors.dart';
import '../../widgets/common/app_button.dart';
import '../../widgets/common/app_text_field.dart';
import '../../widgets/common/confirmation_dialog.dart';

/// The password gate for the financial area.
///
/// On the very first run the application generates a random admin
/// password and shows it here, once. There is no default password baked
/// into the code, so there is nothing published to guess — but it does
/// mean the shopkeeper must write this one down, which the panel says
/// plainly.
class AdminLoginScreen extends StatefulWidget {
  final bool embedded;

  const AdminLoginScreen({super.key, this.embedded = false});

  @override
  State<AdminLoginScreen> createState() => _AdminLoginScreenState();
}

class _AdminLoginScreenState extends State<AdminLoginScreen> {
  final _passwordController = TextEditingController();
  final _focusNode = FocusNode();
  bool _obscure = true;

  @override
  void dispose() {
    _passwordController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _unlock() async {
    final admin = context.read<AdminProvider>();
    final unlocked = await admin.unlock(_passwordController.text);

    if (!mounted) return;
    if (unlocked) {
      _passwordController.clear();
      if (!widget.embedded) Navigator.of(context).pop(true);
    } else {
      _focusNode.requestFocus();
      _passwordController.selection = TextSelection(
        baseOffset: 0,
        extentOffset: _passwordController.text.length,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final admin = context.watch<AdminProvider>();

    final body = Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (admin.firstRunPassword != null) ...[
                _firstRunPanel(admin),
                const SizedBox(height: 20),
              ],
              _loginCard(admin),
            ],
          ),
        ),
      ),
    );

    if (widget.embedded) {
      return Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        body: body,
      );
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Admin Access')),
      body: body,
    );
  }

  /// Shown once, on first run, carrying the generated password.
  Widget _firstRunPanel(AdminProvider admin) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.warning.withValues(alpha: .09),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.warning.withValues(alpha: .35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const Icon(
                Icons.vpn_key_outlined,
                size: 19,
                color: AppColors.warning,
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Your admin password',
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Text(
            'This was generated for this installation and is shown only '
            'once. Write it down now — it cannot be recovered.',
            style: TextStyle(fontSize: 12.5, height: 1.5),
          ),
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: AppColors.warning.withValues(alpha: .4),
              ),
            ),
            child: SelectableText(
              admin.firstRunPassword!,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.w700,
                letterSpacing: 2.2,
              ),
            ),
          ),
          const SizedBox(height: 12),
          AppButton.secondary(
            text: 'I have written it down',
            icon: Icons.check,
            size: AppButtonSize.small,
            fullWidth: true,
            onPressed: () {
              admin.acknowledgeFirstRunPassword();
              AppSnack.info(
                context,
                'You can change this password in Admin → Settings.',
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _loginCard(AdminProvider admin) {
    final theme = Theme.of(context);
    final isLockedOut = admin.isLockedOut;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary.withValues(alpha: .09),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.admin_panel_settings_outlined,
                  size: 30,
                  color: theme.colorScheme.primary,
                ),
              ),
            ),
            const SizedBox(height: 18),
            const Center(
              child: Text(
                'Admin Access',
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: 7),
            Center(
              child: Text(
                'Profit, purchase cost and stock valuation are protected. '
                'Enter the admin password to view them.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.5,
                  color:
                      theme.colorScheme.onSurface.withValues(alpha: .58),
                ),
              ),
            ),
            const SizedBox(height: 26),
            AppTextField(
              controller: _passwordController,
              focusNode: _focusNode,
              label: 'Admin Password',
              hintText: 'Enter password',
              obscureText: _obscure,
              enabled: !isLockedOut,
              autofocus: !widget.embedded,
              prefixIcon: const Icon(Icons.lock_outline),
              suffixIcon: IconButton(
                icon: Icon(
                  _obscure
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  size: 18,
                ),
                onPressed: () => setState(() => _obscure = !_obscure),
              ),
              onSubmitted: (_) => isLockedOut ? null : _unlock(),
            ),
            if (admin.authError != null) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 11,
                ),
                decoration: BoxDecoration(
                  color: AppColors.danger.withValues(alpha: .08),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: AppColors.danger.withValues(alpha: .28),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      isLockedOut ? Icons.timer_outlined : Icons.error_outline,
                      size: 16,
                      color: AppColors.danger,
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        admin.authError!,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppColors.danger,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 22),
            AppButton(
              text: isLockedOut ? 'Temporarily locked' : 'Unlock',
              icon: isLockedOut ? Icons.lock_clock : Icons.lock_open,
              size: AppButtonSize.large,
              fullWidth: true,
              isLoading: admin.isAuthenticating,
              onPressed: isLockedOut ? null : _unlock,
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Icon(
                  Icons.info_outline,
                  size: 14,
                  color:
                      theme.colorScheme.onSurface.withValues(alpha: .4),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Only a salted hash of this password is stored, and '
                    'it never leaves this computer.',
                    style: TextStyle(
                      fontSize: 11,
                      height: 1.45,
                      color: theme.colorScheme.onSurface
                          .withValues(alpha: .45),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
