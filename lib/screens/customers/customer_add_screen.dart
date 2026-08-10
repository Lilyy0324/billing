import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/customer.dart';
import '../../providers/customer_provider.dart';
import '../../theme/app_colors.dart';
import '../../widgets/common/app_button.dart';
import '../../widgets/common/app_text_field.dart';
import '../../widgets/common/confirmation_dialog.dart';
import '../../widgets/common/empty_state.dart';

/// Adds or edits a customer.
///
/// Only the name is required. A second-hand shop takes plenty of walk-ins
/// who will give a name but not a phone number, and refusing to record
/// them at all would be worse than an incomplete record.
///
/// The phone number is checked against existing customers as it is typed,
/// so the directory does not accumulate three copies of the same person.
class CustomerAddScreen extends StatefulWidget {
  /// Existing customer when editing; `null` when adding.
  final Customer? initial;

  const CustomerAddScreen({super.key, this.initial});

  @override
  State<CustomerAddScreen> createState() => _CustomerAddScreenState();
}

class _CustomerAddScreenState extends State<CustomerAddScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _address = TextEditingController();
  final _notes = TextEditingController();

  Customer? _duplicate;
  bool _isSaving = false;

  bool get _isEditing => widget.initial != null;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    if (initial != null) {
      _name.text = initial.name;
      _phone.text = initial.phone;
      _email.text = initial.email;
      _address.text = initial.address;
      _notes.text = initial.notes ?? '';
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _email.dispose();
    _address.dispose();
    _notes.dispose();
    super.dispose();
  }

  void _checkDuplicate(String phone) {
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 10) {
      if (_duplicate != null) setState(() => _duplicate = null);
      return;
    }

    final match = context.read<CustomerProvider>().getByPhone(phone);
    // Editing a customer must not flag that customer as its own
    // duplicate.
    final isSelf = match != null && match.id == widget.initial?.id;
    final found = isSelf ? null : match;

    if (found?.id != _duplicate?.id) {
      setState(() => _duplicate = found);
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);

    final provider = context.read<CustomerProvider>();
    final customer = Customer(
      id: widget.initial?.id ?? '',
      name: _name.text.trim(),
      phone: _phone.text.trim(),
      email: _email.text.trim(),
      address: _address.text.trim(),
      notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
      createdAt: widget.initial?.createdAt,
      totalPurchases: widget.initial?.totalPurchases ?? 0,
      purchaseCount: widget.initial?.purchaseCount ?? 0,
      lastPurchaseAt: widget.initial?.lastPurchaseAt,
    );

    try {
      final saved = _isEditing
          ? await provider.updateCustomer(customer)
          : await provider.addCustomer(customer);

      if (!mounted) return;
      AppSnack.success(
        context,
        _isEditing
            ? '${saved.name} updated.'
            : '${saved.name} added to your customers.',
      );
      Navigator.of(context).pop(saved);
    } catch (_) {
      if (mounted) {
        AppSnack.error(
          context,
          'Unable to save the customer. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.read<CustomerProvider>();

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Edit Customer' : 'Add Customer'),
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(28),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  SectionCard(
                    title: 'Customer Details',
                    subtitle: 'Only the name is required',
                    icon: Icons.person_outline,
                    child: Column(
                      children: [
                        AppTextField(
                          controller: _name,
                          label: 'Full Name',
                          isRequired: true,
                          hintText: 'e.g. Anita Sharma',
                          prefixIcon: const Icon(Icons.person_outline),
                          textCapitalization: TextCapitalization.words,
                          textInputAction: TextInputAction.next,
                          autofocus: true,
                          validator: provider.validateName,
                        ),
                        const SizedBox(height: 18),
                        AppTextField(
                          controller: _phone,
                          label: 'Phone',
                          hintText: 'Optional',
                          prefixIcon: const Icon(Icons.phone_outlined),
                          keyboardType: TextInputType.phone,
                          textInputAction: TextInputAction.next,
                          validator: provider.validatePhone,
                          onChanged: _checkDuplicate,
                          helperText: 'Used to recognise returning '
                              'customers at the counter.',
                        ),
                        if (_duplicate != null) ...[
                          const SizedBox(height: 10),
                          _duplicateWarning(),
                        ],
                        const SizedBox(height: 18),
                        AppTextField(
                          controller: _email,
                          label: 'Email',
                          hintText: 'Optional',
                          prefixIcon: const Icon(Icons.mail_outline),
                          keyboardType: TextInputType.emailAddress,
                          textInputAction: TextInputAction.next,
                          validator: provider.validateEmail,
                        ),
                        const SizedBox(height: 18),
                        AppTextField(
                          controller: _address,
                          label: 'Address',
                          hintText: 'Optional',
                          prefixIcon: const Icon(Icons.home_outlined),
                          maxLines: 2,
                        ),
                        const SizedBox(height: 18),
                        AppTextField(
                          controller: _notes,
                          label: 'Notes',
                          hintText: 'Optional',
                          maxLines: 2,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      AppButton.secondary(
                        text: 'Cancel',
                        onPressed: _isSaving
                            ? null
                            : () => Navigator.of(context).pop(),
                      ),
                      const Spacer(),
                      AppButton(
                        text: _isEditing
                            ? 'Save Changes'
                            : 'Add Customer',
                        icon: _isEditing
                            ? Icons.save_outlined
                            : Icons.person_add_alt,
                        size: AppButtonSize.large,
                        isLoading: _isSaving,
                        onPressed: _isSaving ? null : _save,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _duplicateWarning() => Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
        decoration: BoxDecoration(
          color: AppColors.warning.withValues(alpha: .09),
          borderRadius: BorderRadius.circular(7),
          border:
              Border.all(color: AppColors.warning.withValues(alpha: .3)),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.warning_amber_rounded,
              size: 15,
              color: AppColors.warning,
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                '${_duplicate!.name} already has this phone number. '
                'Saving will create a second record for the same person.',
                style: const TextStyle(
                  fontSize: 11.5,
                  height: 1.4,
                  color: AppColors.warning,
                ),
              ),
            ),
          ],
        ),
      );
}
