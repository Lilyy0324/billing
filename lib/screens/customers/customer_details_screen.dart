import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/bill.dart';
import '../../models/customer.dart';
import '../../providers/customer_provider.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_colors.dart';
import '../../utils/date_utils.dart';
import '../../utils/formatters.dart';
import '../../widgets/common/app_button.dart';
import '../../widgets/common/confirmation_dialog.dart';
import '../../widgets/common/empty_state.dart';
import 'customer_add_screen.dart';

/// One customer, with their full purchase history.
///
/// The history is read from bills rather than the customer's denormalised
/// totals, so it is always accurate. Each row lists the handsets bought —
/// which is what makes this screen useful for a warranty query, where the
/// customer knows roughly when they bought a phone but not its IMEI.
class CustomerDetailsScreen extends StatefulWidget {
  final Customer customer;

  const CustomerDetailsScreen({super.key, required this.customer});

  @override
  State<CustomerDetailsScreen> createState() =>
      _CustomerDetailsScreenState();
}

class _CustomerDetailsScreenState extends State<CustomerDetailsScreen> {
  late Customer _customer;
  List<Bill> _bills = const [];

  @override
  void initState() {
    super.initState();
    _customer = widget.customer;
    WidgetsBinding.instance.addPostFrameCallback((_) => _reload());
  }

  void _reload() {
    if (!mounted) return;
    final provider = context.read<CustomerProvider>();
    setState(() {
      _customer = provider.getById(_customer.id) ?? _customer;
      _bills = provider.historyFor(_customer.id);
    });
  }

  Future<void> _edit() async {
    final updated = await Navigator.of(context).push<Customer>(
      MaterialPageRoute(
        builder: (_) => CustomerAddScreen(initial: _customer),
      ),
    );
    if (updated != null && mounted) {
      await context.read<CustomerProvider>().load();
      if (mounted) _reload();
    }
  }

  Future<void> _delete() async {
    final confirmed = await ConfirmationDialog.show(
      context,
      title: 'Delete ${_customer.name}?',
      message: 'This removes the customer from your directory.',
      detail: _bills.isEmpty
          ? 'This customer has no bills.'
          : 'Their ${_bills.length} bill'
              '${_bills.length == 1 ? '' : 's'} will be kept — bills '
              'always keep the name and phone they were printed with.',
      confirmLabel: 'Delete',
      isDestructive: true,
      icon: Icons.person_remove_outlined,
    );
    if (!confirmed || !mounted) return;

    await context.read<CustomerProvider>().deleteCustomer(_customer.id);
    if (!mounted) return;
    AppSnack.success(context, '${_customer.name} deleted.');
    Navigator.of(context).pop();
  }

  /// Total across their bills — authoritative, unlike the cached total
  /// on the customer record.
  double get _lifetimeSpend =>
      _bills.fold(0.0, (sum, b) => sum + b.grandTotal);

  int get _handsetCount =>
      _bills.fold(0, (sum, b) => sum + b.itemCount);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(_customer.name),
        actions: [
          AppButton.secondary(
            text: 'Edit',
            icon: Icons.edit_outlined,
            size: AppButtonSize.small,
            onPressed: _edit,
          ),
          const SizedBox(width: 10),
          AppButton.danger(
            text: 'Delete',
            icon: Icons.delete_outline,
            size: AppButtonSize.small,
            onPressed: _delete,
          ),
          const SizedBox(width: 16),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1050),
          child: ListView(
            padding: const EdgeInsets.all(22),
            children: [
              _summaryHeader(theme),
              const SizedBox(height: 18),
              LayoutBuilder(
                builder: (context, constraints) {
                  final isWide = constraints.maxWidth > 860;
                  final details = _detailsCard();
                  final history = _historyCard();

                  if (!isWide) {
                    return Column(
                      children: [
                        details,
                        const SizedBox(height: 16),
                        history,
                      ],
                    );
                  }
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(width: 330, child: details),
                      const SizedBox(width: 16),
                      Expanded(child: history),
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

  Widget _summaryHeader(ThemeData theme) => Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              CircleAvatar(
                radius: 26,
                backgroundColor:
                    theme.colorScheme.primary.withValues(alpha: .1),
                child: Text(
                  _customer.initial,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: theme.colorScheme.primary,
                  ),
                ),
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _customer.name,
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      [
                        if (_customer.phone.trim().isNotEmpty)
                          _customer.phone,
                        if (_customer.email.trim().isNotEmpty)
                          _customer.email,
                        'Customer since '
                            '${AppDateUtils.formatDate(
                          _customer.createdAt,
                        )}',
                      ].join('  ·  '),
                      style: TextStyle(
                        fontSize: 12.5,
                        color: theme.colorScheme.onSurface
                            .withValues(alpha: .58),
                      ),
                    ),
                  ],
                ),
              ),
              _headerStat('Bills', '${_bills.length}'),
              const SizedBox(width: 28),
              _headerStat('Handsets', '$_handsetCount'),
              const SizedBox(width: 28),
              _headerStat(
                'Lifetime spend',
                Formatters.money(_lifetimeSpend),
                isHighlight: true,
              ),
            ],
          ),
        ),
      );

  Widget _headerStat(
    String label,
    String value, {
    bool isHighlight = false,
  }) {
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
        const SizedBox(height: 3),
        Text(
          value,
          style: TextStyle(
            fontSize: isHighlight ? 20 : 17,
            fontWeight: FontWeight.w700,
            color: isHighlight ? AppColors.success : null,
          ),
        ),
      ],
    );
  }

  Widget _detailsCard() => SectionCard(
        title: 'Contact',
        icon: Icons.contact_page_outlined,
        child: Column(
          children: [
            InfoRow(
              label: 'Phone',
              value: Formatters.orDash(_customer.phone),
              icon: Icons.phone_outlined,
              labelWidth: 90,
            ),
            InfoRow(
              label: 'Email',
              value: Formatters.orDash(_customer.email),
              icon: Icons.mail_outline,
              labelWidth: 90,
            ),
            InfoRow(
              label: 'Address',
              value: Formatters.orDash(_customer.address),
              icon: Icons.home_outlined,
              labelWidth: 90,
            ),
            if ((_customer.notes ?? '').isNotEmpty) ...[
              const Divider(height: 22),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  _customer.notes!,
                  style: const TextStyle(fontSize: 12.5, height: 1.5),
                ),
              ),
            ],
            const Divider(height: 22),
            InfoRow(
              label: 'Last purchase',
              value: _customer.lastPurchaseAt == null
                  ? 'Never'
                  : AppDateUtils.formatDate(_customer.lastPurchaseAt!),
              icon: Icons.event_outlined,
              labelWidth: 90,
            ),
          ],
        ),
      );

  Widget _historyCard() => SectionCard(
        title: 'Purchase History',
        subtitle: _bills.isEmpty
            ? 'No purchases yet'
            : '${_bills.length} bill${_bills.length == 1 ? '' : 's'}, '
                '$_handsetCount handset'
                '${_handsetCount == 1 ? '' : 's'}',
        icon: Icons.receipt_long_outlined,
        padding: EdgeInsets.zero,
        child: _bills.isEmpty
            ? const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: EmptyState(
                  icon: Icons.receipt_long_outlined,
                  title: 'No purchases yet',
                  message: 'Bills for this customer will be listed here.',
                  compact: true,
                ),
              )
            : Column(
                children: [
                  for (var i = 0; i < _bills.length; i++) ...[
                    if (i > 0) const Divider(height: 1, indent: 18),
                    _billRow(_bills[i]),
                  ],
                  const SizedBox(height: 6),
                ],
              ),
      );

  Widget _billRow(Bill bill) {
    final theme = Theme.of(context);

    return InkWell(
      onTap: () => Navigator.pushNamed(
        context,
        AppRoutes.billPreview,
        arguments: bill,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: theme.colorScheme.primary.withValues(alpha: .09),
                borderRadius: BorderRadius.circular(7),
              ),
              child: Icon(
                Icons.receipt_outlined,
                size: 15,
                color: theme.colorScheme.primary,
              ),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Text(
                        bill.billNumber,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        AppDateUtils.formatDate(bill.dateTime),
                        style: TextStyle(
                          fontSize: 11.5,
                          color: theme.colorScheme.onSurface
                              .withValues(alpha: .5),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  // Every handset on the bill, with its IMEI — the
                  // detail a warranty query actually needs.
                  for (final item in bill.items)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 2),
                      child: Text(
                        '${item.displayName}  ·  '
                        '${item.mobileInternalId}  ·  '
                        'IMEI ${item.imei1}',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: theme.colorScheme.onSurface
                              .withValues(alpha: .6),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Text(
              Formatters.money(bill.grandTotal),
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
