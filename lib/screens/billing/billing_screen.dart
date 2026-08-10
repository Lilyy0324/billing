import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/bill.dart';
import '../../providers/auth_provider.dart';
import '../../providers/billing_provider.dart';
import '../../providers/customer_provider.dart';
import '../../providers/dashboard_provider.dart';
import '../../providers/mobile_provider.dart';
import '../../providers/printer_provider.dart';
import '../../providers/settings_provider.dart';
import '../../routes/app_routes.dart';
import '../../services/scanner/qr_scanner_service.dart';
import '../../theme/app_colors.dart';
import '../../utils/constants.dart';
import '../../utils/formatters.dart';
import '../../widgets/billing/bill_item_card.dart';
import '../../widgets/billing/bill_summary.dart';
import '../../widgets/billing/customer_selector.dart';
import '../../widgets/common/app_button.dart';
import '../../widgets/common/app_dropdown.dart';
import '../../widgets/common/app_text_field.dart';
import '../../widgets/common/confirmation_dialog.dart';
import '../../widgets/common/empty_state.dart';
import '../../widgets/printers/printer_status.dart';
import '../mobile/mobile_search_screen.dart';

/// The point-of-sale screen.
///
/// The whole screen is wrapped in a [ScannerListener], so a handheld scan
/// adds the handset to the bill wherever focus happens to be — staff do
/// not have to click into a box first. The manual-entry field routes
/// through exactly the same lookup, so a typed ID and a scanned one
/// behave identically.
///
/// Layout is two columns: scanning and the item list on the left, the
/// customer, payment and totals on the right. Both stay visible, which
/// is what a counter needs — the total should never be a scroll away.
class BillingScreen extends StatefulWidget {
  final bool embedded;

  const BillingScreen({super.key, this.embedded = false});

  @override
  State<BillingScreen> createState() => _BillingScreenState();
}

class _BillingScreenState extends State<BillingScreen> {
  final _scanController = TextEditingController();
  final _scanFocus = FocusNode();
  final _discountController = TextEditingController();
  final _taxController = TextEditingController();
  final _paidController = TextEditingController();

  String? _scanFeedback;
  bool _scanFailed = false;
  bool _isCompleting = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final tax = context.read<SettingsProvider>().shop.defaultTaxPercentage;
      if (tax > 0) {
        _taxController.text = tax.toStringAsFixed(0);
        context.read<BillingProvider>().setTaxPercentage(tax);
      }
    });
  }

  @override
  void dispose() {
    _scanController.dispose();
    _scanFocus.dispose();
    _discountController.dispose();
    _taxController.dispose();
    _paidController.dispose();
    super.dispose();
  }

  // ─── Adding handsets ────────────────────────────────────────

  /// Single entry point for scanned and typed codes.
  Future<void> _addByCode(String rawCode) async {
    final code = rawCode.trim();
    if (code.isEmpty) return;

    final billing = context.read<BillingProvider>();
    var result = billing.addByScan(code);

    // A reserved handset needs an explicit override before it can be
    // sold to someone else.
    if (result.needsConfirmation && result.mobile != null) {
      final confirmed = await ConfirmationDialog.show(
        context,
        title: 'Mobile is reserved',
        message: result.message!,
        detail: '${result.mobile!.internalId} · '
            '${result.mobile!.displayName}',
        confirmLabel: 'Sell anyway',
        icon: Icons.bookmark_outline,
      );
      if (!confirmed || !mounted) {
        _setFeedback('Not added — ${result.mobile!.internalId} stays '
            'reserved.', isError: false);
        return;
      }
      result = billing.addMobile(result.mobile!, force: true);
    }

    if (!mounted) return;

    if (result.added) {
      _setFeedback(
        'Added ${result.mobile!.internalId} — '
        '${result.mobile!.shortName}.',
        isError: false,
      );
      _scanController.clear();
    } else {
      _setFeedback(result.message ?? 'That mobile could not be added.',
          isError: true);
    }
  }

  void _setFeedback(String message, {required bool isError}) {
    setState(() {
      _scanFeedback = message;
      _scanFailed = isError;
    });
  }

  Future<void> _browseStock() async {
    final mobile = await MobileSearchScreen.pick(context);
    if (mobile == null || !mounted) return;
    await _addByCode(mobile.internalId);
  }

  // ─── Checkout ───────────────────────────────────────────────

  Future<void> _completeSale() async {
    final billing = context.read<BillingProvider>();
    if (!billing.hasItems) {
      _setFeedback('Scan or add at least one mobile first.', isError: true);
      return;
    }

    setState(() => _isCompleting = true);

    // Link the sale to a customer record when a phone number was given,
    // so the purchase shows up in their history.
    if (billing.customerId.isEmpty &&
        billing.customerPhone.trim().isNotEmpty) {
      final customer = await context.read<CustomerProvider>().findOrCreate(
            name: billing.customerName,
            phone: billing.customerPhone,
          );
      if (!mounted) return;
      billing.setCustomer(id: customer.id, name: customer.name);
    }

    if (!mounted) return;
    final bill = await billing.completeSale(
      performedBy: context.read<AuthProvider>().userName,
    );

    if (!mounted) return;
    setState(() => _isCompleting = false);

    if (bill == null) {
      AppSnack.error(
        context,
        billing.lastError ?? 'Unable to complete the sale.',
      );
      return;
    }

    // Reset the local controls; the provider has already cleared itself.
    _discountController.clear();
    _paidController.clear();
    _setFeedback('${bill.billNumber} completed.', isError: false);

    await context.read<MobileProvider>().load();
    if (!mounted) return;
    await context.read<DashboardProvider>().refresh();
    if (!mounted) return;

    // Print immediately, then show the bill. Printing first means the
    // customer's receipt is already coming out while staff review.
    await _printReceipt(bill);
    if (!mounted) return;

    await Navigator.pushNamed(
      context,
      AppRoutes.billPreview,
      arguments: bill,
    );
  }

  Future<void> _printReceipt(Bill bill) async {
    final printer = context.read<PrinterProvider>();
    final shop = context.read<SettingsProvider>().shop;

    if (!printer.settings.hasThermalPrinter) {
      AppSnack.warning(
        context,
        'Bill saved. Please select a thermal printer in Settings to '
        'print receipts.',
      );
      return;
    }

    final error = await printer.printReceipt(bill, shop: shop);
    if (!mounted) return;

    if (error == null) {
      AppSnack.success(
        context,
        '${bill.billNumber} saved and sent to the printer.',
      );
    } else {
      AppSnack.error(context, 'Bill saved, but printing failed: $error');
    }
  }

  Future<void> _clearBill() async {
    final confirmed = await ConfirmationDialog.show(
      context,
      title: 'Clear this bill?',
      message: 'All items and customer details on this bill will be '
          'removed. Nothing has been saved yet.',
      confirmLabel: 'Clear',
      isDestructive: true,
      icon: Icons.delete_sweep_outlined,
    );
    if (!confirmed || !mounted) return;

    context.read<BillingProvider>().clearCurrentBill();
    _discountController.clear();
    _paidController.clear();
    _scanController.clear();
    _setFeedback('Bill cleared.', isError: false);
  }

  // ─── Build ──────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final billing = context.watch<BillingProvider>();

    final body = ScannerListener(
      onScan: _addByCode,
      child: Column(
        children: [
          _header(context, billing),
          const Divider(height: 1),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(flex: 3, child: _leftPane(billing)),
                const VerticalDivider(width: 1),
                SizedBox(width: 380, child: _rightPane(billing)),
              ],
            ),
          ),
        ],
      ),
    );

    if (widget.embedded) {
      return Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        body: body,
      );
    }
    return Scaffold(
      appBar: AppBar(title: const Text('New Bill')),
      body: body,
    );
  }

  Widget _header(BuildContext context, BillingProvider billing) {
    final theme = Theme.of(context);

    return Container(
      color: theme.colorScheme.surface,
      padding: const EdgeInsets.fromLTRB(20, 15, 20, 15),
      child: Row(
        children: [
          if (widget.embedded) ...[
            const Text(
              'New Bill',
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
            ),
            const SizedBox(width: 16),
          ],
          Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: theme.colorScheme.primary.withValues(alpha: .09),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              billing.previewBillNumber,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.5,
                color: theme.colorScheme.primary,
              ),
            ),
          ),
          const Spacer(),
          if (billing.hasItems)
            AppButton.secondary(
              text: 'Clear Bill',
              icon: Icons.delete_sweep_outlined,
              size: AppButtonSize.small,
              onPressed: _clearBill,
            ),
        ],
      ),
    );
  }

  Widget _leftPane(BillingProvider billing) {
    return Column(
      children: [
        _scanBar(),
        Expanded(child: _itemList(billing)),
      ],
    );
  }

  Widget _scanBar() {
    final theme = Theme.of(context);

    return Container(
      color: theme.colorScheme.surface,
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: AppTextField(
                  controller: _scanController,
                  focusNode: _scanFocus,
                  label: 'Scan QR sticker or enter internal ID / IMEI',
                  hintText: 'e.g. MOB-000127',
                  autofocus: true,
                  prefixIcon: const Icon(Icons.qr_code_scanner),
                  textInputAction: TextInputAction.done,
                  onSubmitted: _addByCode,
                ),
              ),
              const SizedBox(width: 10),
              Padding(
                padding: const EdgeInsets.only(top: 24),
                child: AppButton(
                  text: 'Add',
                  icon: Icons.add,
                  onPressed: () => _addByCode(_scanController.text),
                ),
              ),
              const SizedBox(width: 8),
              Padding(
                padding: const EdgeInsets.only(top: 24),
                child: AppButton.secondary(
                  text: 'Browse Stock',
                  icon: Icons.search,
                  onPressed: _browseStock,
                ),
              ),
            ],
          ),
          if (_scanFeedback != null) ...[
            const SizedBox(height: 11),
            Container(
              width: double.infinity,
              padding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: (_scanFailed ? AppColors.danger : AppColors.success)
                    .withValues(alpha: .08),
                borderRadius: BorderRadius.circular(7),
                border: Border.all(
                  color: (_scanFailed
                          ? AppColors.danger
                          : AppColors.success)
                      .withValues(alpha: .28),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    _scanFailed
                        ? Icons.error_outline
                        : Icons.check_circle_outline,
                    size: 16,
                    color: _scanFailed
                        ? AppColors.danger
                        : AppColors.success,
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      _scanFeedback!,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: _scanFailed
                            ? AppColors.danger
                            : AppColors.success,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _itemList(BillingProvider billing) {
    if (!billing.hasItems) {
      return const EmptyState(
        icon: Icons.qr_code_scanner,
        title: 'Scan a handset to begin',
        message: 'Point the handheld scanner at the QR sticker on the '
            'phone. It will be identified and added to this bill '
            'automatically.',
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      itemCount: billing.items.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, i) {
        final item = billing.items[i];
        return BillItemCard(
          item: item,
          index: i,
          onRemove: () {
            billing.removeItem(item.mobileInternalId);
            _setFeedback(
              'Removed ${item.mobileInternalId} from the bill.',
              isError: false,
            );
          },
          onDiscountChanged: (discount) =>
              billing.setLineDiscount(item.mobileInternalId, discount),
          onTap: () => Navigator.pushNamed(
            context,
            AppRoutes.mobileDetails,
            arguments: item.mobileInternalId,
          ),
        );
      },
    );
  }

  Widget _rightPane(BillingProvider billing) {
    final theme = Theme.of(context);
    final printer = context.watch<PrinterProvider>();
    final customers = context.watch<CustomerProvider>();

    return Container(
      color: theme.colorScheme.surface,
      child: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
              children: [
                _sectionLabel('CUSTOMER'),
                const SizedBox(height: 10),
                CustomerSelector(
                  customerName: billing.customerName,
                  customerPhone: billing.customerPhone,
                  findByPhone: customers.getByPhone,
                  onChanged: ({String? id, String? name, String? phone}) =>
                      billing.setCustomer(id: id, name: name, phone: phone),
                  onBrowse: () async {
                    final picked = await CustomerPickerDialog.show(
                      context,
                      customers.allCustomers,
                    );
                    if (picked == null || !mounted) return;
                    billing.setCustomer(
                      id: picked.id,
                      name: picked.name,
                      phone: picked.phone,
                    );
                  },
                ),
                const SizedBox(height: 22),
                _sectionLabel('DISCOUNT & TAX'),
                const SizedBox(height: 10),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: AppTextField(
                        controller: _discountController,
                        label: 'Bill discount',
                        hintText: '0',
                        prefixText: '${AppConstants.currencySymbol} ',
                        keyboardType:
                            const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: [MoneyInputFormatter()],
                        onChanged: (v) => billing
                            .setBillDiscount(Formatters.parseMoney(v)),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: AppTextField(
                        controller: _taxController,
                        label: 'Tax',
                        hintText: '0',
                        suffixIcon: const Padding(
                          padding: EdgeInsets.only(right: 12),
                          child: Icon(Icons.percent, size: 14),
                        ),
                        keyboardType:
                            const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: [MoneyInputFormatter()],
                        onChanged: (v) => billing
                            .setTaxPercentage(Formatters.parseMoney(v)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 22),
                _sectionLabel('PAYMENT'),
                const SizedBox(height: 10),
                AppDropdown<String>(
                  value: billing.paymentMethod,
                  items: AppConstants.paymentMethods,
                  itemLabel: (m) => m,
                  prefixIcon: Icons.account_balance_wallet_outlined,
                  onChanged: (m) {
                    if (m != null) billing.setPaymentMethod(m);
                  },
                ),
                const SizedBox(height: 12),
                AppTextField(
                  controller: _paidController,
                  label: 'Amount received',
                  hintText: 'Leave blank if paid in full',
                  prefixText: '${AppConstants.currencySymbol} ',
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [MoneyInputFormatter()],
                  onChanged: (v) => billing.setAmountPaid(
                    v.trim().isEmpty ? null : Formatters.parseMoney(v),
                  ),
                ),
                const SizedBox(height: 10),
                CheckboxListTile(
                  value: billing.roundToWholeRupee,
                  onChanged: (v) =>
                      billing.setRoundToWholeRupee(v ?? true),
                  title: const Text(
                    'Round to nearest rupee',
                    style: TextStyle(fontSize: 12.5),
                  ),
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
            child: Column(
              children: [
                BillSummary(
                  totals: billing.totals,
                  amountPaid: billing.amountPaid,
                ),
                const SizedBox(height: 14),
                if (!printer.settings.hasThermalPrinter) ...[
                  PrinterWarningBanner(
                    message: 'No thermal printer selected — the bill will '
                        'be saved but not printed.',
                    onOpenSettings: () => Navigator.pushNamed(
                      context,
                      AppRoutes.printerSettings,
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                AppButton.success(
                  text: billing.hasItems
                      ? 'Complete Sale  ·  '
                          '${Formatters.money(billing.grandTotal)}'
                      : 'Complete Sale',
                  icon: Icons.check_circle_outline,
                  size: AppButtonSize.large,
                  fullWidth: true,
                  isLoading: _isCompleting || billing.isSaving,
                  onPressed:
                      billing.hasItems && !_isCompleting ? _completeSale : null,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionLabel(String text) => Text(
        text,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.7,
          color: Theme.of(context)
              .colorScheme
              .onSurface
              .withValues(alpha: .45),
        ),
      );
}
