import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/shop_settings.dart';
import '../../providers/settings_provider.dart';
import '../../utils/formatters.dart';
import '../../utils/validators.dart';
import '../../widgets/common/app_button.dart';
import '../../widgets/common/app_text_field.dart';
import '../../widgets/common/confirmation_dialog.dart';
import '../../widgets/common/empty_state.dart';

/// Shop identity: the details printed on every bill and invoice.
///
/// A live preview of the receipt header sits alongside the form, because
/// this is the one screen where the *output* is the whole point — an
/// address that wraps badly on an 80mm roll is much easier to spot here
/// than after printing fifty receipts.
class ShopSettingsScreen extends StatefulWidget {
  const ShopSettingsScreen({super.key});

  @override
  State<ShopSettingsScreen> createState() => _ShopSettingsScreenState();
}

class _ShopSettingsScreenState extends State<ShopSettingsScreen> {
  final _formKey = GlobalKey<FormState>();
  final _shopName = TextEditingController();
  final _address = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _gstin = TextEditingController();
  final _billFooter = TextEditingController();
  final _billTerms = TextEditingController();
  final _tax = TextEditingController();

  bool _isSaving = false;
  bool _isDirty = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _populate());
  }

  void _populate() {
    if (!mounted) return;
    final shop = context.read<SettingsProvider>().shop;
    setState(() {
      _shopName.text = shop.shopName;
      _address.text = shop.address;
      _phone.text = shop.phone;
      _email.text = shop.email;
      _gstin.text = shop.gstin;
      _billFooter.text = shop.billFooter;
      _billTerms.text = shop.billTerms;
      _tax.text = shop.defaultTaxPercentage == 0
          ? ''
          : shop.defaultTaxPercentage.toStringAsFixed(0);
      _isDirty = false;
    });
  }

  @override
  void dispose() {
    for (final controller in [
      _shopName, _address, _phone, _email, _gstin,
      _billFooter, _billTerms, _tax,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  void _markDirty() {
    if (!_isDirty) setState(() => _isDirty = true);
    // Rebuild anyway so the live preview follows every keystroke.
    setState(() {});
  }

  /// A settings object built from the current field values, used for
  /// both saving and the preview.
  ShopSettings get _draft => ShopSettings(
        shopName: _shopName.text.trim(),
        address: _address.text.trim(),
        phone: _phone.text.trim(),
        email: _email.text.trim(),
        gstin: _gstin.text.trim(),
        billFooter: _billFooter.text.trim(),
        billTerms: _billTerms.text.trim(),
        logoPath: context.read<SettingsProvider>().shop.logoPath,
        defaultTaxPercentage: Formatters.parseMoney(_tax.text),
      );

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);
    try {
      await context.read<SettingsProvider>().saveShop(_draft);
      if (!mounted) return;
      setState(() => _isDirty = false);
      AppSnack.success(context, 'Shop details saved.');
    } catch (_) {
      if (mounted) {
        AppSnack.error(
          context,
          'Unable to save the shop details. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Shop Settings')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1080),
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              LayoutBuilder(
                builder: (context, constraints) {
                  final isWide = constraints.maxWidth > 820;
                  final form = _form();
                  final preview = _preview();

                  if (!isWide) {
                    return Column(
                      children: [form, const SizedBox(height: 16), preview],
                    );
                  }
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: form),
                      const SizedBox(width: 16),
                      SizedBox(width: 300, child: preview),
                    ],
                  );
                },
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  AppButton.secondary(
                    text: 'Reset',
                    icon: Icons.undo,
                    onPressed: _isSaving ? null : _populate,
                  ),
                  const Spacer(),
                  AppButton(
                    text: 'Save Shop Details',
                    icon: Icons.save_outlined,
                    size: AppButtonSize.large,
                    isLoading: _isSaving,
                    onPressed: _isSaving ? null : _save,
                  ),
                ],
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _form() => Form(
        key: _formKey,
        child: Column(
          children: [
            SectionCard(
              title: 'Shop Identity',
              subtitle: 'Printed at the top of every bill',
              icon: Icons.storefront_outlined,
              child: Column(
                children: [
                  AppTextField(
                    controller: _shopName,
                    label: 'Shop Name',
                    isRequired: true,
                    hintText: 'e.g. Sharma Mobile Point',
                    prefixIcon: const Icon(Icons.storefront_outlined),
                    textCapitalization: TextCapitalization.words,
                    validator: (v) =>
                        Validators.required(v, 'Shop name'),
                    onChanged: (_) => _markDirty(),
                  ),
                  const SizedBox(height: 18),
                  AppTextField(
                    controller: _address,
                    label: 'Address',
                    hintText: 'Street, area, city — one line per row',
                    prefixIcon: const Icon(Icons.location_on_outlined),
                    maxLines: 3,
                    onChanged: (_) => _markDirty(),
                    helperText: 'Each line prints separately on the '
                        'receipt.',
                  ),
                  const SizedBox(height: 18),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: AppTextField(
                          controller: _phone,
                          label: 'Phone',
                          hintText: '+91 00000 00000',
                          prefixIcon: const Icon(Icons.phone_outlined),
                          keyboardType: TextInputType.phone,
                          onChanged: (_) => _markDirty(),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: AppTextField(
                          controller: _email,
                          label: 'Email',
                          hintText: 'Optional',
                          prefixIcon: const Icon(Icons.mail_outline),
                          keyboardType: TextInputType.emailAddress,
                          validator: (v) => Validators.email(v),
                          onChanged: (_) => _markDirty(),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: AppTextField(
                          controller: _gstin,
                          label: 'GSTIN',
                          hintText: 'Optional',
                          prefixIcon: const Icon(Icons.badge_outlined),
                          onChanged: (_) => _markDirty(),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: AppTextField(
                          controller: _tax,
                          label: 'Default tax on new bills',
                          hintText: '0',
                          prefixIcon: const Icon(Icons.percent),
                          keyboardType: TextInputType.number,
                          validator: Validators.percentage,
                          onChanged: (_) => _markDirty(),
                          helperText: 'Leave at 0 if you sell under the '
                              'margin scheme.',
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            SectionCard(
              title: 'Bill Footer',
              subtitle: 'Printed at the bottom of every receipt',
              icon: Icons.notes_outlined,
              child: Column(
                children: [
                  AppTextField(
                    controller: _billFooter,
                    label: 'Thank-you message',
                    hintText: 'e.g. Thank you for your purchase!',
                    prefixIcon: const Icon(Icons.favorite_outline),
                    onChanged: (_) => _markDirty(),
                  ),
                  const SizedBox(height: 18),
                  AppTextField(
                    controller: _billTerms,
                    label: 'Terms & warranty policy',
                    hintText: 'Optional — e.g. 3 months shop warranty on '
                        'motherboard only. No warranty on physical or '
                        'water damage.',
                    maxLines: 3,
                    onChanged: (_) => _markDirty(),
                    helperText: 'Prints in small type at the foot of the '
                        'receipt.',
                  ),
                ],
              ),
            ),
          ],
        ),
      );

  /// A rough on-screen rendering of the printed receipt header, so the
  /// effect of each field is visible immediately.
  Widget _preview() {
    final shop = _draft;

    return SectionCard(
      title: 'Receipt Preview',
      subtitle: 'How the header will print',
      icon: Icons.receipt_outlined,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Column(
          children: [
            Text(
              shop.shopName.isEmpty ? 'Shop Name' : shop.shopName,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: Colors.black,
              ),
            ),
            const SizedBox(height: 3),
            for (final line in shop.addressLines)
              Text(
                line,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 9, color: Colors.black),
              ),
            if (shop.phone.trim().isNotEmpty)
              Text(
                'Ph: ${shop.phone}',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 9, color: Colors.black),
              ),
            if (shop.hasEmail)
              Text(
                shop.email,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 9, color: Colors.black),
              ),
            if (shop.hasGstin)
              Text(
                'GSTIN: ${shop.gstin}',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 9, color: Colors.black),
              ),
            const SizedBox(height: 8),
            const Divider(height: 1, color: Colors.black26),
            const SizedBox(height: 8),
            const Text(
              '… bill items and totals …',
              style: TextStyle(
                fontSize: 9,
                fontStyle: FontStyle.italic,
                color: Colors.black45,
              ),
            ),
            const SizedBox(height: 8),
            const Divider(height: 1, color: Colors.black26),
            const SizedBox(height: 8),
            Text(
              shop.billFooter.isEmpty
                  ? 'Thank you!'
                  : shop.billFooter,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: Colors.black,
              ),
            ),
            if (shop.hasTerms) ...[
              const SizedBox(height: 5),
              Text(
                shop.billTerms,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 8, color: Colors.black87),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
