import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../utils/constants.dart';
import '../../utils/formatters.dart';
import '../../utils/validators.dart';
import '../common/app_text_field.dart';

/// Purchase price, selling price and a live profit readout.
///
/// Profit is **calculated, never typed** — it updates as either price
/// changes, which is both less work and impossible to get wrong.
///
/// The readout is labelled *expected* profit, because nothing is earned
/// until the handset sells. A negative margin is called out in red: it is
/// occasionally deliberate (clearing dead stock) but far more often a
/// typo, and catching it at intake is much cheaper than finding it in a
/// monthly report.
class PriceFields extends StatelessWidget {
  final TextEditingController purchaseController;
  final TextEditingController sellingController;
  final void Function()? onChanged;
  final bool enabled;

  /// Lay the two fields out in a single row. Off in narrow panels.
  final bool horizontal;

  const PriceFields({
    super.key,
    required this.purchaseController,
    required this.sellingController,
    this.onChanged,
    this.enabled = true,
    this.horizontal = true,
  });

  double get _purchase => Formatters.parseMoney(purchaseController.text);
  double get _selling => Formatters.parseMoney(sellingController.text);
  double get _profit => _selling - _purchase;

  bool get _hasBothPrices =>
      purchaseController.text.trim().isNotEmpty &&
      sellingController.text.trim().isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final purchaseField = AppTextField(
      controller: purchaseController,
      label: 'Purchase Price',
      isRequired: true,
      enabled: enabled,
      hintText: '0',
      prefixText: '${AppConstants.currencySymbol} ',
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [MoneyInputFormatter()],
      validator: (v) => Validators.price(v, 'Purchase price'),
      onChanged: (_) => onChanged?.call(),
    );

    final sellingField = AppTextField(
      controller: sellingController,
      label: 'Selling Price',
      isRequired: true,
      enabled: enabled,
      hintText: '0',
      prefixText: '${AppConstants.currencySymbol} ',
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [MoneyInputFormatter()],
      validator: (v) => Validators.price(v, 'Selling price'),
      onChanged: (_) => onChanged?.call(),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (horizontal)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: purchaseField),
              const SizedBox(width: 16),
              Expanded(child: sellingField),
            ],
          )
        else ...[
          purchaseField,
          const SizedBox(height: 16),
          sellingField,
        ],
        const SizedBox(height: 12),
        ProfitReadout(
          purchasePrice: _purchase,
          sellingPrice: _selling,
          isActive: _hasBothPrices,
        ),
        if (_hasBothPrices && _profit < 0) ...[
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.danger.withValues(alpha: .09),
              borderRadius: BorderRadius.circular(6),
              border:
                  Border.all(color: AppColors.danger.withValues(alpha: .3)),
            ),
            child: const Row(
              children: [
                Icon(Icons.warning_amber_rounded,
                    size: 15, color: AppColors.danger),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'The selling price is below the purchase price. '
                    'Check the figures before saving.',
                    style: TextStyle(
                      fontSize: 11.5,
                      height: 1.4,
                      color: AppColors.danger,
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

/// The calculated profit strip shown under the price fields.
class ProfitReadout extends StatelessWidget {
  final double purchasePrice;
  final double sellingPrice;
  final bool isActive;

  const ProfitReadout({
    super.key,
    required this.purchasePrice,
    required this.sellingPrice,
    this.isActive = true,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final profit = sellingPrice - purchasePrice;
    final margin =
        purchasePrice <= 0 ? 0.0 : (profit / purchasePrice) * 100;

    final color = !isActive
        ? theme.colorScheme.onSurface.withValues(alpha: .4)
        : profit < 0
            ? AppColors.danger
            : AppColors.success;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: isActive ? .08 : .04),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: .25)),
      ),
      child: Row(
        children: [
          Icon(
            profit < 0 ? Icons.trending_down : Icons.trending_up,
            size: 17,
            color: color,
          ),
          const SizedBox(width: 10),
          Text(
            'Expected Profit',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: theme.colorScheme.onSurface.withValues(alpha: .65),
            ),
          ),
          const Spacer(),
          Text(
            isActive ? Formatters.money(profit) : '—',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
          if (isActive && purchasePrice > 0) ...[
            const SizedBox(width: 8),
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: color.withValues(alpha: .14),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                '${margin >= 0 ? '+' : ''}${margin.toStringAsFixed(1)}%',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
