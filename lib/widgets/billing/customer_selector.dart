import 'package:flutter/material.dart';

import '../../models/customer.dart';
import '../../utils/formatters.dart';
import '../../utils/validators.dart';
import '../common/app_text_field.dart';

/// Attaches a customer to a bill.
///
/// Optimised for the walk-in case: staff type a phone number, and if it
/// matches an existing customer the name fills in and the bill links to
/// their history automatically. No customer is required to complete a
/// sale — a second-hand shop takes plenty of cash walk-ins who do not
/// want to give a name, and blocking the sale over it would be wrong.
class CustomerSelector extends StatefulWidget {
  final String customerName;
  final String customerPhone;

  /// Looks up an existing customer by phone.
  final Customer? Function(String phone) findByPhone;

  final void Function({String? name, String? phone, String? id}) onChanged;
  final VoidCallback? onBrowse;

  const CustomerSelector({
    super.key,
    required this.customerName,
    required this.customerPhone,
    required this.findByPhone,
    required this.onChanged,
    this.onBrowse,
  });

  @override
  State<CustomerSelector> createState() => _CustomerSelectorState();
}

class _CustomerSelectorState extends State<CustomerSelector> {
  late final TextEditingController _name;
  late final TextEditingController _phone;
  Customer? _matched;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.customerName);
    _phone = TextEditingController(text: widget.customerPhone);
  }

  @override
  void didUpdateWidget(CustomerSelector oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Keep the fields in step when the parent sets a customer from
    // elsewhere, e.g. via the browse dialog.
    if (widget.customerName != oldWidget.customerName &&
        widget.customerName != _name.text) {
      _name.text = widget.customerName;
    }
    if (widget.customerPhone != oldWidget.customerPhone &&
        widget.customerPhone != _phone.text) {
      _phone.text = widget.customerPhone;
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  void _onPhoneChanged(String value) {
    final digits = value.replaceAll(RegExp(r'\D'), '');

    // Only look up once the number is long enough to be one.
    final match = digits.length >= 10 ? widget.findByPhone(value) : null;

    if (match != null && match.id != _matched?.id) {
      setState(() => _matched = match);
      _name.text = match.name;
      widget.onChanged(id: match.id, name: match.name, phone: value);
      return;
    }

    if (match == null && _matched != null) {
      setState(() => _matched = null);
      // The link to the stored customer is dropped, but whatever name is
      // typed stays — the sale can still be recorded against it.
      widget.onChanged(id: '', name: _name.text, phone: value);
      return;
    }

    widget.onChanged(phone: value);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: AppTextField(
                controller: _phone,
                label: 'Customer Phone',
                hintText: 'Optional',
                prefixIcon: const Icon(Icons.phone_outlined),
                keyboardType: TextInputType.phone,
                validator: (v) => Validators.phone(v),
                onChanged: _onPhoneChanged,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: AppTextField(
                controller: _name,
                label: 'Customer Name',
                hintText: 'Optional',
                prefixIcon: const Icon(Icons.person_outline),
                textCapitalization: TextCapitalization.words,
                onChanged: (value) => widget.onChanged(name: value),
              ),
            ),
            if (widget.onBrowse != null) ...[
              const SizedBox(width: 8),
              Padding(
                padding: const EdgeInsets.only(top: 24),
                child: IconButton(
                  onPressed: widget.onBrowse,
                  tooltip: 'Browse customers',
                  icon: const Icon(Icons.people_outline, size: 18),
                  style: IconButton.styleFrom(
                    side: BorderSide(color: theme.colorScheme.outline),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    padding: const EdgeInsets.all(13),
                  ),
                ),
              ),
            ],
          ],
        ),
        if (_matched != null) ...[
          const SizedBox(height: 9),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 11,
              vertical: 9,
            ),
            decoration: BoxDecoration(
              color: theme.colorScheme.primary.withValues(alpha: .07),
              borderRadius: BorderRadius.circular(7),
              border: Border.all(
                color: theme.colorScheme.primary.withValues(alpha: .22),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.how_to_reg_outlined,
                  size: 15,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    'Existing customer — '
                    '${_matched!.purchaseCount} previous '
                    'purchase${_matched!.purchaseCount == 1 ? '' : 's'}'
                    '${_matched!.totalPurchases > 0
                        ? ' totalling '
                            '${Formatters.money(_matched!.totalPurchases)}'
                        : ''}.',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// A dialog for picking a customer from the directory.
class CustomerPickerDialog extends StatefulWidget {
  final List<Customer> customers;

  const CustomerPickerDialog({super.key, required this.customers});

  static Future<Customer?> show(
    BuildContext context,
    List<Customer> customers,
  ) =>
      showDialog<Customer>(
        context: context,
        builder: (_) => CustomerPickerDialog(customers: customers),
      );

  @override
  State<CustomerPickerDialog> createState() => _CustomerPickerDialogState();
}

class _CustomerPickerDialogState extends State<CustomerPickerDialog> {
  final TextEditingController _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<Customer> get _results => _query.trim().isEmpty
      ? widget.customers
      : widget.customers.where((c) => c.matches(_query)).toList();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final results = _results;

    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520, maxHeight: 560),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
              child: Row(
                children: [
                  const Text(
                    'Select Customer',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: AppSearchField(
                controller: _search,
                hintText: 'Search by name or phone…',
                autofocus: true,
                onChanged: (v) => setState(() => _query = v),
              ),
            ),
            const SizedBox(height: 12),
            const Divider(height: 1),
            Flexible(
              child: results.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.all(32),
                      child: Text(
                        'No customers match that search.',
                        style: TextStyle(fontSize: 13),
                      ),
                    )
                  : ListView.separated(
                      shrinkWrap: true,
                      itemCount: results.length,
                      separatorBuilder: (_, _) =>
                          const Divider(height: 1, indent: 16),
                      itemBuilder: (context, i) {
                        final customer = results[i];
                        return ListTile(
                          dense: true,
                          leading: CircleAvatar(
                            radius: 16,
                            backgroundColor: theme.colorScheme.primary
                                .withValues(alpha: .1),
                            child: Text(
                              customer.initial,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: theme.colorScheme.primary,
                              ),
                            ),
                          ),
                          title: Text(
                            customer.name,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          subtitle: Text(
                            [
                              if (customer.phone.trim().isNotEmpty)
                                customer.phone,
                              '${customer.purchaseCount} purchase'
                                  '${customer.purchaseCount == 1 ? '' : 's'}',
                            ].join(' · '),
                            style: const TextStyle(fontSize: 11.5),
                          ),
                          onTap: () => Navigator.of(context).pop(customer),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
