import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_week1/models/bill.dart';
import 'package:flutter_week1/models/mobile.dart';
import 'package:flutter_week1/services/admin/profit_calculation_service.dart';
import 'package:flutter_week1/utils/date_utils.dart';

Mobile mobile({
  required String id,
  double purchasePrice = 20000,
  double sellingPrice = 25000,
  MobileStatus status = MobileStatus.inStock,
  String brand = 'Apple',
  String? seller,
  DateTime? purchaseDate,
  DateTime? soldDate,
}) =>
    Mobile(
      internalId: id,
      imei1: '12345678901234$id'.substring(0, 15),
      brand: brand,
      model: 'Model',
      variant: '128 GB',
      color: 'Blue',
      purchasePrice: purchasePrice,
      sellingPrice: sellingPrice,
      status: status,
      sellerSource: seller,
      purchaseDate: purchaseDate,
      soldDate: soldDate,
    );

BillItem line({
  String id = 'MOB-000001',
  double price = 25000,
  double purchasePrice = 20000,
  double lineDiscount = 0,
  String brand = 'Apple',
}) =>
    BillItem(
      mobileInternalId: id,
      brand: brand,
      model: 'Model',
      variant: '128 GB',
      color: 'Blue',
      imei1: '123456789012345',
      price: price,
      lineDiscount: lineDiscount,
      purchasePrice: purchasePrice,
    );

Bill bill({
  String number = 'INV-000001',
  DateTime? at,
  List<BillItem>? items,
  double discount = 0,
  double taxPercentage = 0,
  double? grandTotal,
}) {
  final lines = items ?? [line()];
  final subtotal = lines.fold(0.0, (sum, i) => sum + i.total);
  final taxable = subtotal - discount;
  return Bill(
    id: number,
    billNumber: number,
    dateTime: at ?? DateTime.now(),
    items: lines,
    discount: discount,
    taxPercentage: taxPercentage,
    grandTotal: grandTotal ?? taxable + taxable * taxPercentage / 100,
  );
}

void main() {
  const service = ProfitCalculationService();
  final today = DateTime.now();
  final thisMonth = AppDateUtils.resolve(DateRangePreset.thisMonth);

  group('Period summary', () {
    test('an empty period reports zeroes, not nulls', () {
      final summary = service.summarise([], thisMonth);
      expect(summary.isEmpty, isTrue);
      expect(summary.grossProfit, 0);
      expect(summary.marginPercent, 0);
    });

    test('sums sales, cost and profit across bills', () {
      final summary = service.summarise(
        [
          bill(number: 'INV-1', items: [line(price: 25000, purchasePrice: 20000)]),
          bill(number: 'INV-2', items: [line(price: 30000, purchasePrice: 22000)]),
        ],
        thisMonth,
      );

      expect(summary.billCount, 2);
      expect(summary.unitsSold, 2);
      expect(summary.totalSales, 55000);
      expect(summary.costOfGoodsSold, 42000);
      expect(summary.grossProfit, 13000);
    });

    test('tax is excluded from profit', () {
      final summary = service.summarise(
        [
          bill(
            items: [line(price: 10000, purchasePrice: 8000)],
            taxPercentage: 18,
          ),
        ],
        thisMonth,
      );

      expect(summary.totalSales, 11800);
      expect(summary.netSales, 10000);
      expect(summary.taxCollected, 1800);
      // Profit is on the net, not the gross.
      expect(summary.grossProfit, 2000);
    });

    test('bills outside the period are excluded', () {
      final lastYear = today.subtract(const Duration(days: 400));
      final summary = service.summarise(
        [bill(number: 'INV-OLD', at: lastYear)],
        thisMonth,
      );
      expect(summary.isEmpty, isTrue);
    });

    test('margin and markup are different figures', () {
      final summary = service.summarise(
        [bill(items: [line(price: 10000, purchasePrice: 8000)])],
        thisMonth,
      );
      // 2000 profit on 10000 of sales, but on 8000 of cost.
      expect(summary.marginPercent, closeTo(20, 0.01));
      expect(summary.markupPercent, closeTo(25, 0.01));
    });

    test('averages divide by the right denominator', () {
      final summary = service.summarise(
        [
          bill(
            number: 'INV-1',
            items: [
              line(id: 'A', price: 10000, purchasePrice: 8000),
              line(id: 'B', price: 20000, purchasePrice: 15000),
            ],
          ),
        ],
        thisMonth,
      );
      expect(summary.billCount, 1);
      expect(summary.unitsSold, 2);
      expect(summary.averageBillValue, 30000);
      expect(summary.averageSaleValue, 15000);
      expect(summary.averageProfitPerUnit, 3500);
    });
  });

  group('Stock valuation', () {
    test('an empty shelf is worth nothing', () {
      expect(service.valueStock([]).unitCount, 0);
    });

    test('sold handsets are excluded to avoid double counting', () {
      final valuation = service.valueStock([
        mobile(id: 'MOB-1', purchasePrice: 10000, sellingPrice: 12000),
        mobile(
          id: 'MOB-2',
          purchasePrice: 20000,
          sellingPrice: 24000,
          status: MobileStatus.sold,
        ),
      ]);

      expect(valuation.unitCount, 1);
      expect(valuation.purchaseValue, 10000);
      expect(valuation.retailValue, 12000);
    });

    test('reserved and in-service handsets still count as on hand', () {
      final valuation = service.valueStock([
        mobile(id: 'MOB-1', status: MobileStatus.reserved),
        mobile(id: 'MOB-2', status: MobileStatus.service),
        mobile(id: 'MOB-3', status: MobileStatus.inStock),
      ]);
      expect(valuation.unitCount, 3);
    });

    test('potential profit is the retail-to-cost gap', () {
      final valuation = service.valueStock([
        mobile(id: 'MOB-1', purchasePrice: 10000, sellingPrice: 13000),
      ]);
      expect(valuation.potentialProfit, 3000);
    });

    test('groups purchase value by brand, largest first', () {
      final valuation = service.valueStock([
        mobile(id: 'MOB-1', brand: 'Apple', purchasePrice: 30000),
        mobile(id: 'MOB-2', brand: 'Samsung', purchasePrice: 10000),
        mobile(id: 'MOB-3', brand: 'Apple', purchasePrice: 25000),
      ]);
      expect(valuation.purchaseValueByBrand['Apple'], 55000);
      expect(valuation.purchaseValueByBrand['Samsung'], 10000);
      expect(valuation.purchaseValueByBrand.keys.first, 'Apple');
    });
  });

  group('Purchase reporting', () {
    test('counts by purchase date, not sale date', () {
      final purchasedToday = mobile(id: 'MOB-1', purchaseDate: today);
      final purchasedLongAgo = mobile(
        id: 'MOB-2',
        purchaseDate: today.subtract(const Duration(days: 400)),
      );

      final value = service.purchaseValueInRange(
        [purchasedToday, purchasedLongAgo],
        thisMonth,
      );
      expect(value, purchasedToday.purchasePrice);
    });

    test('unrecorded sellers are grouped rather than dropped', () {
      final spend = service.purchaseBySeller(
        [
          mobile(id: 'MOB-1', purchaseDate: today, purchasePrice: 5000),
          mobile(
            id: 'MOB-2',
            purchaseDate: today,
            purchasePrice: 7000,
            seller: 'Ravi Traders',
          ),
        ],
        thisMonth,
      );
      expect(spend['Ravi Traders'], 7000);
      expect(spend['Walk-in / Not recorded'], 5000);
    });
  });

  group('Per-handset profit', () {
    test('a bill discount is shared in proportion to price', () {
      // A 3000 discount over lines of 10000 and 20000 should split
      // 1000/2000, not 1500/1500 and not all onto the first line.
      final lines = service.profitPerMobile(
        [
          bill(
            items: [
              line(id: 'MOB-CHEAP', price: 10000, purchasePrice: 7000),
              line(id: 'MOB-PRICEY', price: 20000, purchasePrice: 15000),
            ],
            discount: 3000,
          ),
        ],
        thisMonth,
      );

      final cheap =
          lines.firstWhere((l) => l.internalId == 'MOB-CHEAP');
      final pricey =
          lines.firstWhere((l) => l.internalId == 'MOB-PRICEY');

      expect(cheap.soldPrice, 9000);
      expect(pricey.soldPrice, 18000);
      expect(cheap.profit, 2000);
      expect(pricey.profit, 3000);
    });

    test('results are sorted most profitable first', () {
      final lines = service.profitPerMobile(
        [
          bill(
            items: [
              line(id: 'MOB-LOW', price: 10000, purchasePrice: 9500),
              line(id: 'MOB-HIGH', price: 20000, purchasePrice: 12000),
            ],
          ),
        ],
        thisMonth,
      );
      expect(lines.first.internalId, 'MOB-HIGH');
      expect(lines.last.internalId, 'MOB-LOW');
    });

    test('a zero-value bill does not divide by zero', () {
      final lines = service.profitPerMobile(
        [
          bill(
            items: [line(id: 'MOB-FREE', price: 0, purchasePrice: 0)],
            discount: 0,
          ),
        ],
        thisMonth,
      );
      expect(lines.single.soldPrice, 0);
      expect(lines.single.marginPercent, 0);
    });
  });

  group('Ageing', () {
    test('average days to sell ignores unsold stock', () {
      final sold = mobile(
        id: 'MOB-1',
        status: MobileStatus.sold,
        purchaseDate: today.subtract(const Duration(days: 30)),
        soldDate: today,
      );
      final unsold = mobile(
        id: 'MOB-2',
        purchaseDate: today.subtract(const Duration(days: 900)),
      );
      expect(service.averageDaysToSell([sold, unsold]), closeTo(30, 1));
    });

    test('returns zero rather than NaN when nothing has sold', () {
      expect(service.averageDaysToSell([mobile(id: 'MOB-1')]), 0);
    });

    test('aged stock lists only unsold handsets past the threshold', () {
      final old = mobile(
        id: 'MOB-OLD',
        purchaseDate: today.subtract(const Duration(days: 120)),
      );
      final fresh = mobile(id: 'MOB-NEW', purchaseDate: today);
      final oldButSold = mobile(
        id: 'MOB-SOLD',
        status: MobileStatus.sold,
        purchaseDate: today.subtract(const Duration(days: 200)),
      );

      final aged = service.agedStock(
        [old, fresh, oldButSold],
        thresholdDays: 60,
      );
      expect(aged.map((m) => m.internalId), ['MOB-OLD']);
    });
  });

  group('Date ranges', () {
    test('today covers the whole calendar day', () {
      final range = AppDateUtils.resolve(DateRangePreset.today);
      expect(range.contains(DateTime(today.year, today.month, today.day)),
          isTrue);
      // A sale at 11:58pm must fall inside "today".
      expect(
        range.contains(
          DateTime(today.year, today.month, today.day, 23, 58),
        ),
        isTrue,
      );
    });

    test('a range excludes the day before it starts', () {
      final range = DateRange.days(today, today);
      expect(
        range.contains(today.subtract(const Duration(days: 1))),
        isFalse,
      );
    });
  });
}
