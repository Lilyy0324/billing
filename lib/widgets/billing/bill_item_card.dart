import 'package:flutter/material.dart';

import '../../models/bill_item.dart';
import '../../theme/app_colors.dart';
import '../../utils/constants.dart';
import '../../utils/formatters.dart';
import '../common/app_button.dart';

/// One handset on the bill being built.
///
/// There is no quantity control — a second-hand phone is a single
/// physical object, so the only per-line adjustment is a discount.
///
/// The IMEI is shown on the line because it is the field staff read back
/// to the customer to confirm they are being sold the phone they were
/// handed.
class BillItemCard extends StatefulWidget {
  final BillItem item;
  final int index;
  final void Function(double discount)? onDiscountChanged;
  final VoidCallback? onRemove;
  final VoidCallback? onTap;
  final bool readOnly;

  const BillItemCard({
    super.key,
    required this.item,
    required this.index,
    this.onDiscountChanged,
    this.onRemove,
    this.onTap,
    this.readOnly = false,
  });

  @override
  State<BillItemCard> createState() => _BillItemCardState();
}

class _BillItemCardState extends State<BillItemCard> {
  late final TextEditingController _discount;
  bool _showDiscount = false;

  @override
  void initState() {
    super.initState();
    _discount = TextEditingController(
      text: widget.item.lineDiscount > 0
          ? widget.item.lineDiscount.toStringAsFixed(0)
          : '',
    );
    _showDiscount = widget.item.lineDiscount > 0;
  }

  @override
  void dispose() {
    _discount.dispose();
    super.dispose();
  }

  void _applyDiscount(String raw) {
    final value = Formatters.parseMoney(raw);
    widget.onDiscountChanged?.call(value);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final item = widget.item;

    return Card(
      child: InkWell(
        onTap: widget.onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.all(13),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 26,
                    height: 26,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary
                          .withValues(alpha: .1),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      '${widget.index + 1}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          item.shortName,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          [
                            if (item.variant.trim().isNotEmpty)
                              item.variant,
                            if (item.color.trim().isNotEmpty) item.color,
                          ].join(' · '),
                          style: TextStyle(
                            fontSize: 12,
                            color: theme.colorScheme.onSurface
                                .withValues(alpha: .6),
                          ),
                        ),
                        const SizedBox(height: 5),
                        Wrap(
                          spacing: 12,
                          runSpacing: 2,
                          children: [
                            _Meta(
                              icon: Icons.qr_code_2,
                              text: item.mobileInternalId,
                            ),
                            _Meta(icon: Icons.tag, text: item.imei1),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (item.lineDiscount > 0)
                        Text(
                          Formatters.money(item.price),
                          style: TextStyle(
                            fontSize: 11.5,
                            decoration: TextDecoration.lineThrough,
                            color: theme.colorScheme.onSurface
                                .withValues(alpha: .45),
                          ),
                        ),
                      Text(
                        Formatters.money(item.total),
                        style: const TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  if (!widget.readOnly) ...[
                    const SizedBox(width: 6),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AppIconButton(
                          icon: _showDiscount
                              ? Icons.discount
                              : Icons.discount_outlined,
                          tooltip: 'Line discount',
                          size: 16,
                          color: item.lineDiscount > 0
                              ? AppColors.warning
                              : null,
                          onPressed: () => setState(
                            () => _showDiscount = !_showDiscount,
                          ),
                        ),
                        AppIconButton(
                          icon: Icons.close,
                          tooltip: 'Remove from bill',
                          size: 16,
                          color: AppColors.danger,
                          onPressed: widget.onRemove,
                        ),
                      ],
                    ),
                  ],
                ],
              ),
              if (_showDiscount && !widget.readOnly) ...[
                const SizedBox(height: 11),
                const Divider(height: 1),
                const SizedBox(height: 11),
                Row(
                  children: [
                    Text(
                      'Discount on this handset',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: theme.colorScheme.onSurface
                            .withValues(alpha: .65),
                      ),
                    ),
                    const Spacer(),
                    SizedBox(
                      width: 150,
                      child: TextField(
                        controller: _discount,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: [MoneyInputFormatter()],
                        style: const TextStyle(fontSize: 13),
                        textAlign: TextAlign.right,
                        decoration: InputDecoration(
                          prefixText: '${AppConstants.currencySymbol} ',
                          hintText: '0',
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 10,
                          ),
                        ),
                        onChanged: _applyDiscount,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Meta extends StatelessWidget {
  final IconData icon;
  final String text;

  const _Meta({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    final color =
        Theme.of(context).colorScheme.onSurface.withValues(alpha: .5);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 11.5, color: color),
        const SizedBox(width: 4),
        Text(
          text,
          style: TextStyle(
            fontSize: 11,
            color: color,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}
