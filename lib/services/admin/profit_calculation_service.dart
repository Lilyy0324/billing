import '../../models/bill.dart';
import '../../models/mobile.dart';
import '../../utils/date_utils.dart';

/// Profit and cost figures for one period.
class ProfitSummary {
  final DateRange range;

  /// Money taken, including tax.
  final double totalSales;

  /// Sale value excluding tax — the part the shop actually earns from.
  final double netSales;

  /// Cost of the handsets sold in the period.
  final double costOfGoodsSold;

  /// [netSales] − [costOfGoodsSold].
  final double grossProfit;

  final double taxCollected;
  final double totalDiscountGiven;

  final int unitsSold;
  final int billCount;

  const ProfitSummary({
    required this.range,
    required this.totalSales,
    required this.netSales,
    required this.costOfGoodsSold,
    required this.grossProfit,
    required this.taxCollected,
    required this.totalDiscountGiven,
    required this.unitsSold,
    required this.billCount,
  });

  /// Profit as a share of net sales.
  double get marginPercent =>
      netSales <= 0 ? 0 : (grossProfit / netSales) * 100;

  /// Profit as a share of what the stock cost — the number most shops
  /// actually think in ("I buy at 25, I make 18% on it").
  double get markupPercent =>
      costOfGoodsSold <= 0 ? 0 : (grossProfit / costOfGoodsSold) * 100;

  double get averageSaleValue =>
      unitsSold == 0 ? 0 : totalSales / unitsSold;

  double get averageProfitPerUnit =>
      unitsSold == 0 ? 0 : grossProfit / unitsSold;

  double get averageBillValue =>
      billCount == 0 ? 0 : totalSales / billCount;

  bool get isEmpty => billCount == 0;

  static ProfitSummary empty(DateRange range) => ProfitSummary(
        range: range,
        totalSales: 0,
        netSales: 0,
        costOfGoodsSold: 0,
        grossProfit: 0,
        taxCollected: 0,
        totalDiscountGiven: 0,
        unitsSold: 0,
        billCount: 0,
      );
}

/// Valuation of stock currently on hand.
class StockValuation {
  /// What the unsold stock cost to acquire — money tied up on the shelf.
  final double purchaseValue;

  /// What that stock would bring in at the listed prices.
  final double retailValue;

  final int unitCount;

  /// Per-status unit counts, for the stock breakdown chart.
  final Map<MobileStatus, int> countByStatus;

  /// Purchase value grouped by brand.
  final Map<String, double> purchaseValueByBrand;

  const StockValuation({
    required this.purchaseValue,
    required this.retailValue,
    required this.unitCount,
    required this.countByStatus,
    required this.purchaseValueByBrand,
  });

  /// Profit still sitting in stock, if everything sold at list price.
  double get potentialProfit => retailValue - purchaseValue;

  double get averageCostPerUnit =>
      unitCount == 0 ? 0 : purchaseValue / unitCount;

  double get potentialMarginPercent =>
      retailValue <= 0 ? 0 : (potentialProfit / retailValue) * 100;

  static const StockValuation empty = StockValuation(
    purchaseValue: 0,
    retailValue: 0,
    unitCount: 0,
    countByStatus: {},
    purchaseValueByBrand: {},
  );
}

/// Per-handset profit line, for the profit report table.
class MobileProfitLine {
  final String internalId;
  final String deviceName;
  final String imei1;
  final double purchasePrice;
  final double soldPrice;
  final DateTime? soldDate;
  final String? billNumber;

  const MobileProfitLine({
    required this.internalId,
    required this.deviceName,
    required this.imei1,
    required this.purchasePrice,
    required this.soldPrice,
    this.soldDate,
    this.billNumber,
  });

  double get profit => soldPrice - purchasePrice;

  double get marginPercent =>
      soldPrice <= 0 ? 0 : (profit / soldPrice) * 100;
}

/// Computes every admin-only financial figure.
///
/// Pure functions over lists the caller supplies — no database access —
/// so the arithmetic can be tested directly and the provider stays
/// responsible for deciding *who* is allowed to call it.
///
/// Nothing in this class is reachable from a staff screen; the admin
/// provider is the only consumer, and it is gated behind
/// `AdminAuthService`.
class ProfitCalculationService {
  const ProfitCalculationService();

  static double _round2(double value) =>
      (value * 100).roundToDouble() / 100;

  /// Sales and profit over [range].
  ///
  /// Profit is computed from the cost snapshot stored on each bill line,
  /// not from the current mobile record, so re-pricing a handset can
  /// never retroactively change a past month's reported profit.
  ProfitSummary summarise(List<Bill> bills, DateRange range) {
    final inRange =
        bills.where((b) => range.contains(b.dateTime)).toList();
    if (inRange.isEmpty) return ProfitSummary.empty(range);

    var totalSales = 0.0;
    var netSales = 0.0;
    var cost = 0.0;
    var tax = 0.0;
    var discount = 0.0;
    var units = 0;

    for (final bill in inRange) {
      totalSales += bill.grandTotal;
      netSales += bill.taxableAmount;
      cost += bill.totalCost;
      tax += bill.taxAmount;
      discount += bill.discount +
          bill.items.fold(0.0, (sum, i) => sum + i.lineDiscount);
      units += bill.itemCount;
    }

    return ProfitSummary(
      range: range,
      totalSales: _round2(totalSales),
      netSales: _round2(netSales),
      costOfGoodsSold: _round2(cost),
      grossProfit: _round2(netSales - cost),
      taxCollected: _round2(tax),
      totalDiscountGiven: _round2(discount),
      unitsSold: units,
      billCount: inRange.length,
    );
  }

  /// Value of everything not yet sold.
  ///
  /// Sold handsets are excluded: their money has already been counted as
  /// revenue, and including them would double-count the shop's worth.
  StockValuation valueStock(List<Mobile> mobiles) {
    final onHand = mobiles.where((m) => m.status.isOnHand).toList();
    if (onHand.isEmpty) return StockValuation.empty;

    var purchase = 0.0;
    var retail = 0.0;
    final byStatus = <MobileStatus, int>{};
    final byBrand = <String, double>{};

    for (final mobile in onHand) {
      purchase += mobile.purchasePrice;
      retail += mobile.sellingPrice;
      byStatus[mobile.status] = (byStatus[mobile.status] ?? 0) + 1;

      final brand =
          mobile.brand.trim().isEmpty ? 'Unknown' : mobile.brand.trim();
      byBrand[brand] = (byBrand[brand] ?? 0) + mobile.purchasePrice;
    }

    final sortedBrands = byBrand.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return StockValuation(
      purchaseValue: _round2(purchase),
      retailValue: _round2(retail),
      unitCount: onHand.length,
      countByStatus: byStatus,
      purchaseValueByBrand: Map.fromEntries(sortedBrands),
    );
  }

  /// Total spent acquiring stock in [range], whether or not it has sold.
  ///
  /// This is the purchase report's headline: cash that left the business
  /// to buy handsets during the period.
  double purchaseValueInRange(List<Mobile> mobiles, DateRange range) {
    final total = mobiles
        .where((m) => range.contains(m.purchaseDate))
        .fold(0.0, (sum, m) => sum + m.purchasePrice);
    return _round2(total);
  }

  List<Mobile> purchasesInRange(List<Mobile> mobiles, DateRange range) {
    final result = mobiles
        .where((m) => range.contains(m.purchaseDate))
        .toList()
      ..sort((a, b) => b.purchaseDate.compareTo(a.purchaseDate));
    return result;
  }

  /// Purchase spend grouped by supplier, highest first.
  Map<String, double> purchaseBySeller(
    List<Mobile> mobiles,
    DateRange range,
  ) {
    final totals = <String, double>{};
    for (final mobile in purchasesInRange(mobiles, range)) {
      final seller = (mobile.sellerSource ?? '').trim().isEmpty
          ? 'Walk-in / Not recorded'
          : mobile.sellerSource!.trim();
      totals[seller] = (totals[seller] ?? 0) + mobile.purchasePrice;
    }
    final sorted = totals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return Map.fromEntries(sorted);
  }

  /// One line per handset sold in [range], most profitable first.
  List<MobileProfitLine> profitPerMobile(
    List<Bill> bills,
    DateRange range,
  ) {
    final lines = <MobileProfitLine>[];

    for (final bill in bills.where((b) => range.contains(b.dateTime))) {
      // The bill-level discount is shared across its handsets in
      // proportion to price, so a two-phone bill with one discount does
      // not charge the whole reduction to whichever phone happens to be
      // listed first.
      final grossOfLines =
          bill.items.fold(0.0, (sum, i) => sum + i.total);

      for (final item in bill.items) {
        final share = grossOfLines <= 0
            ? 0.0
            : (item.total / grossOfLines) * bill.discount;
        lines.add(
          MobileProfitLine(
            internalId: item.mobileInternalId,
            deviceName: item.displayName,
            imei1: item.imei1,
            purchasePrice: item.purchasePrice,
            soldPrice: _round2(item.total - share),
            soldDate: bill.dateTime,
            billNumber: bill.billNumber,
          ),
        );
      }
    }

    lines.sort((a, b) => b.profit.compareTo(a.profit));
    return lines;
  }

  /// Profit per day across [range], for the trend chart.
  Map<DateTime, double> profitByDay(List<Bill> bills, DateRange range) {
    final buckets = <DateTime, double>{};
    for (var day = AppDateUtils.startOfDay(range.start);
        !day.isAfter(range.end);
        day = day.add(const Duration(days: 1))) {
      buckets[day] = 0.0;
    }

    for (final bill in bills.where((b) => range.contains(b.dateTime))) {
      final day = AppDateUtils.startOfDay(bill.dateTime);
      if (buckets.containsKey(day)) {
        buckets[day] = _round2(buckets[day]! + bill.profit);
      }
    }
    return buckets;
  }

  /// Revenue per day across [range].
  Map<DateTime, double> salesByDay(List<Bill> bills, DateRange range) {
    final buckets = <DateTime, double>{};
    for (var day = AppDateUtils.startOfDay(range.start);
        !day.isAfter(range.end);
        day = day.add(const Duration(days: 1))) {
      buckets[day] = 0.0;
    }

    for (final bill in bills.where((b) => range.contains(b.dateTime))) {
      final day = AppDateUtils.startOfDay(bill.dateTime);
      if (buckets.containsKey(day)) {
        buckets[day] = _round2(buckets[day]! + bill.grandTotal);
      }
    }
    return buckets;
  }

  /// Profit grouped by brand, highest first.
  Map<String, double> profitByBrand(List<Bill> bills, DateRange range) {
    final totals = <String, double>{};
    for (final bill in bills.where((b) => range.contains(b.dateTime))) {
      for (final item in bill.items) {
        final brand =
            item.brand.trim().isEmpty ? 'Unknown' : item.brand.trim();
        totals[brand] = (totals[brand] ?? 0) + item.profit;
      }
    }
    final sorted = totals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return Map.fromEntries(sorted);
  }

  /// How long sold handsets sat in stock before selling, in days.
  ///
  /// A high number means cash tied up too long — the figure a
  /// second-hand shop lives or dies by.
  double averageDaysToSell(List<Mobile> mobiles) {
    final sold = mobiles
        .where((m) => m.isSold && m.soldDate != null)
        .toList();
    if (sold.isEmpty) return 0;

    final totalDays = sold.fold<int>(
      0,
      (sum, m) => sum + m.soldDate!.difference(m.purchaseDate).inDays,
    );
    return _round2(totalDays / sold.length);
  }

  /// Handsets in stock longer than [thresholdDays] — dead stock that
  /// probably needs re-pricing.
  List<Mobile> agedStock(List<Mobile> mobiles, {int thresholdDays = 60}) {
    final now = DateTime.now();
    final aged = mobiles
        .where((m) =>
            m.status.isOnHand &&
            now.difference(m.purchaseDate).inDays >= thresholdDays)
        .toList()
      ..sort((a, b) => a.purchaseDate.compareTo(b.purchaseDate));
    return aged;
  }
}
