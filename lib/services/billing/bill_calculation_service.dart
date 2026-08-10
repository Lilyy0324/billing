import '../../models/bill_item.dart';

/// A fully resolved set of bill amounts.
///
/// Immutable and cheap to build, so the billing screen can recompute on
/// every keystroke and pass one object down instead of six loose numbers.
class BillTotals {
  /// Sum of listed prices, before any discount.
  final double grossSubtotal;

  /// Total of the per-handset discounts.
  final double lineDiscountTotal;

  /// After per-line discounts, before the bill-level discount.
  final double subtotal;

  /// The bill-level discount actually applied — may be less than what the
  /// user typed if it was clamped to the subtotal.
  final double billDiscount;

  final double taxableAmount;
  final double taxPercentage;
  final double taxAmount;

  /// Rounding adjustment applied to reach a whole-rupee total. Negative
  /// when rounding down.
  final double roundOff;

  final double grandTotal;

  const BillTotals({
    required this.grossSubtotal,
    required this.lineDiscountTotal,
    required this.subtotal,
    required this.billDiscount,
    required this.taxableAmount,
    required this.taxPercentage,
    required this.taxAmount,
    required this.roundOff,
    required this.grandTotal,
  });

  static const BillTotals zero = BillTotals(
    grossSubtotal: 0,
    lineDiscountTotal: 0,
    subtotal: 0,
    billDiscount: 0,
    taxableAmount: 0,
    taxPercentage: 0,
    taxAmount: 0,
    roundOff: 0,
    grandTotal: 0,
  );

  /// Every discount on the bill, however it was applied.
  double get totalDiscount => lineDiscountTotal + billDiscount;

  bool get hasDiscount => totalDiscount > 0;
  bool get hasTax => taxAmount > 0;
  bool get hasRoundOff => roundOff.abs() >= 0.01;
  bool get isEmpty => grandTotal <= 0 && grossSubtotal <= 0;
}

/// Computes bill amounts.
///
/// Pure and stateless — no database, no provider, no UI. That is what
/// makes the money maths directly unit-testable, which matters more here
/// than anywhere else in the app.
///
/// Order of operations, fixed:
///   1. Sum listed prices.
///   2. Subtract per-handset discounts.
///   3. Subtract the bill-level discount (clamped so a bill can never go
///      negative).
///   4. Apply tax to what remains.
///   5. Optionally round to the nearest rupee.
class BillCalculationService {
  const BillCalculationService();

  /// Rounds a money value to two decimal places.
  ///
  /// Applied at each step so accumulated binary-float drift cannot make a
  /// displayed subtotal disagree with the printed one by a paisa.
  static double round2(double value) => (value * 100).roundToDouble() / 100;

  BillTotals calculate({
    required List<BillItem> items,
    double billDiscount = 0,
    double taxPercentage = 0,
    bool roundToWholeRupee = false,
  }) {
    if (items.isEmpty) {
      return BillTotals.zero;
    }

    final grossSubtotal =
        round2(items.fold(0.0, (sum, item) => sum + item.price));

    final lineDiscountTotal = round2(
      items.fold(0.0, (sum, item) => sum + item.lineDiscount),
    );

    final subtotal = round2(
      items.fold(0.0, (sum, item) => sum + item.total),
    );

    // A discount larger than the bill would otherwise produce a negative
    // total, so it is capped rather than rejected — staff often type a
    // round figure meaning "make it free".
    final appliedDiscount =
        round2(billDiscount.clamp(0, subtotal).toDouble());

    final taxableAmount = round2(subtotal - appliedDiscount);
    final safeTaxPercentage = taxPercentage.clamp(0, 100).toDouble();
    final taxAmount = round2(taxableAmount * safeTaxPercentage / 100);

    final beforeRounding = round2(taxableAmount + taxAmount);
    final grandTotal = roundToWholeRupee
        ? beforeRounding.roundToDouble()
        : beforeRounding;
    final roundOff = round2(grandTotal - beforeRounding);

    return BillTotals(
      grossSubtotal: grossSubtotal,
      lineDiscountTotal: lineDiscountTotal,
      subtotal: subtotal,
      billDiscount: appliedDiscount,
      taxableAmount: taxableAmount,
      taxPercentage: safeTaxPercentage,
      taxAmount: taxAmount,
      roundOff: roundOff,
      grandTotal: grandTotal,
    );
  }

  /// Converts a percentage discount into the rupee amount the rest of the
  /// pipeline works in.
  double discountFromPercentage(double subtotal, double percentage) =>
      round2(subtotal * percentage.clamp(0, 100) / 100);

  /// Expresses a rupee discount as a percentage, for the UI toggle.
  double percentageFromDiscount(double subtotal, double discount) {
    if (subtotal <= 0) return 0;
    return round2((discount / subtotal) * 100);
  }

  /// Change owed when the customer hands over more than the total.
  double changeDue(double grandTotal, double amountPaid) {
    final change = amountPaid - grandTotal;
    return change <= 0 ? 0 : round2(change);
  }

  /// Still-outstanding amount on a part-paid bill.
  double balanceDue(double grandTotal, double amountPaid) {
    final balance = grandTotal - amountPaid;
    return balance <= 0 ? 0 : round2(balance);
  }

  /// Admin-only. Cost of the handsets on these lines.
  double totalCost(List<BillItem> items) =>
      round2(items.fold(0.0, (sum, item) => sum + item.purchasePrice));

  /// Admin-only. Profit given the computed totals.
  ///
  /// Uses [BillTotals.taxableAmount], not the grand total: tax is
  /// collected for the government and was never the shop's margin.
  double profit(List<BillItem> items, BillTotals totals) =>
      round2(totals.taxableAmount - totalCost(items));

  /// Admin-only. Margin as a percentage of the sale value.
  double marginPercent(List<BillItem> items, BillTotals totals) {
    if (totals.taxableAmount <= 0) return 0;
    return round2((profit(items, totals) / totals.taxableAmount) * 100);
  }
}
