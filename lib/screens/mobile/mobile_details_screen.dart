import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/mobile.dart';
import '../../models/stock_transaction.dart';
import '../../providers/admin_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/billing_provider.dart';
import '../../providers/dashboard_provider.dart';
import '../../providers/mobile_provider.dart';
import '../../providers/printer_provider.dart';
import '../../routes/app_routes.dart';
import '../../services/database/hive_service.dart';
import '../../theme/app_colors.dart';
import '../../utils/date_utils.dart';
import '../../utils/formatters.dart';
import '../../widgets/common/app_button.dart';
import '../../widgets/common/app_text_field.dart';
import '../../widgets/common/confirmation_dialog.dart';
import '../../widgets/common/empty_state.dart';
import '../../widgets/mobile/mobile_status_badge.dart';
import '../../widgets/mobile/qr_preview.dart';
import 'qr_label_dialog.dart';

/// Everything known about one handset.
///
/// Financial disclosure follows the same rule as the rest of the app:
/// the selling price is always visible, but **purchase price and profit
/// appear only while the admin area is unlocked**. That check reads
/// `AdminProvider.isUnlocked` rather than a local flag, so it is the same
/// gate as the admin dashboard.
class MobileDetailsScreen extends StatefulWidget {
  final String internalId;

  const MobileDetailsScreen({super.key, required this.internalId});

  @override
  State<MobileDetailsScreen> createState() => _MobileDetailsScreenState();
}

class _MobileDetailsScreenState extends State<MobileDetailsScreen> {
  Mobile? _mobile;
  List<StockTransaction> _history = const [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _reload());
  }

  void _reload() {
    if (!mounted) return;
    final provider = context.read<MobileProvider>();
    setState(() {
      _mobile = provider.getById(widget.internalId);
      _history = provider.historyFor(widget.internalId);
    });
  }

  Future<void> _edit() async {
    final mobile = _mobile;
    if (mobile == null) return;
    await Navigator.pushNamed(
      context,
      AppRoutes.editMobile,
      arguments: mobile,
    );
    if (mounted) {
      await context.read<MobileProvider>().load();
      _reload();
    }
  }

  Future<void> _changeStatus(MobileStatus status) async {
    final mobile = _mobile;
    if (mobile == null) return;

    String? reservedFor;
    if (status == MobileStatus.reserved) {
      reservedFor = await _askReservationName();
      if (reservedFor == null) return;
    }

    if (!mounted) return;
    try {
      await context.read<MobileProvider>().changeStatus(
            mobile.internalId,
            status,
            reservedFor: reservedFor,
            performedBy: context.read<AuthProvider>().userName,
          );
      if (!mounted) return;
      await context.read<DashboardProvider>().refresh();
      if (!mounted) return;
      _reload();
      AppSnack.success(context, 'Marked ${status.label}.');
    } on DatabaseException catch (e) {
      if (mounted) AppSnack.error(context, e.message);
    }
  }

  Future<String?> _askReservationName() async {
    final controller = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Reserve this mobile'),
        content: SizedBox(
          width: 340,
          child: AppTextField(
            controller: controller,
            label: 'Reserved for',
            hintText: 'Customer name or phone (optional)',
            autofocus: true,
            prefixIcon: const Icon(Icons.person_outline),
            onSubmitted: (v) => Navigator.of(dialogContext).pop(v.trim()),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.of(dialogContext).pop(controller.text.trim()),
            child: const Text('Reserve'),
          ),
        ],
      ),
    );
    controller.dispose();
    return result;
  }

  void _openBill() {
    final mobile = _mobile;
    if (mobile?.billNumber == null) return;
    final bill =
        context.read<BillingProvider>().getBillByNumber(mobile!.billNumber!);
    if (bill == null) {
      AppSnack.warning(context, 'That bill could not be found.');
      return;
    }
    Navigator.pushNamed(context, AppRoutes.billPreview, arguments: bill);
  }

  @override
  Widget build(BuildContext context) {
    final mobile = _mobile;

    if (mobile == null) {
      return Scaffold(
        appBar: AppBar(title: Text(widget.internalId)),
        body: EmptyState(
          icon: Icons.search_off,
          title: 'Mobile not found',
          message: 'No mobile exists with the ID ${widget.internalId}. '
              'It may have been deleted.',
          actionLabel: 'Back to stock',
          onAction: () => Navigator.of(context).pop(),
        ),
      );
    }

    final isAdmin = context.watch<AdminProvider>().isUnlocked;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Text(mobile.internalId),
            const SizedBox(width: 12),
            MobileStatusBadge(status: mobile.status),
          ],
        ),
        actions: [
          AppButton.secondary(
            text: 'Print QR',
            icon: Icons.qr_code_2,
            size: AppButtonSize.small,
            onPressed: () =>
                QrLabelDialog.show(context, mobile, isReprint: true),
          ),
          const SizedBox(width: 10),
          AppButton(
            text: 'Edit',
            icon: Icons.edit_outlined,
            size: AppButtonSize.small,
            onPressed: mobile.isSold ? null : _edit,
            tooltip:
                mobile.isSold ? 'Sold handsets cannot be edited' : null,
          ),
          const SizedBox(width: 16),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: ListView(
            padding: const EdgeInsets.all(22),
            children: [
              LayoutBuilder(
                builder: (context, constraints) {
                  final isWide = constraints.maxWidth > 900;
                  final left = Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _deviceCard(mobile),
                      const SizedBox(height: 16),
                      _pricingCard(mobile, isAdmin),
                      if (mobile.condition.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        _conditionCard(mobile),
                      ],
                      if (mobile.accessories.isNotEmpty ||
                          (mobile.accessoriesNote ?? '').isNotEmpty) ...[
                        const SizedBox(height: 16),
                        _accessoriesCard(mobile),
                      ],
                      if ((mobile.notes ?? '').isNotEmpty) ...[
                        const SizedBox(height: 16),
                        _notesCard(mobile),
                      ],
                    ],
                  );
                  final right = Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _qrCard(mobile),
                      const SizedBox(height: 16),
                      _statusCard(mobile),
                      const SizedBox(height: 16),
                      _historyCard(),
                    ],
                  );

                  if (!isWide) {
                    return Column(children: [left, const SizedBox(height: 16), right]);
                  }
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 3, child: left),
                      const SizedBox(width: 16),
                      SizedBox(width: 330, child: right),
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

  Widget _deviceCard(Mobile mobile) => SectionCard(
        title: 'Device',
        icon: Icons.smartphone_outlined,
        child: Column(
          children: [
            if ((mobile.imagePath ?? '').isNotEmpty) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.file(
                  File(mobile.imagePath!),
                  height: 160,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
              ),
              const SizedBox(height: 14),
            ],
            InfoRow(label: 'Internal ID', value: mobile.internalId),
            InfoRow(label: 'Brand', value: mobile.brand),
            InfoRow(label: 'Model', value: mobile.model),
            InfoRow(label: 'Variant / Storage', value: mobile.variant),
            InfoRow(label: 'Colour', value: mobile.color),
            if (mobile.ram != null)
              InfoRow(label: 'RAM', value: mobile.ram!),
            const Divider(height: 22),
            InfoRow(label: 'IMEI 1', value: Formatters.imei(mobile.imei1)),
            if (mobile.imei2 != null)
              InfoRow(
                label: 'IMEI 2',
                value: Formatters.imei(mobile.imei2!),
              ),
            if (mobile.serialNumber != null)
              InfoRow(label: 'Serial Number', value: mobile.serialNumber!),
            const Divider(height: 22),
            InfoRow(
              label: 'Battery Health',
              value: Formatters.batteryHealth(mobile.batteryHealth),
            ),
            if (mobile.warranty != null)
              InfoRow(label: 'Warranty', value: mobile.warranty!),
            InfoRow(
              label: 'Purchase Date',
              value: AppDateUtils.formatDate(mobile.purchaseDate),
            ),
            if (mobile.sellerSource != null)
              InfoRow(label: 'Seller / Source', value: mobile.sellerSource!),
            InfoRow(
              label: 'Added',
              value: AppDateUtils.formatDateTime(mobile.createdAt),
            ),
          ],
        ),
      );

  /// Pricing. Cost and profit render only for an unlocked admin.
  Widget _pricingCard(Mobile mobile, bool isAdmin) => SectionCard(
        title: 'Pricing',
        subtitle: isAdmin
            ? 'Includes admin-only figures'
            : 'Cost and profit are visible to admin only',
        icon: Icons.payments_outlined,
        child: Column(
          children: [
            InfoRow(
              label: 'Selling Price',
              value: Formatters.money(mobile.sellingPrice),
              isTotal: true,
            ),
            if (mobile.isSold && mobile.soldPrice != null)
              InfoRow(
                label: 'Sold For',
                value: Formatters.money(mobile.soldPrice!),
                valueColor: AppColors.statusSold,
              ),
            if (isAdmin) ...[
              const Divider(height: 22),
              InfoRow(
                label: 'Purchase Price',
                value: Formatters.money(mobile.purchasePrice),
                icon: Icons.lock_outline,
              ),
              InfoRow(
                label: mobile.isSold
                    ? 'Realised Profit'
                    : 'Expected Profit',
                value: Formatters.money(
                  mobile.isSold
                      ? mobile.realisedProfit
                      : mobile.expectedProfit,
                ),
                icon: Icons.lock_outline,
                valueColor: (mobile.isSold
                            ? mobile.realisedProfit
                            : mobile.expectedProfit) <
                        0
                    ? AppColors.danger
                    : AppColors.success,
              ),
              InfoRow(
                label: 'Margin on cost',
                value: Formatters.percent(mobile.expectedMarginPercent),
                icon: Icons.lock_outline,
              ),
            ] else ...[
              const Divider(height: 22),
              Row(
                children: [
                  Icon(
                    Icons.lock_outline,
                    size: 14,
                    color: Theme.of(context)
                        .colorScheme
                        .onSurface
                        .withValues(alpha: .4),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Purchase price and profit are available in the '
                      'Admin section.',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: Theme.of(context)
                            .colorScheme
                            .onSurface
                            .withValues(alpha: .5),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      );

  Widget _conditionCard(Mobile mobile) => SectionCard(
        title: 'Condition',
        icon: Icons.checklist_rtl_outlined,
        child: Column(
          children: [
            for (final entry in mobile.condition.filled.entries)
              InfoRow(label: entry.key, value: entry.value),
          ],
        ),
      );

  Widget _accessoriesCard(Mobile mobile) => SectionCard(
        title: 'Accessories',
        icon: Icons.headphones_outlined,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (mobile.accessories.isNotEmpty)
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final accessory in mobile.accessories)
                    Chip(
                      label: Text(accessory),
                      avatar: const Icon(Icons.check, size: 14),
                      visualDensity: VisualDensity.compact,
                    ),
                ],
              ),
            if ((mobile.accessoriesNote ?? '').isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                mobile.accessoriesNote!,
                style: const TextStyle(fontSize: 12.5, height: 1.5),
              ),
            ],
          ],
        ),
      );

  Widget _notesCard(Mobile mobile) => SectionCard(
        title: 'Notes',
        icon: Icons.sticky_note_2_outlined,
        child: Text(
          mobile.notes!,
          style: const TextStyle(fontSize: 12.5, height: 1.55),
        ),
      );

  Widget _qrCard(Mobile mobile) => SectionCard(
        title: 'QR Sticker',
        icon: Icons.qr_code_2,
        child: Column(
          children: [
            Center(
              child: QrLabelPreview(
                mobile: mobile,
                settings: context.watch<PrinterProvider>().settings,
                displayWidth: 190,
              ),
            ),
            const SizedBox(height: 14),
            AppButton.secondary(
              text: 'Print / Reprint',
              icon: Icons.print_outlined,
              fullWidth: true,
              onPressed: () =>
                  QrLabelDialog.show(context, mobile, isReprint: true),
            ),
          ],
        ),
      );

  Widget _statusCard(Mobile mobile) {
    final theme = Theme.of(context);

    return SectionCard(
      title: 'Status',
      icon: Icons.flag_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(child: MobileStatusBadge(status: mobile.status)),
          if (mobile.reservedFor != null) ...[
            const SizedBox(height: 12),
            Text(
              'Reserved for ${mobile.reservedFor}',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                color: theme.colorScheme.onSurface.withValues(alpha: .6),
              ),
            ),
          ],
          if (mobile.isSold) ...[
            const SizedBox(height: 14),
            if (mobile.soldDate != null)
              InfoRow(
                label: 'Sold on',
                value: AppDateUtils.formatDate(mobile.soldDate!),
                labelWidth: 88,
              ),
            if (mobile.billNumber != null) ...[
              InfoRow(
                label: 'Bill',
                value: mobile.billNumber!,
                labelWidth: 88,
              ),
              const SizedBox(height: 8),
              AppButton.secondary(
                text: 'View Bill',
                icon: Icons.receipt_long_outlined,
                fullWidth: true,
                size: AppButtonSize.small,
                onPressed: _openBill,
              ),
            ],
          ] else ...[
            const SizedBox(height: 16),
            const Divider(height: 1),
            const SizedBox(height: 14),
            Text(
              'CHANGE STATUS',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.6,
                color: theme.colorScheme.onSurface.withValues(alpha: .45),
              ),
            ),
            const SizedBox(height: 10),
            // Only transitions that make sense from here are offered.
            if (mobile.status != MobileStatus.inStock)
              _statusAction(
                'Return to stock',
                Icons.inventory_2_outlined,
                MobileStatus.inStock,
              ),
            if (mobile.status == MobileStatus.inStock)
              _statusAction(
                'Mark reserved',
                Icons.bookmark_outline,
                MobileStatus.reserved,
              ),
            if (mobile.status != MobileStatus.service)
              _statusAction(
                'Send to service',
                Icons.build_outlined,
                MobileStatus.service,
              ),
          ],
        ],
      ),
    );
  }

  Widget _statusAction(String label, IconData icon, MobileStatus status) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: AppButton.secondary(
          text: label,
          icon: icon,
          size: AppButtonSize.small,
          fullWidth: true,
          onPressed: () => _changeStatus(status),
        ),
      );

  Widget _historyCard() => SectionCard(
        title: 'History',
        subtitle: '${_history.length} event'
            '${_history.length == 1 ? '' : 's'}',
        icon: Icons.history,
        child: _history.isEmpty
            ? const EmptyState(
                icon: Icons.history,
                title: 'No history yet',
                compact: true,
              )
            : Column(
                children: [
                  for (var i = 0; i < _history.length; i++) ...[
                    if (i > 0) const Divider(height: 18),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                _history[i].type.label,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              if (_history[i].note != null)
                                Text(
                                  _history[i].note!,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurface
                                        .withValues(alpha: .5),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        Text(
                          AppDateUtils.relative(_history[i].timestamp),
                          style: TextStyle(
                            fontSize: 10.5,
                            color: Theme.of(context)
                                .colorScheme
                                .onSurface
                                .withValues(alpha: .42),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
      );
}
