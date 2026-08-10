import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/bill.dart';
import '../../providers/admin_provider.dart';
import '../../providers/billing_provider.dart';
import '../../providers/customer_provider.dart';
import '../../providers/printer_provider.dart';
import '../../providers/settings_provider.dart';
import '../../routes/app_routes.dart';
import '../../services/scanner/qr_scanner_service.dart';
import '../../utils/date_utils.dart';
import '../../utils/formatters.dart';
import '../../widgets/common/app_button.dart';
import '../../widgets/common/app_text_field.dart';
import '../../widgets/common/confirmation_dialog.dart';
import '../../widgets/common/empty_state.dart';

/// Past bills.
///
/// Searchable by bill number, customer, internal ID and IMEI — the last
/// two matter because a customer returning with a faulty handset almost
/// never brings the receipt, but the phone itself always carries its
/// IMEI. Scanning the sticker also works: a scan on this screen searches
/// the history rather than opening the handset.
class BillHistoryScreen extends StatefulWidget {
  final bool embedded;

  const BillHistoryScreen({super.key, this.embedded = false});

  @override
  State<BillHistoryScreen> createState() => _BillHistoryScreenState();
}

class _BillHistoryScreenState extends State<BillHistoryScreen> {
  final _searchController = TextEditingController();
  final _scrollController = ScrollController();

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _openBill(Bill bill) => Navigator.pushNamed(
        context,
        AppRoutes.billPreview,
        arguments: bill,
      );

  void _onScan(String code) {
    _searchController.text = code;
    context.read<BillingProvider>().searchBills(code);

    final matches = context.read<BillingProvider>().bills;
    if (matches.length == 1) {
      _openBill(matches.first);
    } else if (matches.isEmpty) {
      AppSnack.warning(context, 'No bill found containing "$code".');
    }
  }

  Future<void> _reprint(Bill bill) async {
    final printer = context.read<PrinterProvider>();
    final shop = context.read<SettingsProvider>().shop;

    final error =
        await printer.printReceipt(bill, shop: shop, isReprint: true);
    if (!mounted) return;

    if (error == null) {
      AppSnack.success(
        context,
        'Receipt for ${bill.billNumber} sent to the printer.',
      );
    } else {
      AppSnack.error(context, error);
    }
  }

  /// Deleting a bill is admin-only: it breaks the link from a sold
  /// handset back to its sale, so it must not be a routine staff action.
  Future<void> _delete(Bill bill) async {
    if (!context.read<AdminProvider>().isUnlocked) {
      AppSnack.warning(
        context,
        'Deleting a bill requires admin access. Unlock the Admin '
        'section first.',
      );
      return;
    }

    final confirmed = await ConfirmationDialog.show(
      context,
      title: 'Delete ${bill.billNumber}?',
      message: 'This permanently removes the bill from your sales '
          'history. The handsets on it stay marked as sold.',
      detail: '${bill.itemCount} handset'
          '${bill.itemCount == 1 ? '' : 's'} · '
          '${Formatters.money(bill.grandTotal)}',
      confirmLabel: 'Delete bill',
      isDestructive: true,
      icon: Icons.delete_outline,
      requireTypedConfirmation: 'DELETE',
    );
    if (!confirmed || !mounted) return;

    await context.read<BillingProvider>().deleteBill(bill.id);
    if (!mounted) return;
    AppSnack.success(context, '${bill.billNumber} deleted.');
  }

  void _openCustomer(Bill bill) {
    final customer =
        context.read<CustomerProvider>().getById(bill.customerId);
    if (customer == null) {
      AppSnack.warning(context, 'That customer record no longer exists.');
      return;
    }
    Navigator.pushNamed(
      context,
      AppRoutes.customerDetails,
      arguments: customer,
    );
  }

  @override
  Widget build(BuildContext context) {
    final billing = context.watch<BillingProvider>();

    final body = ScannerListener(
      onScan: _onScan,
      child: Column(
        children: [
          _toolbar(context, billing),
          const Divider(height: 1),
          Expanded(child: _table(context, billing)),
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
      appBar: AppBar(title: const Text('Bill History')),
      body: body,
    );
  }

  Widget _toolbar(BuildContext context, BillingProvider billing) {
    final theme = Theme.of(context);
    final todayCount = billing.todayBillCount;

    return Container(
      color: theme.colorScheme.surface,
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 15),
      child: Row(
        children: [
          if (widget.embedded) ...[
            const Text(
              'Bill History',
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
            ),
            const SizedBox(width: 22),
          ],
          Expanded(
            child: AppSearchField(
              controller: _searchController,
              hintText: 'Search by bill number, customer, internal ID '
                  'or IMEI… or scan a handset',
              onChanged: billing.searchBills,
            ),
          ),
          const SizedBox(width: 16),
          _stat('Today', '$todayCount'),
          const SizedBox(width: 20),
          _stat('Total', '${billing.totalBills}'),
          const SizedBox(width: 20),
          _stat(
            "Today's takings",
            Formatters.money(billing.todayRevenue),
          ),
          const SizedBox(width: 16),
          AppButton(
            text: 'New Bill',
            icon: Icons.add,
            onPressed: () =>
                Navigator.pushNamed(context, AppRoutes.billing),
          ),
        ],
      ),
    );
  }

  Widget _stat(String label, String value) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label.toUpperCase(),
          style: TextStyle(
            fontSize: 9.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.5,
            color: theme.colorScheme.onSurface.withValues(alpha: .45),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }

  Widget _table(BuildContext context, BillingProvider billing) {
    if (billing.isLoading && billing.allBills.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (billing.allBills.isEmpty) {
      return EmptyState(
        icon: Icons.receipt_long_outlined,
        title: 'No bills yet',
        message: 'Completed sales will appear here, searchable by '
            'customer, internal ID or IMEI.',
        actionLabel: 'Create a bill',
        actionIcon: Icons.add,
        onAction: () => Navigator.pushNamed(context, AppRoutes.billing),
      );
    }

    final bills = billing.bills;
    if (bills.isEmpty) {
      return EmptyState.noResults(
        onClearFilters: () {
          _searchController.clear();
          billing.searchBills('');
        },
      );
    }

    return Scrollbar(
      controller: _scrollController,
      child: SingleChildScrollView(
        controller: _scrollController,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minWidth: MediaQuery.of(context).size.width -
                  (widget.embedded ? 240 : 0),
            ),
            child: DataTable(
              showCheckboxColumn: false,
              columns: const [
                DataColumn(label: Text('BILL NO.')),
                DataColumn(label: Text('DATE & TIME')),
                DataColumn(label: Text('CUSTOMER')),
                DataColumn(label: Text('HANDSETS')),
                DataColumn(label: Text('PAYMENT')),
                DataColumn(label: Text('AMOUNT'), numeric: true),
                DataColumn(label: Text('ACTIONS')),
              ],
              rows: [
                for (final bill in bills)
                  DataRow(
                    onSelectChanged: (_) => _openBill(bill),
                    cells: [
                      DataCell(
                        Text(
                          bill.billNumber,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      DataCell(
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              AppDateUtils.formatDate(bill.dateTime),
                              style: const TextStyle(fontSize: 12.5),
                            ),
                            Text(
                              AppDateUtils.formatTime(bill.dateTime),
                              style: TextStyle(
                                fontSize: 10.5,
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurface
                                    .withValues(alpha: .45),
                              ),
                            ),
                          ],
                        ),
                      ),
                      DataCell(
                        Text(
                          bill.hasCustomer
                              ? bill.customerName
                              : 'Walk-in',
                          style: TextStyle(
                            fontStyle: bill.hasCustomer
                                ? FontStyle.normal
                                : FontStyle.italic,
                            color: bill.hasCustomer
                                ? null
                                : Theme.of(context)
                                    .colorScheme
                                    .onSurface
                                    .withValues(alpha: .5),
                          ),
                        ),
                      ),
                      DataCell(
                        Tooltip(
                          message: bill.items
                              .map((i) =>
                                  '${i.mobileInternalId} — '
                                  '${i.displayName}')
                              .join('\n'),
                          child: Text(
                            bill.itemCount == 1
                                ? bill.items.first.shortName
                                : '${bill.itemCount} handsets',
                            style: const TextStyle(fontSize: 12.5),
                          ),
                        ),
                      ),
                      DataCell(
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              bill.paymentMethod,
                              style: const TextStyle(fontSize: 12.5),
                            ),
                            if (!bill.isFullyPaid) ...[
                              const SizedBox(width: 6),
                              Tooltip(
                                message: 'Balance due '
                                    '${Formatters.money(bill.balanceDue)}',
                                child: const Icon(
                                  Icons.warning_amber_rounded,
                                  size: 14,
                                  color: Colors.orange,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      DataCell(
                        Text(
                          Formatters.money(bill.grandTotal),
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      DataCell(
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            AppIconButton(
                              icon: Icons.print_outlined,
                              tooltip: 'Reprint receipt',
                              onPressed: () => _reprint(bill),
                            ),
                            AppIconButton(
                              icon: Icons.open_in_new,
                              tooltip: 'View bill',
                              onPressed: () => _openBill(bill),
                            ),
                            PopupMenuButton<String>(
                              tooltip: 'More actions',
                              icon: const Icon(Icons.more_horiz, size: 18),
                              splashRadius: 18,
                              onSelected: (action) {
                                switch (action) {
                                  case 'customer':
                                    _openCustomer(bill);
                                  case 'mobile':
                                    Navigator.pushNamed(
                                      context,
                                      AppRoutes.mobileDetails,
                                      arguments:
                                          bill.items.first.mobileInternalId,
                                    );
                                  case 'delete':
                                    _delete(bill);
                                }
                              },
                              itemBuilder: (_) => [
                                if (bill.customerId.isNotEmpty)
                                  const PopupMenuItem(
                                    value: 'customer',
                                    child: Row(
                                      children: [
                                        Icon(Icons.person_outline,
                                            size: 16),
                                        SizedBox(width: 10),
                                        Text(
                                          'View customer',
                                          style: TextStyle(fontSize: 13),
                                        ),
                                      ],
                                    ),
                                  ),
                                if (bill.items.isNotEmpty)
                                  const PopupMenuItem(
                                    value: 'mobile',
                                    child: Row(
                                      children: [
                                        Icon(Icons.smartphone_outlined,
                                            size: 16),
                                        SizedBox(width: 10),
                                        Text(
                                          'View mobile',
                                          style: TextStyle(fontSize: 13),
                                        ),
                                      ],
                                    ),
                                  ),
                                const PopupMenuDivider(),
                                const PopupMenuItem(
                                  value: 'delete',
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.delete_outline,
                                        size: 16,
                                        color: Colors.red,
                                      ),
                                      SizedBox(width: 10),
                                      Text(
                                        'Delete bill (admin)',
                                        style: TextStyle(
                                          fontSize: 13,
                                          color: Colors.red,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
