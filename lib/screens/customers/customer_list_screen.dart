import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/customer.dart';
import '../../providers/customer_provider.dart';
import '../../routes/app_routes.dart';
import '../../utils/date_utils.dart';
import '../../utils/formatters.dart';
import '../../widgets/common/app_button.dart';
import '../../widgets/common/app_text_field.dart';
import '../../widgets/common/confirmation_dialog.dart';
import '../../widgets/common/empty_state.dart';

/// The customer directory.
///
/// Also usable as a picker: with [isSelectionMode] set, tapping a row
/// pops the chosen customer back to the caller.
class CustomerListScreen extends StatefulWidget {
  final bool isSelectionMode;
  final bool embedded;

  const CustomerListScreen({
    super.key,
    this.isSelectionMode = false,
    this.embedded = false,
  });

  @override
  State<CustomerListScreen> createState() => _CustomerListScreenState();
}

class _CustomerListScreenState extends State<CustomerListScreen> {
  final _searchController = TextEditingController();
  final _scrollController = ScrollController();

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _select(Customer customer) {
    if (widget.isSelectionMode) {
      Navigator.of(context).pop(customer);
    } else {
      Navigator.pushNamed(
        context,
        AppRoutes.customerDetails,
        arguments: customer,
      );
    }
  }

  Future<void> _add() async {
    await Navigator.pushNamed(context, AppRoutes.addCustomer);
    if (mounted) context.read<CustomerProvider>().load();
  }

  Future<void> _delete(Customer customer) async {
    final billCount =
        context.read<CustomerProvider>().historyFor(customer.id).length;

    final confirmed = await ConfirmationDialog.show(
      context,
      title: 'Delete ${customer.name}?',
      message: 'This removes the customer from your directory.',
      detail: billCount == 0
          ? 'This customer has no bills.'
          : 'Their $billCount bill${billCount == 1 ? '' : 's'} will be '
              'kept — bills always keep the name and phone they were '
              'printed with, so your sales history is unaffected.',
      confirmLabel: 'Delete',
      isDestructive: true,
      icon: Icons.person_remove_outlined,
    );
    if (!confirmed || !mounted) return;

    await context.read<CustomerProvider>().deleteCustomer(customer.id);
    if (!mounted) return;
    AppSnack.success(context, '${customer.name} deleted.');
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<CustomerProvider>();

    final body = Column(
      children: [
        _toolbar(context, provider),
        const Divider(height: 1),
        Expanded(child: _table(context, provider)),
      ],
    );

    if (widget.embedded) {
      return Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        body: body,
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.isSelectionMode ? 'Select Customer' : 'Customers',
        ),
      ),
      body: body,
    );
  }

  Widget _toolbar(BuildContext context, CustomerProvider provider) {
    return Container(
      color: Theme.of(context).colorScheme.surface,
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 15),
      child: Row(
        children: [
          if (widget.embedded) ...[
            const Text(
              'Customers',
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
            ),
            const SizedBox(width: 22),
          ],
          Expanded(
            child: AppSearchField(
              controller: _searchController,
              hintText: 'Search by name, phone, email or address…',
              onChanged: provider.setSearch,
            ),
          ),
          const SizedBox(width: 16),
          if (!widget.isSelectionMode)
            AppButton(
              text: 'Add Customer',
              icon: Icons.person_add_alt,
              onPressed: _add,
            ),
        ],
      ),
    );
  }

  Widget _table(BuildContext context, CustomerProvider provider) {
    if (provider.isLoading && provider.allCustomers.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (provider.isEmpty) {
      return EmptyState(
        icon: Icons.people_outline,
        title: 'No customers yet',
        message: 'Customers are added automatically when you enter a '
            'phone number on a bill, or you can add one here.',
        actionLabel: 'Add Customer',
        actionIcon: Icons.person_add_alt,
        onAction: _add,
      );
    }

    final customers = provider.customers;
    if (customers.isEmpty) {
      return EmptyState.noResults(
        onClearFilters: () {
          _searchController.clear();
          provider.setSearch('');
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
                DataColumn(label: Text('NAME')),
                DataColumn(label: Text('PHONE')),
                DataColumn(label: Text('EMAIL')),
                DataColumn(label: Text('PURCHASES'), numeric: true),
                DataColumn(label: Text('TOTAL SPENT'), numeric: true),
                DataColumn(label: Text('LAST PURCHASE')),
                DataColumn(label: Text('ACTIONS')),
              ],
              rows: [
                for (final customer in customers)
                  DataRow(
                    onSelectChanged: (_) => _select(customer),
                    cells: [
                      DataCell(
                        Row(
                          children: [
                            CircleAvatar(
                              radius: 13,
                              backgroundColor: Theme.of(context)
                                  .colorScheme
                                  .primary
                                  .withValues(alpha: .1),
                              child: Text(
                                customer.initial,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color:
                                      Theme.of(context).colorScheme.primary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              customer.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      DataCell(
                        Text(
                          Formatters.orDash(customer.phone),
                          style: const TextStyle(
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      DataCell(Text(Formatters.orDash(customer.email))),
                      DataCell(Text('${customer.purchaseCount}')),
                      DataCell(
                        Text(
                          customer.totalPurchases > 0
                              ? Formatters.money(customer.totalPurchases)
                              : '—',
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      DataCell(
                        Text(
                          customer.lastPurchaseAt == null
                              ? '—'
                              : AppDateUtils.formatShort(
                                  customer.lastPurchaseAt!,
                                ),
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                      DataCell(
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            AppIconButton(
                              icon: Icons.open_in_new,
                              tooltip: 'View details',
                              onPressed: () => _select(customer),
                            ),
                            if (!widget.isSelectionMode)
                              AppIconButton(
                                icon: Icons.delete_outline,
                                tooltip: 'Delete',
                                color: Colors.red,
                                onPressed: () => _delete(customer),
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
