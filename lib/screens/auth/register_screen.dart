import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../theme/app_colors.dart';
import '../../widgets/common/app_button.dart';
import '../../widgets/common/app_text_field.dart';
import '../../widgets/common/confirmation_dialog.dart';

/// Creates an additional staff account.
///
/// Staff accounts are for identifying who is at the counter — they carry
/// no financial privileges at all. Adding one never grants access to
/// profit or cost data, which stays behind the separate admin password.
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirmPassword = TextEditingController();

  bool _obscurePassword = true;
  bool _isSubmitting = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _confirmPassword.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSubmitting = true;
      _error = null;
    });

    final error = await context.read<AuthProvider>().register(
          _email.text.trim(),
          _name.text.trim(),
          _password.text,
        );

    if (!mounted) return;
    setState(() {
      _isSubmitting = false;
      _error = error;
    });

    if (error == null) {
      AppSnack.success(
        context,
        'Account created. You can now sign in as ${_email.text.trim()}.',
      );
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final auth = context.read<AuthProvider>();

    return Scaffold(
      appBar: AppBar(title: const Text('Create Staff Account')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(36),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Each person at the counter should have their own '
                    'account, so stock changes and sales can be traced '
                    'back to whoever made them.',
                    style: TextStyle(
                      fontSize: 12.5,
                      height: 1.5,
                      color: theme.colorScheme.onSurface
                          .withValues(alpha: .6),
                    ),
                  ),
                  const SizedBox(height: 26),
                  AppTextField(
                    controller: _name,
                    label: 'Full Name',
                    isRequired: true,
                    hintText: 'e.g. Ravi Kumar',
                    prefixIcon: const Icon(Icons.person_outline),
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    autofocus: true,
                    validator: auth.validateName,
                  ),
                  const SizedBox(height: 18),
                  AppTextField(
                    controller: _email,
                    label: 'Email',
                    isRequired: true,
                    hintText: 'name@shop.local',
                    prefixIcon: const Icon(Icons.mail_outline),
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    validator: auth.validateEmail,
                    helperText: 'Used to sign in. Does not need to be a '
                        'real email address.',
                  ),
                  const SizedBox(height: 18),
                  AppTextField(
                    controller: _password,
                    label: 'Password',
                    isRequired: true,
                    obscureText: _obscurePassword,
                    prefixIcon: const Icon(Icons.lock_outline),
                    textInputAction: TextInputAction.next,
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscurePassword
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                        size: 18,
                      ),
                      onPressed: () => setState(
                        () => _obscurePassword = !_obscurePassword,
                      ),
                    ),
                    validator: auth.validatePassword,
                  ),
                  const SizedBox(height: 18),
                  AppTextField(
                    controller: _confirmPassword,
                    label: 'Confirm Password',
                    isRequired: true,
                    obscureText: _obscurePassword,
                    prefixIcon: const Icon(Icons.lock_reset_outlined),
                    textInputAction: TextInputAction.done,
                    validator: (v) => auth.validateConfirmPassword(
                      _password.text,
                      v,
                    ),
                    onSubmitted: (_) => _submit(),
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
                  const SizedBox(height: 26),
                  AppButton(
                    text: 'Create Account',
                    icon: Icons.person_add_alt,
                    size: AppButtonSize.large,
                    fullWidth: true,
                    isLoading: _isSubmitting,
                    onPressed: _submit,
                  ),
                  const SizedBox(height: 10),
                  AppButton.secondary(
                    text: 'Cancel',
                    fullWidth: true,
                    onPressed: () => Navigator.of(context).pop(),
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
