import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/bill.dart';
import '../../providers/admin_provider.dart';
import '../../providers/customer_provider.dart';
import '../../providers/printer_provider.dart';
import '../../providers/settings_provider.dart';
import '../../routes/app_routes.dart';
import '../../services/pdf/pdf_service.dart';
import '../../theme/app_colors.dart';
import '../../utils/date_utils.dart';
import '../../utils/formatters.dart';
import '../../widgets/common/app_button.dart';
import '../../widgets/common/confirmation_dialog.dart';
import '../../widgets/common/empty_state.dart';

/// A saved bill.
///
/// Shown after checkout and from bill history, with the same actions in
/// both cases: reprint the 80mm receipt, export an A4 PDF invoice, or
/// jump to the handset or customer involved.
///
/// The customer-facing view carries no cost or profit. An unlocked admin
/// additionally sees the margin on the sale, which is why the check is
/// against `AdminProvider.isUnlocked` rather than a local flag.
class BillPreviewScreen extends StatefulWidget {
  final Bill bill;

  const BillPreviewScreen({super.key, required this.bill});

  @override
  State<BillPreviewScreen> createState() => _BillPreviewScreenState();
}

class _BillPreviewScreenState extends State<BillPreviewScreen> {
  bool _isPrinting = false;
  bool _isExporting = false;

  Bill get bill => widget.bill;

  Future<void> _reprint() async {
    setState(() => _isPrinting = true);

    final printer = context.read<PrinterProvider>();
    final shop = context.read<SettingsProvider>().shop;
    final error = await printer.printReceipt(
      bill,
      shop: shop,
      isReprint: true,
    );

    if (!mounted) return;
    setState(() => _isPrinting = false);

    if (error == null) {
      AppSnack.success(context, 'Receipt sent to the printer.');
    } else {
      AppSnack.error(context, error);
    }
  }

  Future<void> _exportPdf() async {
    setState(() => _isExporting = true);
    try {
      await PdfService().shareBill(
        bill,
        shop: context.read<SettingsProvider>().shop,
      );
    } catch (_) {
      if (mounted) {
        AppSnack.error(context, 'Unable to create the PDF invoice.');
      }
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  void _openCustomer() {
    final customer =
        context.read<CustomerProvider>().getById(bill.customerId);
    if (customer == null) {
      AppSnack.warning(
        context,
        'That customer record no longer exists. The bill still shows '
        'the name and phone it was created with.',
      );
      return;
    }
    Navigator.pushNamed(
      context,
      AppRoutes.customerDetails,
      arguments: customer,
    );
  }

  Future<void> _printA4() async {
    try {
      await PdfService().printBill(
        bill,
        shop: context.read<SettingsProvider>().shop,
        isReprint: true,
      );
    } catch (_) {
      if (mounted) {
        AppSnack.error(context, 'Unable to open the print dialog.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isAdmin = context.watch<AdminProvider>().isUnlocked;

    return Scaffold(
      appBar: AppBar(
        title: Text('Bill ${bill.billNumber}'),
        actions: [
          AppButton.secondary(
            text: 'Export PDF',
            icon: Icons.picture_as_pdf_outlined,
            size: AppButtonSize.small,
            isLoading: _isExporting,
            onPressed: _exportPdf,
          ),
          const SizedBox(width: 10),
          AppButton(
            text: 'Reprint Receipt',
            icon: Icons.print,
            size: AppButtonSize.small,
            isLoading: _isPrinting,
            onPressed: _reprint,
          ),
          const SizedBox(width: 16),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1000),
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              _successBanner(),
              const SizedBox(height: 16),
              LayoutBuilder(
                builder: (context, constraints) {
                  final isWide = constraints.maxWidth > 820;
                  final left = Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _itemsCard(),
                      const SizedBox(height: 16),
                      _totalsCard(isAdmin),
                    ],
                  );
                  final right = Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _detailsCard(),
                      const SizedBox(height: 16),
                      _actionsCard(),
                    ],
                  );

                  if (!isWide) {
                    return Column(
                      children: [right, const SizedBox(height: 16), left],
                    );
                  }
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 3, child: left),
                      const SizedBox(width: 16),
                      SizedBox(width: 320, child: right),
                    ],
                  );
                },
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _successBanner() => Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
        decoration: BoxDecoration(
          color: AppColors.success.withValues(alpha: .08),
          borderRadius: BorderRadius.circular(10),
          border:
              Border.all(color: AppColors.success.withValues(alpha: .28)),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.check_circle_outline,
              size: 22,
              color: AppColors.success,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Bill ${bill.billNumber} saved',
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${bill.itemCount} '
                    'handset${bill.itemCount == 1 ? '' : 's'} marked sold '
                    'and removed from available stock.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: Theme.of(context)
                          .colorScheme
                          .onSurface
                          .withValues(alpha: .62),
                    ),
                  ),
                ],
              ),
            ),
            Text(
              Formatters.money(bill.grandTotal),
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: AppColors.success,
              ),
            ),
          ],
        ),
      );

  Widget _itemsCard() => SectionCard(
        title: 'Items Sold',
        subtitle: '${bill.itemCount} handset'
            '${bill.itemCount == 1 ? '' : 's'}',
        icon: Icons.smartphone_outlined,
        padding: EdgeInsets.zero,
        child: Column(
          children: [
            for (var i = 0; i < bill.items.length; i++) ...[
              if (i > 0) const Divider(height: 1, indent: 18),
              InkWell(
                onTap: () => Navigator.pushNamed(
                  context,
                  AppRoutes.mobileDetails,
                  arguments: bill.items[i].mobileInternalId,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 14,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 24,
                        height: 24,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: Theme.of(context)
                              .colorScheme
                              .primary
                              .withValues(alpha: .1),
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: Text(
                          '${i + 1}',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 13),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              bill.items[i].displayName,
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              'ID ${bill.items[i].mobileInternalId}   ·   '
                              'IMEI ${bill.items[i].imei1}',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurface
                                    .withValues(alpha: .55),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (bill.items[i].lineDiscount > 0)
                            Text(
                              Formatters.money(bill.items[i].price),
                              style: TextStyle(
                                fontSize: 11.5,
                                decoration: TextDecoration.lineThrough,
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurface
                                    .withValues(alpha: .45),
                              ),
                            ),
                          Text(
                            Formatters.money(bill.items[i].total),
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 6),
          ],
        ),
      );

  Widget _totalsCard(bool isAdmin) => SectionCard(
        title: 'Amounts',
        icon: Icons.calculate_outlined,
        child: Column(
          children: [
            InfoRow(
              label: 'Subtotal',
              value: Formatters.money(bill.subtotal),
            ),
            if (bill.discount > 0)
              InfoRow(
                label: 'Bill discount',
                value: '-${Formatters.money(bill.discount)}',
                valueColor: AppColors.warning,
              ),
            if (bill.taxPercentage > 0)
              InfoRow(
                label: 'Tax (${bill.taxPercentage.toStringAsFixed(0)}%)',
                value: Formatters.money(bill.taxAmount),
              ),
            const Divider(height: 22),
            InfoRow(
              label: 'Total',
              value: Formatters.money(bill.grandTotal),
              isTotal: true,
            ),
            InfoRow(
              label: 'Paid (${bill.paymentMethod})',
              value: Formatters.money(bill.amountPaid),
            ),
            if (!bill.isFullyPaid)
              InfoRow(
                label: 'Balance due',
                value: Formatters.money(bill.balanceDue),
                valueColor: AppColors.danger,
              ),
            // Admin-only margin. Never on the printed receipt.
            if (isAdmin) ...[
              const Divider(height: 22),
              InfoRow(
                label: 'Cost of handsets',
                value: Formatters.money(bill.totalCost),
                icon: Icons.lock_outline,
              ),
              InfoRow(
                label: 'Profit on this bill',
                value: Formatters.money(bill.profit),
                icon: Icons.lock_outline,
                valueColor: bill.profit < 0
                    ? AppColors.danger
                    : AppColors.success,
              ),
            ],
          ],
        ),
      );

  Widget _detailsCard() => SectionCard(
        title: 'Bill Details',
        icon: Icons.receipt_long_outlined,
        child: Column(
          children: [
            InfoRow(
              label: 'Bill number',
              value: bill.billNumber,
              labelWidth: 110,
            ),
            InfoRow(
              label: 'Date',
              value: AppDateUtils.formatDate(bill.dateTime),
              labelWidth: 110,
            ),
            InfoRow(
              label: 'Time',
              value: AppDateUtils.formatTime(bill.dateTime),
              labelWidth: 110,
            ),
            const Divider(height: 22),
            InfoRow(
              label: 'Customer',
              value: bill.hasCustomer ? bill.customerName : 'Walk-in',
              labelWidth: 110,
            ),
            if (bill.customerPhone.trim().isNotEmpty)
              InfoRow(
                label: 'Phone',
                value: bill.customerPhone,
                labelWidth: 110,
              ),
            InfoRow(
              label: 'Payment',
              value: bill.paymentMethod,
              labelWidth: 110,
            ),
            if ((bill.notes ?? '').isNotEmpty) ...[
              const Divider(height: 22),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  bill.notes!,
                  style: const TextStyle(fontSize: 12.5, height: 1.5),
                ),
              ),
            ],
          ],
        ),
      );

  Widget _actionsCard() => SectionCard(
        title: 'Actions',
        icon: Icons.bolt_outlined,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppButton(
              text: 'Reprint 80mm Receipt',
              icon: Icons.print,
              fullWidth: true,
              isLoading: _isPrinting,
              onPressed: _reprint,
            ),
            const SizedBox(height: 9),
            AppButton.secondary(
              text: 'Print A4 Invoice',
              icon: Icons.description_outlined,
              fullWidth: true,
              onPressed: _printA4,
            ),
            const SizedBox(height: 9),
            AppButton.secondary(
              text: 'Export as PDF',
              icon: Icons.picture_as_pdf_outlined,
              fullWidth: true,
              isLoading: _isExporting,
              onPressed: _exportPdf,
            ),
            if (bill.customerId.isNotEmpty) ...[
              const SizedBox(height: 9),
              AppButton.secondary(
                text: 'View Customer',
                icon: Icons.person_outline,
                fullWidth: true,
                onPressed: _openCustomer,
              ),
            ],
            const SizedBox(height: 9),
            AppButton.secondary(
              text: 'Done',
              icon: Icons.check,
              fullWidth: true,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      );
}
