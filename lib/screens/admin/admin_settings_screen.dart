import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/admin_provider.dart';
import '../../services/admin/admin_auth_service.dart';
import '../../theme/app_colors.dart';
import '../../widgets/admin/admin_card.dart';
import '../../widgets/common/app_button.dart';
import '../../widgets/common/app_text_field.dart';
import '../../widgets/common/confirmation_dialog.dart';
import '../../widgets/common/empty_state.dart';

/// Admin account settings — currently just the password.
///
/// Changing the password requires the current one, so someone who walks
/// up to an unlocked terminal cannot lock the owner out of their own
/// books.
class AdminSettingsScreen extends StatefulWidget {
  const AdminSettingsScreen({super.key});

  @override
  State<AdminSettingsScreen> createState() => _AdminSettingsScreenState();
}

class _AdminSettingsScreenState extends State<AdminSettingsScreen> {
  final _formKey = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();

  bool _obscure = true;
  bool _isSaving = false;
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _changePassword() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSaving = true;
      _error = null;
    });

    final error = await context.read<AdminProvider>().changePassword(
          currentPassword: _current.text,
          newPassword: _next.text,
        );

    if (!mounted) return;
    setState(() {
      _isSaving = false;
      _error = error;
    });

    if (error == null) {
      _current.clear();
      _next.clear();
      _confirm.clear();
      AppSnack.success(context, 'Admin password changed.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final admin = context.watch<AdminProvider>();

    if (!admin.isUnlocked) {
      return Scaffold(
        appBar: AppBar(title: const Text('Admin Settings')),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.lock_outline, size: 38),
                SizedBox(height: 14),
                Text(
                  'Unlock the admin area to change its password.',
                  style: TextStyle(fontSize: 13.5),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Admin Settings')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(28),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                AdminModeBanner(
                  onLock: () {
                    admin.lock();
                    Navigator.of(context).pop();
                  },
                  warning: admin.isUsingDefaultPassword
                      ? 'You are still using the password generated on '
                          'first run. Set your own below.'
                      : null,
                ),
                const SizedBox(height: 18),
                _passwordCard(),
                const SizedBox(height: 16),
                _infoCard(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _passwordCard() => Form(
        key: _formKey,
        child: SectionCard(
          title: 'Change Admin Password',
          subtitle: 'Protects profit, cost and valuation screens',
          icon: Icons.password_outlined,
          child: Column(
            children: [
              AppTextField(
                controller: _current,
                label: 'Current Password',
                isRequired: true,
                obscureText: _obscure,
                prefixIcon: const Icon(Icons.lock_outline),
                textInputAction: TextInputAction.next,
                validator: (v) => (v == null || v.isEmpty)
                    ? 'Enter your current password'
                    : null,
                suffixIcon: IconButton(
                  icon: Icon(
                    _obscure
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                    size: 18,
                  ),
                  onPressed: () => setState(() => _obscure = !_obscure),
                ),
              ),
              const SizedBox(height: 18),
              AppTextField(
                controller: _next,
                label: 'New Password',
                isRequired: true,
                obscureText: _obscure,
                prefixIcon: const Icon(Icons.vpn_key_outlined),
                textInputAction: TextInputAction.next,
                helperText: 'At least '
                    '${AdminAuthService.minPasswordLength} characters.',
                validator: (v) {
                  if (v == null ||
                      v.length < AdminAuthService.minPasswordLength) {
                    return 'Must be at least '
                        '${AdminAuthService.minPasswordLength} characters';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 18),
              AppTextField(
                controller: _confirm,
                label: 'Confirm New Password',
                isRequired: true,
                obscureText: _obscure,
                prefixIcon: const Icon(Icons.lock_reset_outlined),
                textInputAction: TextInputAction.done,
                validator: (v) =>
                    v != _next.text ? 'Passwords do not match' : null,
                onSubmitted: (_) => _changePassword(),
              ),
              if (_error != null) ...[
                const SizedBox(height: 16),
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
                      const Icon(
                        Icons.error_outline,
                        size: 16,
                        color: AppColors.danger,
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          _error!,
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
              const SizedBox(height: 20),
              AppButton(
                text: 'Change Password',
                icon: Icons.check,
                fullWidth: true,
                isLoading: _isSaving,
                onPressed: _isSaving ? null : _changePassword,
              ),
            ],
          ),
        ),
      );

  Widget _infoCard() {
    final theme = Theme.of(context);

    return SectionCard(
      title: 'How this password is stored',
      icon: Icons.shield_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final point in const [
            'Only a salted PBKDF2-SHA256 hash is written to disk — the '
                'password itself is never stored.',
            'Everything stays on this computer. Nothing is sent anywhere, '
                'and the application never needs an internet connection.',
            'Repeated wrong attempts lock the admin area for a short '
                'period.',
            'There is no recovery: if this password is forgotten, the '
                'financial screens cannot be opened. Keep a note of it '
                'somewhere safe.',
          ])
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.check_circle_outline,
                    size: 14,
                    color: theme.colorScheme.onSurface
                        .withValues(alpha: .4),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      point,
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.5,
                        color: theme.colorScheme.onSurface
                            .withValues(alpha: .65),
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
