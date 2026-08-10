import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_colors.dart';
import '../../utils/constants.dart';
import '../../widgets/common/app_button.dart';
import '../../widgets/common/app_text_field.dart';

/// Staff sign-in.
///
/// A split layout rather than a centred phone card: the left panel
/// carries the branding and the right holds a compact form, which is what
/// a desktop application looks like.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController(text: AppConstants.defaultEmail);
  final _password = TextEditingController();

  bool _obscurePassword = true;
  bool _isSubmitting = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSubmitting = true;
      _error = null;
    });

    final error = await context.read<AuthProvider>().login(
          _email.text.trim(),
          _password.text,
        );

    if (!mounted) return;
    setState(() {
      _isSubmitting = false;
      _error = error;
    });

    if (error == null) {
      Navigator.of(context)
          .pushNamedAndRemoveUntil(AppRoutes.home, (route) => false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Row(
        children: [
          // Branding panel — hidden on a narrow window so the form is
          // never squeezed.
          if (MediaQuery.of(context).size.width > 860)
            Expanded(flex: 5, child: _brandPanel()),
          Expanded(
            flex: 4,
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(40),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 380),
                  child: _form(context),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _brandPanel() => Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              AppColors.sidebar,
              AppColors.primaryDark,
              AppColors.primary,
            ],
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(52),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: .13),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Icon(
                  Icons.smartphone,
                  size: 40,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 30),
              const Text(
                AppConstants.appName,
                style: TextStyle(
                  fontSize: 34,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                  letterSpacing: -0.8,
                  height: 1.15,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                AppConstants.appTagline,
                style: TextStyle(
                  fontSize: 15,
                  color: Colors.white.withValues(alpha: .72),
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 44),
              for (final feature in const [
                (Icons.qr_code_2, 'QR stickers for every handset'),
                (Icons.point_of_sale, 'Scan to bill in seconds'),
                (Icons.print_outlined, '80mm thermal receipts'),
                (Icons.wifi_off, 'Works entirely offline'),
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Row(
                    children: [
                      Icon(
                        feature.$1,
                        size: 17,
                        color: Colors.white.withValues(alpha: .8),
                      ),
                      const SizedBox(width: 13),
                      Text(
                        feature.$2,
                        style: TextStyle(
                          fontSize: 13.5,
                          color: Colors.white.withValues(alpha: .8),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      );

  Widget _form(BuildContext context) {
    final theme = Theme.of(context);

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'Sign in',
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Enter your staff credentials to continue.',
            style: TextStyle(
              fontSize: 13,
              color: theme.colorScheme.onSurface.withValues(alpha: .55),
            ),
          ),
          const SizedBox(height: 30),
          AppTextField(
            controller: _email,
            label: 'Email',
            isRequired: true,
            hintText: 'you@shop.local',
            prefixIcon: const Icon(Icons.mail_outline),
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            autofocus: true,
            validator: (v) => context.read<AuthProvider>().validateEmail(v),
          ),
          const SizedBox(height: 18),
          AppTextField(
            controller: _password,
            label: 'Password',
            isRequired: true,
            hintText: 'Enter your password',
            obscureText: _obscurePassword,
            prefixIcon: const Icon(Icons.lock_outline),
            textInputAction: TextInputAction.done,
            suffixIcon: IconButton(
              icon: Icon(
                _obscurePassword
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
                size: 18,
              ),
              onPressed: () =>
                  setState(() => _obscurePassword = !_obscurePassword),
            ),
            validator: (v) =>
                context.read<AuthProvider>().validatePassword(v),
            onSubmitted: (_) => _submit(),
          ),
          if (_error != null) ...[
            const SizedBox(height: 16),
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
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
          const SizedBox(height: 26),
          AppButton(
            text: 'Sign in',
            icon: Icons.login,
            size: AppButtonSize.large,
            fullWidth: true,
            isLoading: _isSubmitting,
            onPressed: _submit,
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                'No account yet?',
                style: TextStyle(
                  fontSize: 12.5,
                  color:
                      theme.colorScheme.onSurface.withValues(alpha: .55),
                ),
              ),
              TextButton(
                onPressed: () =>
                    Navigator.pushNamed(context, AppRoutes.register),
                child: const Text('Create one'),
              ),
            ],
          ),
          const SizedBox(height: 22),
          // First-run hint for the seeded staff account, which is created
          // automatically and could not otherwise be discovered. The
          // *admin* password is deliberately not published anywhere — it
          // is generated per installation and shown once.
          Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.info_outline,
                  size: 15,
                  color:
                      theme.colorScheme.onSurface.withValues(alpha: .5),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    'First time? Sign in with '
                    '${AppConstants.defaultEmail} / '
                    '${AppConstants.defaultPassword}, then create your '
                    'own staff account.',
                    style: TextStyle(
                      fontSize: 11.5,
                      height: 1.45,
                      color: theme.colorScheme.onSurface
                          .withValues(alpha: .6),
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
